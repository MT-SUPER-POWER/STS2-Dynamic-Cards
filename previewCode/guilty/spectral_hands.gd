extends "grip_view.gd"

# The stock Godot XR Tools hand and authored grips are used as data only.
# No controller, XR session or XR Tools script is loaded. See grips/README.md.
const Chain := preload("finger_chain.gd")
const MODEL := "res://preview/guilty/hand_l.gltf"
const PAINT := preload("res://preview/guilty/pale_hand.gdshader")
enum { OPEN, SOFT, ROUND, CURL, GRIP, HOOK }
const RELAXED := [SOFT,ROUND,OPEN,ROUND]
const PRESSED := [GRIP,HOOK,CURL,HOOK]
const PHASE := [0.,1.9,3.4,5.2]
const GRIPS := [
  preload("res://preview/guilty/grips/grip_5.res"),
  preload("res://preview/guilty/grips/rounded.res"),
  preload("res://preview/guilty/grips/grip_4.res"),
  preload("res://preview/guilty/grips/grip_3.res"),
  preload("res://preview/guilty/grips/grip_2.res"),
]
const DIGITS := ["Index","Middle","Ring","Little","Thumb"]
const REST := [Vector2(-155.,44.), Vector2(155.,-37.), Vector2(-81.,229.), Vector2(94.,230.)]
# Direction on the page, roll around the wrist, tilt off the paper and scale.
const ANGLES := [Vector4(71.,45.,12.,4.76),Vector4(47.,39.,9.,4.60),
  Vector4(110.,12.,15.,3.78),Vector4(76.,35.,18.,3.88)]
# Stagger the release of each hand. Only the unloaded part of the step
# advances along the rail. Finger contacts use the same authored pose on
# both landings, so the animation can be scrubbed without a previous frame.
const STEP_AT := Vector4(.26,2.4,1.17,3.14)
const STEP_BY := Vector4(12.,-14.,16.,-11.)
const PLANT := [Vector4(.36,.74,.77,.79),Vector4(.65,.68,.72,.81),
  Vector4(.50,.60,.62,.70),Vector4(.57,.63,.70,.70)]
const DELAYS := [Vector4(0.,1.,2.,3.),Vector4(1.,0.,2.,3.),
    Vector4(3.,1.,0.,2.),Vector4(0.,2.,1.,3.)]
var _materials: Array[ShaderMaterial] = []
var _planted := PackedVector3Array()
var _tips := PackedInt32Array()
var _bones := PackedInt32Array()
var _grips: Array[Array] = []
var focus := 0.
var _hold_time := 0.
var _hovered := false

# Like Wither, hold the current position on hover. Keep the fingers alive
# and ease back to the moving track without moving the portrait clock.
func aim(hovered: bool, clock: float, delta: float) -> void:
  if hovered and not _hovered: _hold_time = clock
  _hovered = hovered
  focus = move_toward(focus,1. if hovered else 0.,delta/(.29 if hovered else .55))

func reset_aim() -> void:
  focus = 0.
  _hovered = false

func _set_painted(value: bool) -> void:
  for mat in _materials:
    mat.set_shader_parameter("painted",value)

func _mount(source: Node) -> void:
  for side in [1.,-1.]:
    var mat := ShaderMaterial.new()
    mat.shader = PAINT
    mat.set_shader_parameter("side",side)
    _materials.append(mat)
  for i in 4:
    var rig := source.duplicate() if i < 3 else source
    add_child(rig)
    var skin := rig.find_child("mesh_Hand_L",true,false) as MeshInstance3D
    var skeleton := skin.get_node(skin.skeleton) as Skeleton3D
    skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    skin.material_override = _materials[i%2]
    actors.append(skeleton)
  _read_grips(actors[0])
  for i in actors.size():
    for k in 4:
      for j in 3:
        var id := 3*k+j
        var from: Quaternion = _grips[RELAXED[i]][id]
        var to: Quaternion = _grips[PRESSED[i]][id]
        actors[i].set_bone_pose_rotation(_bones[id],from.slerp(to,PLANT[i][k]))
      _planted.append(actors[i].get_bone_global_pose(_tips[k]).origin)

