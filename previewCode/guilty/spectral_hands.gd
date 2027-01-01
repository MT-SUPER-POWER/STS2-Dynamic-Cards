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
# Each time marks the last part of a slip. Start loading the fingers well
# before this point, then use the new landing only while hidden in mist.
const ROUTE_LENGTH := 4.*LOOP
const ROUTES := [
  [Vector2(1.44,-63.),Vector2(5.76,-18.),Vector2(11.44,6.),Vector2(16.52,-39.),
    Vector2(21.29,-12.),Vector2(25.83,-72.),Vector2(30.32,-31.),Vector2(35.76,-18.)],
  [Vector2(2.18,-29.),Vector2(6.72,7.),Vector2(12.18,52.),Vector2(17.02,-4.),
    Vector2(22.46,31.),Vector2(27.55,-32.),Vector2(32.18,44.),Vector2(36.72,7.)],
  [Vector2(.19,31.),Vector2(4.72,-8.),Vector2(10.19,-25.),Vector2(15.16,20.),
    Vector2(20.01,-14.),Vector2(24.98,37.),Vector2(30.09,9.),Vector2(34.72,-8.)],
  [Vector2(2.87,-44.),Vector2(7.94,5.5),Vector2(12.87,-26.),Vector2(18.12,18.),
    Vector2(23.54,-47.),Vector2(28.34,-8.),Vector2(33.42,-32.),Vector2(37.94,5.5)],
]
const PACE := Vector4(.98,1.,1.08,.96)
const PLANT := [Vector4(.36,.74,.77,.79),Vector4(.65,.68,.72,.81),
  Vector4(.50,.60,.62,.70),Vector4(.57,.63,.70,.70)]
const DELAYS := [Vector4(0.,1.,2.,3.),Vector4(1.,0.,2.,3.),
    Vector4(3.,1.,0.,2.),Vector4(0.,2.,1.,3.)]
# When each pad starts to lose pressure. Contact outlasts grip strength.
const FATIGUE := [Vector4(.49,.63,.34,.17),Vector4(.61,.53,.35,.21),
  Vector4(.29,.62,.43,.22),Vector4(.52,.64,.32,.14)]
const HIDDEN := 1.04
var _materials: Array[ShaderMaterial] = []
var _planted := PackedVector3Array()
var _tips := PackedInt32Array()
var _bones := PackedInt32Array()
var _grips: Array[Array] = []
var focus := 0.
var _paused := 0.

# Pause the route, not the card clock. A hovered grip keeps its landing
# even if a later stop would have passed while the user was inspecting it.
func aim(hovered: bool, delta: float) -> void:
  if hovered or focus>0.:
    _paused = fposmod(_paused+delta,ROUTE_LENGTH)
  focus = move_toward(focus,1. if hovered else 0.,delta/(.44 if hovered else .58))

func reset_aim() -> void:
  focus = 0.
  _paused = 0.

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

# Return local time and a fixed landing, never a visible interpolation
# along the edge. Change banks in the interval completely under the fog.
static func _stop(i: int, time: float) -> Vector3:
  var stops: Array = ROUTES[i]
  var current := stops.size()-1
  for j in stops.size():
    if time<stops[j].x: break
    current = j
  var part := fposmod(time-stops[current].x,ROUTE_LENGTH)/PACE[i]
  var next: Vector2 = stops[(current+1)%stops.size()]
  var shift: float = stops[current-1 if part<HIDDEN else current].y
  # Retain the short, deliberate downward scratch at the right-hand grip.
  if i==1:
    shift += 4.5*(1. if part<HIDDEN else smoothstep(2.12,2.84,part))
  return Vector3(part,shift,fposmod(next.x-time,ROUTE_LENGTH))

static func _descent(t: float) -> float:
  # Surface travel, independent of how far the palm has sagged. Slip a
  # little, find purchase, slip again, then accelerate through the fog.
  # The last segment has no ease-out: there is no support left to stop it.
  var creep := .12*smoothstep(-1.52,-.79,t)
  var slip := .23*smoothstep(-.57,.09,t)
  var fall := maxf(0.,(t+.22)/1.22)
  return creep+slip+.65*fall*fall

static func _bend(i: int, finger: int, t: float, angle: float, pulse: float, probe: float) -> float:
  # An exploratory finger, a rake, a spreading fan and two walking
  # fingertips. The supporting fingers keep their purchase.
  match i:
    0:
      if finger==0: return .27+.14*pulse-.38*probe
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
  # Solve the loaded pose first. Interpolating the position through full
  # extension would make a straight finger snap when friction gives way.
  var goal := target-a.origin
  var span := proximal.length()+chord.length()
  var start := .94*span
  if goal.length()>start:
    var reach := .049*span
    goal = goal.normalized()*(start+reach*(1.-exp((start-goal.length())/reach)))
  var joint := Chain.pinned_joint(proximal,chord,goal)
  var lift := Chain.swing(proximal.normalized(),joint.normalized())
  var curl := Chain.swing(chord.normalized(),(goal-joint).normalized())
  var first_rot := a.basis.get_rotation_quaternion()
  var parent := first_rot*actor.get_bone_pose_rotation(first).inverse()
  var pinned := lift*first_rot
  var middle_rot := actor.get_bone_pose_rotation(second)
  actor.set_bone_pose_rotation(first,actor.get_bone_pose_rotation(first).slerp(parent.inverse()*pinned,weight))
  actor.set_bone_pose_rotation(second,middle_rot.slerp(pinned.inverse()*curl*b.basis.get_rotation_quaternion(),weight))

