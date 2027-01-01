extends "grip_view.gd"

const FILL := preload("res://preview/guilty/toon_hand.gdshader")
const OUTLINE := preload("res://preview/guilty/toon_hand_outline.gdshader")
const MODEL := "res://preview/guilty/grasp.glb"
const Motion := preload("res://previewCode/guilty/grip_motion.gd")
const Drawing := preload("res://previewCode/guilty/ink_hands.gd")
enum { PINCH, RAKE, REACH, TRACE }
const SHAPES := [&"Pinch", &"Rake", &"Reach", &"Trace"]
# Side grips turn downward; the lower hands wrap into the page.
const HINGES := [Vector2(.63,.22),Vector2(.40,.27),Vector2(.08,.55),Vector2(.21,.47)]
# Wrist on the rail, scale, last combat and the order in which digits close.
const GRIPS := [
  [Vector2(-158, 39), .666, 1, Vector4i(0,1,2,3)],
  [Vector2(158,-26), .63, 2, Vector4i(0,2,3,1)],
  [Vector2(-80,221), .57, 3, Vector4i(2,0,1,3)],
  [Vector2(93,221), .55, 4, Vector4i(0,3,1,2)],
]

const Finger := preload("res://previewCode/guilty/finger_chain.gd")

class Hand:
  var skeleton: Skeleton3D
  var skin: MeshInstance3D
  var motion := Motion.new()
  var fingers: Array[Finger] = []
  var contact: int
  var cuff: int
  var cuff_rest: Quaternion

  func _init(node: MeshInstance3D, hinge: Vector2) -> void:
    skin = node
    skeleton = node.get_node(node.skeleton)
    cuff = skeleton.find_bone("Cuff")
    cuff_rest = skeleton.get_bone_rest(cuff).basis.get_rotation_quaternion()
    var data: Dictionary = node.get_meta("extras")
    contact = int(data.contact_finger)
    for i in 5:
      fingers.append(Finger.new(skeleton,data,i,hinge))

var hands: Array[Hand] = []
var drawing := Drawing.new()
var _fills: Array[ShaderMaterial] = []
var _ink := ShaderMaterial.new()

func _set_painted(value: bool) -> void:
  for fill in _fills:
    fill.set_shader_parameter("painted",value)
    fill.next_pass = _ink if value else null

func _mount(rig: Node) -> void:
  add_child(rig)
  drawing.scale = Vector2(size)/FIELD.size
  drawing.position = -FIELD.position*drawing.scale
  add_child(drawing)
  _ink.shader = OUTLINE
  for side in [-1.,1.]:
    var fill := ShaderMaterial.new()
    fill.shader = FILL
    fill.set_shader_parameter("side",side)
    fill.next_pass = _ink
    _fills.append(fill)
  for i in GRIPS.size():
    var mesh := rig.find_child(SHAPES[i],true,false) as MeshInstance3D
    if not mesh or not mesh.skin or not mesh.has_meta("extras"):
      push_error("Missing skinned Guilty hand: "+SHAPES[i])
      return
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mesh.material_override = _fills[i%2]
    var hand := Hand.new(mesh,HINGES[i])
    hands.append(hand)
    actors.append(hand.skeleton)

# The anchor follows the card, not the current palm. When a pad has
# landed the palm can still press into the grip without towing the nails.
func _wrist(i: int, clock: float, freedom: float, nestled: float, retreat: float, release: float, anchor: bool) -> Transform3D:
  var motion := hands[i].motion
  var slot: Array = GRIPS[i]
  var wrist: Vector2 = slot[0]
  var side := signf(wrist.x)
  var a := clock*TAU/Motion.LOOP+1.76*i
  var breath := sin(3.*a-.37*sin(3.*a))
  var open := smoothstep(.61,1.,freedom) if i == PINCH else 0.
  var travel := (motion.place if anchor else motion.travel) if wandering else 0.
  var loose := motion.loose if wandering and not anchor else 0.
  var depth := motion.depth if wandering and not anchor else 1.
  var drift := motion.drift if wandering and not anchor else 0.
  var press := motion.pressure*(1.-open) if not anchor else 0.
  var soft := 0. if anchor else 1.
  var roll := 0.
  if i >= REACH:
    wrist.x += side*(travel-3.*drift+soft*1.6*breath)
    wrist.y += 16.*(1.-depth)+19.*retreat+5.*freedom+soft*1.3*breath+1.65*press
    if i == TRACE and wandering and not anchor:
      wrist.x -= 3.6*smoothstep(.35,.86,motion.age/motion.duration)*(1.-loose)
    roll = (5. if i == REACH else -9.)+.13*travel+5.*drift-6.*loose
  else:
    wrist.x += side*(11.*(1.-depth)+4.*loose-5.*nestled-5.*open-1.8*press)
    wrist.y += 19.*freedom+43.*open+16.*retreat-travel+3.7*drift+1.45*breath*soft+2.5*press
    wrist += Vector2(-15.,-31.)*release
    roll = (-3. if i == RAKE else 0.)+6.*loose+5.*drift-2.4*press+3.*open+10.*release
  roll += soft*1.6*sin(2.*a)
  var yaw := -12.*(1.-depth) + 5.*drift + 3.*press + 3.*soft*sin(a)
  var pitch := 8.*loose - 3.*press + 1.2*breath*soft
  var basis := Basis(Vector3.BACK,deg_to_rad(roll))*Basis(Vector3.UP,deg_to_rad(yaw))
  basis *= Basis(Vector3.RIGHT,deg_to_rad(pitch))
  basis = basis.scaled(Vector3(-side,1.,1.)*float(slot[1])*(1.-.05*nestled))
  var height := .054+.071*loose+.036*(1.-depth)-.015*press
  return Transform3D(basis,Vector3(wrist.x*.01,-wrist.y*.01,height))