func _read_grips(skeleton: Skeleton3D) -> void:
  # Three links per digit. Include the base of the opposing thumb.
  for name in DIGITS:
    var tip := skeleton.find_bone(name+"_Tip_L")
    _tips.append(tip)
    var distal := skeleton.get_bone_parent(tip)
    var middle := skeleton.get_bone_parent(distal)
    _bones.append_array([skeleton.get_bone_parent(middle),middle,distal])
  var rest: Array[Quaternion] = []
  for bone in _bones:
    rest.append(skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
  _grips.append(rest)
  for anim: Animation in GRIPS:
    var grip := rest.duplicate()
    for k in anim.get_track_count():
      if anim.track_get_type(k)!=Animation.TYPE_ROTATION_3D: continue
      var index := _bones.find(skeleton.find_bone(anim.track_get_path(k).get_subname(0)))
      if index>=0: grip[index]=anim.track_get_key_value(k,0)
    _grips.append(grip)

static func _orient(dir: float, roll: float, pitch: float) -> Basis:
  var axis := Vector3(cos(dir),sin(dir),0.)
  var across := Vector3(-axis.y,axis.x,0.)
  var forward := axis*cos(pitch)+Vector3.BACK*sin(pitch)
  var depth := Vector3.BACK*cos(pitch)-axis*sin(pitch)
  return Basis(-across*sin(roll)-depth*cos(roll),across*cos(roll)-depth*sin(roll),-forward)

static func _reach(time: float, begin: float, open: float, hold: float, end: float) -> float:
  return smoothstep(begin,open,time)*(1.-smoothstep(hold,end,time))

static func _slide(i: int, t: float) -> float:
  var phase := fposmod(t-STEP_AT[i],LOOP)
  var offset := STEP_BY[i]*(_reach(phase,.37,.90,5.37,5.9)-.5)
  if i==1: offset += 4.5*_reach(t,4.24,4.96,7.77,8.30)
  return offset

static func _bend(i: int, finger: int, t: float, angle: float, pulse: float) -> float:
  # An exploratory finger, a rake, a spreading fan and two walking
  # fingertips. The supporting fingers keep their purchase.
  match i:
    0:
      if finger==0: return .27+.14*pulse-.38*_reach(t,1.9,2.46,2.65,3.36)
      if finger==1: return .60+.18*pulse
      return .57+.28*pulse+.11*_reach(t,5.1,5.72,6.26,7.12)
    1:
      return .37+.21*pulse+.24*_reach(t,3.55,4.09,4.88,5.76)+.065*mini(finger,3)
    2:
      return .16+.32*pulse+.08*finger+.16*_reach(t,6.1,6.85,7.24,8.65)
    _:
      if finger<2: return .49+.39*sin(3.*angle+2.42*finger)
      return .59+.12*pulse

# The real hand retains the authored grip and twist. Swing the first two
# links just enough to keep the loaded fingertip fixed as the palm rolls.
func _plant(actor: Skeleton3D, digit: int, target: Vector3, weight: float) -> void:
  var first := _bones[3*digit]
  var second := _bones[3*digit+1]
  var a := actor.get_bone_global_pose(first)
  var b := actor.get_bone_global_pose(second)
  var tip := actor.get_bone_global_pose(_tips[digit]).origin
  var proximal := b.origin-a.origin
  var chord := tip-b.origin
  var goal := tip.lerp(target,weight)-a.origin
  var joint := Chain.pinned_joint(proximal,chord,goal)
  var lift := Chain.swing(proximal.normalized(),joint.normalized())
  var curl := Chain.swing(chord.normalized(),(goal-joint).normalized())
  var first_rot := a.basis.get_rotation_quaternion()
  var parent := first_rot*actor.get_bone_pose_rotation(first).inverse()
  var pinned := lift*first_rot
  actor.set_bone_pose_rotation(first,parent.inverse()*pinned)
  actor.set_bone_pose_rotation(second,pinned.inverse()*curl*b.basis.get_rotation_quaternion())

func _pose(i: int, t: float, freedom: float, nestled: float, retreat: float, release: float) -> void:
  var actor := actors[i]
  var side := 1. if i%2==0 else -1.
  var angle := t*TAU/LOOP
  var phase: float = PHASE[i]
  var beat := angle*2.+phase+.42*sin(angle+phase)
  var tension := .5+.5*sin(beat)
  var let_go := smoothstep(.61,1.,freedom) if i==0 else 0.
  var miss := _reach(t,8.76,9.07,9.14,9.64)*let_go
  var lift := _reach(t,7.66,8.86,8.97,9.86)*let_go
  var wake := (.86+.08*cos(angle+phase)+.05*tension)*(1.-retreat)
  # Preserve the portrait's original pulse independently of the new grips.
  var portrait := tension*(1.-let_go)+miss*.62
  var part := fposmod(t-STEP_AT[i],LOOP*.5)
  var hold := smoothstep(0.,1.,focus)*(1.-let_go)
  var free := _reach(part,.0,.34,.91,1.42)*(1.-let_go)*(1.-hold) if wandering else 0.
  var shift := 0.
  var reposition := 0.
  if wandering:
    shift = _slide(i,t)
    if focus>0.:
      var held := _slide(i,_hold_time)
      # If a step passed while hovering, lift before crossing to the new
      # spot. Keep the old anchor until the pads have left the surface.
      if not _hovered:
        reposition = _reach(focus,.0,.26,.72,1.)*smoothstep(.0,2.,absf(shift-held))*(1.-let_go)
        free = maxf(free,.70*reposition)
      shift = lerpf(shift,held,hold if _hovered else smoothstep(.26,.72,focus))
    shift *= 1.-let_go
  var press := _reach(part,1.14,1.77,2.22,2.84)+.57*_reach(part,3.23,3.92,4.23,4.94)
  press = lerpf(press,.94,hold)*(1.-free)*(1.-reposition)*(1.-let_go)*(1.-retreat)*(1.-release)
  var settings: Vector4 = ANGLES[i]
  var wrist: Vector2 = REST[i]
  if i<2: wrist.y += shift
  else: wrist.x += shift
  if i<2:
    wrist.x += side*(4.*nestled-3.*retreat)
    wrist.y += 21.*freedom+47.*let_go-22.*lift+9.*miss
    wrist += Vector2(-12.,-24.)*release
    pressure[i] = portrait*wake
    pressure[i+2] = wake*(1.-release)
  else:
    wrist.y += 6.*retreat
  settings.x += 7.*lift-4.*miss
  var scale := Basis.from_scale(Vector3(side,1.,1.)*settings.w)
  var shape := Basis.from_scale(Vector3(.90,.96,1.04))
  var anchor := scale*_orient(deg_to_rad(settings.x),deg_to_rad(settings.y),deg_to_rad(settings.z))*shape
  var planted := Transform3D(anchor,Vector3(wrist.x*.01,-wrist.y*.01,0.))
  # Close from outside and push the knuckles in over the stationary pads.
  var travel := 2.1*press-2.7*free
  if i<2:
    wrist += Vector2(side*travel,-1.25*press)
    cuffs[i] = wrist.y
  else:
    wrist.y -= travel
  var turn := deg_to_rad(settings.x+4.*free-1.6*press)
  var roll := deg_to_rad(settings.y-6.*free+3.2*press)
  var pitch := deg_to_rad(settings.z+8.*free+3.*press)
  var axes := scale*_orient(turn,roll,pitch)*shape
  var tr := Transform3D(axes,Vector3(wrist.x*.01,-wrist.y*.01,0.))
  actor.transform = tr
  var to_grip := tr.affine_inverse()*planted
  var direction := Vector2(-axes.z.x,axes.z.y).normalized()
  roots[i] = Vector4(wrist.x,wrist.y,direction.x,direction.y)
  wakes[i] = Vector2(wake,press)
  var loose: Array = _grips[RELAXED[i]]
  var firm: Array = _grips[PRESSED[i]]
  for k in 5:
    var lag: float = .12*DELAYS[i][k] if k<4 else .22
    var touch := 1.-_reach(part,lag*.24,.21+lag*.24,.97+lag*.4,1.34+lag*.4) if wandering else 1.
    if i==0 and k==0: touch *= 1.-_reach(t,1.98,2.43,2.69,3.42)
    if i==2 and k!=1: touch *= .6+.4*sin(beat-lag)
    if i==3 and k<2: touch *= smoothstep(-.85,.36,sin(3.*angle+2.42*k-.34))
    touch = lerpf(touch,1.,hold)*(1.-reposition)*(1.-let_go)*(1.-retreat)*(1.-release)
    for j in 3:
      var id := k*3+j
      var delay := lag+.06*j
      var pulse := .5+.5*sin(beat-delay*2.-.37*k)
      var bend := _bend(i,k,t-delay,angle-delay*TAU/LOOP,pulse)
      var flex := lerpf(bend,.10,free)+press*(.09+.032*j)
      var q: Quaternion = loose[id].slerp(firm[id],clampf(flex,0.,1.))
      if let_go>0.:
        var reach: Quaternion = _grips[SOFT][id]
        var close := _reach(t-.46*delay,8.76,9.07,9.14,9.62)
        q = q.slerp(reach.slerp(_grips[GRIP][id],close*.72),let_go)
      actor.set_bone_pose_rotation(_bones[id],q)
    if k<4:
      if touch>.0: _plant(actor,k,to_grip*_planted[i*4+k],touch)
      var end := tr*actor.get_bone_global_pose(_tips[k]).origin
      pads[i*4+k] = Vector4(end.x*100.,-end.y*100.,touch,touch*press)

func pose(clock: float, freedom: float, nestled: float, release := 0.) -> Vector4:
  pressure = Vector4.ZERO
  var opacity := Vector4.ZERO
  for i in actors.size():
    var retreat := smoothstep(4.-i+.08,4.-i+.94,freedom*4.)
    opacity[i] = 1.-smoothstep(.0,.98,maxf(retreat,release))
    actors[i].visible = opacity[i]>.001
    if actors[i].visible:
      _pose(i,clock,freedom,nestled,retreat,release)
    else:
      wakes[i] = Vector2.ZERO
  return opacity
