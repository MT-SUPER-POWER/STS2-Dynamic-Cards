extends "grip_view.gd"

# The stock Godot XR Tools hand and authored grips are used as data only.
# No controller, XR session or XR Tools script is loaded. See grips/README.md.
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
const REST := [Vector2(-155.,44.), Vector2(157.,-37.), Vector2(-81.,229.), Vector2(94.,230.)]
# Direction on the page, roll around the wrist, tilt off the paper and scale.
const ANGLES := [Vector4(71.,45.,12.,4.25),Vector4(43.,39.,9.,4.14),
  Vector4(110.,12.,15.,3.5),Vector4(76.,35.,18.,3.58)]
const DELAYS := [Vector4(0.,1.,2.,3.),Vector4(1.,0.,2.,3.),
    Vector4(3.,1.,0.,2.),Vector4(0.,2.,1.,3.)]
var _materials: Array[ShaderMaterial] = []
var _tips := PackedInt32Array()
var _bones := PackedInt32Array()
var _grips: Array[Array] = []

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
  var pressure_at_wrist := tension*(1.-let_go)+miss*.62
  var settings: Vector4 = ANGLES[i]
  var wrist: Vector2 = REST[i]
  var wind := sin(angle+phase)
  if wandering:
    # Stay close to the bevel: the fingers feel for the next grip while
    # the wrist glides along it. Only the last, failed catch slips away.
    if i<2:
      wrist.y += 8.*wind+3.*sin(beat-.9)
      if i==1: wrist.y += 10.*_reach(t,4.04,4.91,5.32,6.95)
    else:
      wrist.x += side*(6.*wind+2.5*sin(beat))
    settings.x += 3.4*cos(angle+phase)+1.8*sin(beat)
    settings.y += 3.2*sin(beat-.7)
  if i<2:
    wrist.x += side*(4.*nestled-3.*retreat)
    wrist.y += 21.*freedom+47.*let_go-22.*lift+9.*miss
    wrist += Vector2(-12.,-24.)*release
    cuffs[i] = wrist.y
    pressure[i] = pressure_at_wrist*wake
    pressure[i+2] = wake*(1.-release)
  else:
    wrist.y += 6.*retreat
  settings.x += (7.*lift-4.*miss)
  var axes := _orient(deg_to_rad(settings.x),deg_to_rad(settings.y),deg_to_rad(settings.z))
  axes = axes.scaled(Vector3(side,1.,1.)*settings.w)*Basis.from_scale(Vector3(.90,.96,1.04))
  var tr := Transform3D(axes,Vector3(wrist.x*.01,-wrist.y*.01,0.))
  actor.transform = tr
  var direction := Vector2(-axes.z.x,axes.z.y).normalized()
  roots[i] = Vector4(wrist.x,wrist.y,direction.x,direction.y)
  wakes[i] = Vector2(wake,pressure_at_wrist)
  var loose: Array = _grips[RELAXED[i]]
  var firm: Array = _grips[PRESSED[i]]
  for k in 5:
    var lag: float = .12*DELAYS[i][k] if k<4 else .22
    var load_at_pad := 0.
    for j in 3:
      var id := k*3+j
      var delay := lag+.06*j
      var pulse := .5+.5*sin(beat-delay*2.-.37*k)
      var bend := _bend(i,k,t-delay,angle-delay*TAU/LOOP,pulse)
      load_at_pad = clampf(bend,0.,1.)
      var q: Quaternion = loose[id].slerp(firm[id],load_at_pad)
      if let_go>0.:
        var reach: Quaternion = _grips[SOFT][id]
        var close := _reach(t-.46*delay,8.76,9.07,9.14,9.62)
        q = q.slerp(reach.slerp(_grips[GRIP][id],close*.72),let_go)
      actor.set_bone_pose_rotation(_bones[id],q)
    if k<4:
      var end := tr*actor.get_bone_global_pose(_tips[k]).origin
      var contact := smoothstep(.05,.71,load_at_pad)*(1.-let_go+miss)
      pads[i*4+k] = Vector4(end.x*100.,-end.y*100.,contact,contact*pressure_at_wrist)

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