func _pose_hand(i: int, time: float, freedom: float, nestled: float, retreat: float, release: float) -> void:
  var hand := hands[i]
  var motion := hand.motion
  motion.sample(i,time,freedom)
  var palm := _wrist(i,time,freedom,nestled,retreat,release,false)
  var anchor := _wrist(i,time,freedom,nestled,retreat,release,true)
  var to_palm := palm.affine_inverse()
  hand.skeleton.transform = palm
  var lag := motion.drift*(13. if i >= REACH else -7.)-6.*motion.loose if wandering else 0.
  var sway := 2.8*sin(2.*TAU*time/Motion.LOOP+1.32*i)+3.5*motion.pressure
  var tail := Quaternion(Vector3.BACK,deg_to_rad(lag+sway))
  hand.skeleton.set_bone_pose_rotation(hand.cuff,tail*hand.cuff_rest)
  var order: Vector4i = GRIPS[i][3]
  var peel := maxf(retreat,release)
  for k in 5:
    var f := hand.fingers[k]
    motion.articulate(f,i,k,order[k] if k < 4 else 1,time,freedom,peel)
    if f.contact > 0.:
      var target := anchor*f.planted
      target.z = .015
      # The right hand scratches a short distance after it takes the load.
      if i == RAKE:
        target.y -= .043*smoothstep(.29,.66,motion.age-.041*order[k])
      elif i == TRACE and k < 2 and wandering:
        var step := motion.age/motion.duration - .42*k
        target.x -= .031*smoothstep(.27,.55,step)
      f.pin(to_palm*target)
    f.apply(hand.skeleton)
    if k < 4:
      var tip := palm*f.tip()
      pads[4*i+k] = Vector4(tip.x*100.,-tip.y*100.,f.contact,f.pressure)
  var wrist := Vector2(palm.origin.x,-palm.origin.y)*100.
  var reach := palm.basis*hand.fingers[hand.contact].planted
  var axis := Vector2(reach.x,-reach.y).normalized()
  var depth := (motion.depth if wandering else 1.)*(1.-retreat)
  var grip := motion.pressure*(1.-peel)
  if i < REACH:
    cuffs[i] = wrist.y
    pressure[i] = grip*depth
    pressure[i+2] = depth*(1.-peel)
  roots[i] = Vector4(wrist.x,wrist.y,axis.x,axis.y)
  wakes[i] = Vector2(depth,grip)

func pose(clock: float, freedom: float, nestled: float, release := 0.) -> Vector4:
  var flat := painted
  if disable_3d != flat:
    disable_3d = flat
    msaa_2d = Viewport.MSAA_4X if flat else Viewport.MSAA_DISABLED
  drawing.visible = flat
  var remaining := 5. - 4.*freedom
  var opacity := Vector4.ZERO
  pressure = Vector4.ZERO
  if not flat:
    _ink.set_shader_parameter("freedom",freedom)
    for fill in _fills:
      fill.set_shader_parameter("freedom",freedom)
      fill.set_shader_parameter("release",release)
  for i in hands.size():
    var threshold := float(GRIPS[i][2])
    var retreat := 1.-smoothstep(threshold-.95,threshold-.08,remaining)
    roots[i] = Vector4.ZERO
    wakes[i] = Vector2.ZERO
    opacity[i] = 1.-smoothstep(.08,.96,maxf(retreat,release))
    actors[i].visible = opacity[i] > .001
    if actors[i].visible: _pose_hand(i,clock,freedom,nestled,retreat,release)
  if flat: drawing.draw_pose(hands)
  return opacity