func _pose(i: int, clock: float, freedom: float, nestled: float, retreat: float, release: float) -> void:
  var actor := actors[i]
  var t := fposmod(clock,LOOP)
  var side := 1. if i%2==0 else -1.
  var angle := t*TAU/LOOP
  var phase: float = PHASE[i]
  var beat := angle*2.+phase+.42*sin(angle+phase)
  var tension := .5+.5*sin(beat)
  var let_go := smoothstep(.61,1.,freedom) if i==0 else 0.
  var miss := _reach(t,8.76,9.07,9.14,9.64)*let_go
  var lift := _reach(t,7.66,8.86,8.97,9.86)*let_go
  var wake := .86+.08*cos(angle+phase)+.05*tension
  # Preserve the portrait's original pulse independently of the new grips.
  var portrait := tension*(1.-let_go)+miss*.62
  var route := _stop(i,fposmod(clock-_paused,ROUTE_LENGTH))
  var part := route.x
  var hold := smoothstep(0.,1.,focus)*(1.-let_go)
  # Keep the last failed catch intact. Every earlier stage needs to pass
  # completely out of sight before the anchor changes, including stage 2.
  var final_hand := smoothstep(.75,1.,freedom) if i==0 else 0.
  var roaming := (1.-final_hand) if wandering else 0.
  var roam := (1.-hold)*roaming
  # Brace before the pull crosses the stop boundary. The palm moves
  # against the planted pads, then slips out of sight still clenched.
  var pull_time := part if part<HIDDEN else -route.z/PACE[i]
  # On a countdown loss the same struggle ends under the fog, with no
  # following reach. The final hand's failed catch has its own timing.
  if retreat>0.:
    pull_time = maxf(pull_time,lerpf(-.65,.97,retreat))
    if pull_time>=0.: part = pull_time
  var leaving := part<HIDDEN
  var strain := smoothstep(-1.92,-1.43,pull_time)*roam
  var catch_again := _reach(pull_time,-.99,-.77,-.61,-.34)*roam
  var exhausted := smoothstep(-.42,.85,pull_time)*strain
  # Only the returning wrist rolls open. Keep the outgoing palm facing
  # the rail even as the knuckles are swallowed by the mist.
  var free := 0. if leaving else (1.-smoothstep(1.50,1.83,part))*roam
  var under := _reach(part,.55,.96,1.15,1.80)*roam
  var strike := _reach(part,1.62,1.79,1.84,2.09)*roam
  var shift := route.y*(1.-let_go) if wandering else 0.
  var press := _reach(part,1.61,1.81,2.38,3.14)+.57*_reach(part,3.36,3.86,4.21,4.68)
  press *= smoothstep(.0,.68,route.z)
  var effort := strain*(.91+.09*catch_again)*(1.-.70*exhausted)*(1.-smoothstep(.75,.92,part) if leaving else 1.)
  press = lerpf(maxf(press,effort),.94,hold)*(1.-let_go)*(1.-release)
  immersion[i] = under
  var settings: Vector4 = ANGLES[i]
  var wrist: Vector2 = REST[i]
  if i<2: wrist.y += shift
  else: wrist.x += shift
  if i<2:
    wrist.x += side*4.*nestled
    wrist.y += 21.*freedom+47.*let_go-22.*lift+9.*miss
    wrist += Vector2(-12.,-24.)*release
    var light := wake*(1.-smoothstep(.08,.94,retreat))
    pressure[i] = portrait*light
    pressure[i+2] = light*(1.-release)
  settings.x += 7.*lift-4.*miss
  var scale := Basis.from_scale(Vector3(side,1.,1.)*settings.w)
  var shape := Basis.from_scale(Vector3(.90,.96,1.04))
  var anchor := scale*_orient(deg_to_rad(settings.x),deg_to_rad(settings.y),deg_to_rad(settings.z))*shape
  var planted := Transform3D(anchor,Vector3(wrist.x*.01,-wrist.y*.01,0.))
  # Move the contact frame DOWN the card. Do not interpolate back to the
  # starting height at the end of the pull, including while hovering.
  var inward := Vector2(side,-.5) if i<2 else Vector2.UP
  var distance := minf(70.,120.-wrist.y) if i<2 else 25.
  var slide := distance*_descent(pull_time)*roaming
  wrist.y += slide
  # The contact streak follows recent travel, not the amount of force.
  # It vanishes while the fingers briefly stop the descent.
  var recent := distance*(_descent(pull_time)-_descent(pull_time-.18))
  drag[i] = clampf(recent/7.,0.,1.)*roam*(1.-under)
  # The wrist sinks relative to its pads. One last effort briefly takes
  # up some of the slack. No finger opens to initiate this movement.
  var sag := strain*(4.1+2.1*exhausted)-2.2*catch_again
  wrist += Vector2(-side*.28,1.)*sag*(1. if i<2 else .42)
  if not leaving:
    var away := Vector2(-22.*side,19.) if i<2 else Vector2(4.*side,19.)
    wrist += away*(1.-smoothstep(1.37,1.76,part))*roam
  wrist += inward*(2.1*press+2.*strike)
  if i<2: cuffs[i] = wrist.y
  var leverage := 1. if i<2 else .52
  var turn := deg_to_rad(settings.x+4.*free-1.6*press+leverage*(2.6*strain+3.*exhausted)-2.4*strike)
  var lift_off := 0. if leaving else under
  var roll := deg_to_rad(settings.y-6.*free+3.2*press+5.*lift_off+3.*strike-4.*exhausted*leverage)
  var pitch := deg_to_rad(settings.z+8.*free+3.*press+8.*lift_off-3.2*strain*leverage)
  var axes := scale*_orient(turn,roll,pitch)*shape
  var tr := Transform3D(axes,Vector3(wrist.x*.01,-wrist.y*.01,0.))
  actor.transform = tr
  var to_local_grip := tr.affine_inverse()
  var direction := Vector2(-axes.z.x,axes.z.y).normalized()
  roots[i] = Vector4(wrist.x,wrist.y,direction.x,direction.y)
  wakes[i] = Vector2(wake,press)
  var loose: Array = _grips[RELAXED[i]]
  var firm: Array = _grips[PRESSED[i]]
  var load_strength := maxf(strain,strike)
  for k in 5:
    var lag: float = .12*DELAYS[i][k] if k<4 else .22
    var fatigue: float = FATIGUE[i][k] if k<4 else .62
    var spent := smoothstep(fatigue-.24,fatigue+.24,pull_time)*strain
    # Loss of strength is not a release. Only the advancing mist breaks
    # contact on the way down, including for the last supporting pad.
    var touch := 1.
    if leaving:
      touch -= smoothstep(.56+.27*fatigue,.99,under)
    elif wandering:
      touch = smoothstep(1.53+lag*.23,1.76+lag*.23,part)
    var resting := touch
    var probe := _reach(part,2.08,2.51,2.67,3.26)
    if i==0 and k==0: touch *= 1.-probe
    if i==2 and k!=1: touch *= .6+.4*sin(beat-lag)
    if i==3 and k<2: touch *= smoothstep(-.85,.36,sin(3.*angle+2.42*k-.34))
    touch = lerpf(lerpf(touch,resting,load_strength),1.,hold)*(1.-let_go)*(1.-release)
    for j in 3:
      var id := k*3+j
      var delay := lag+.06*j
      var pulse := .5+.5*sin(beat-delay*2.-.37*k)
      var bend := _bend(i,k,t-delay,angle-delay*TAU/LOOP,pulse,probe)
      var flex := lerpf(bend,.10+.44*under,free)+press*(.09+.032*j)
      # The distal joint resists being pried straight. On the return the
      # knuckles close first and the tip hooks over a fraction later.
      var hook := _reach(part,1.44+delay*.32,1.72+delay*.32,1.89,2.09)*roam
      flex += strain*(.04+.045*j)+hook*(.16+.034*j)+catch_again*.09-spent*(.12-.04*j)
      var q: Quaternion = loose[id].slerp(firm[id],clampf(flex,0.,1.))
      if let_go>0.:
        var reach: Quaternion = _grips[SOFT][id]
        var close := _reach(t-.46*delay,8.76,9.07,9.14,9.62)
        q = q.slerp(reach.slerp(_grips[GRIP][id],close*.72),let_go)
      actor.set_bone_pose_rotation(_bones[id],q)
    if k<4:
      if touch>.0:
        # The weaker fingers start sliding first; the last pad carries
        # the load. All four follow the same downhill path, never opening
        # away from the face to initiate the fall.
        var contact := planted*_planted[i*4+k]
        var slip_time := pull_time+(.22 if i<2 else .10)*(.54-fatigue)
        contact.y -= .01*distance*_descent(slip_time)*roaming
        _plant(actor,k,to_local_grip*contact,touch)
      var end := tr*actor.get_bone_global_pose(_tips[k]).origin
      pads[i*4+k] = Vector4(end.x*100.,-end.y*100.,touch,touch*press*(1.-.66*spent))

func pose(clock: float, freedom: float, nestled: float, release := 0.) -> Vector4:
  pressure = Vector4.ZERO
  var opacity := Vector4.ZERO
  for i in actors.size():
    var retreat := clampf(freedom*4.-(4.-i),0.,1.)
    opacity[i] = (1.-smoothstep(.73,1.,retreat))*(1.-smoothstep(.0,.98,release))
    actors[i].visible = opacity[i]>.001
    if actors[i].visible:
      _pose(i,clock,freedom,nestled,retreat,release)
      opacity[i] *= 1.-smoothstep(.79,.99,immersion[i])
      actors[i].visible = opacity[i]>.001
    else:
      immersion[i] = 0.
      drag[i] = 0.
      wakes[i] = Vector2.ZERO
  return opacity
