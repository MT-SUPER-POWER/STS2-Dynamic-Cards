extends Node2D

# Coordinates belong to the combat UI. The original pile button, cards,
# holders and input stay untouched throughout the cue.
const Rocks := preload("rocks.gd")
const Meteor := preload("res://Sts2DynamicCards/debris/meteor.gdshader")
const Crater := preload("res://Sts2DynamicCards/debris/crater.gdshader")
const Ejecta := preload("res://Sts2DynamicCards/debris/ejecta.gdshader")
const Relay := preload("res://Sts2DynamicCards/debris/relay.gdshader")
const STEP := .087
const PEAK := .144
const END := 2.5
static var bits: MultiMesh
var meteor: ColorRect
var nose: MeshInstance2D
var crater: ColorRect
var spray := MultiMeshInstance2D.new()
var relay: ColorRect
var pile: Control
var age := -.37
var descent := .37
var marks: Array[WeakRef] = []
var delays := PackedFloat32Array()
var target := Vector2.ZERO

func _ready() -> void:
  set_process(false)
  meteor = _surface(self,Meteor,Vector2(576,1440),Vector2(288,1152))
  nose = Rocks.make(true)
  meteor.add_child(nose)
  nose.position = meteor.pivot_offset
  crater = _surface(self,Crater,Vector2(1344,768),Vector2(672,384))
  if not bits:
    bits = MultiMesh.new()
    bits.transform_format = MultiMesh.TRANSFORM_2D
    bits.mesh = QuadMesh.new()
    bits.mesh.size = Vector2(2,2)
    bits.instance_count = 256
    bits.custom_aabb = AABB(Vector3(-800,-920,-1),Vector3(1600,1700,2))
    for i in bits.instance_count:
      bits.set_instance_transform_2d(i,Transform2D.IDENTITY)
  spray.multimesh = bits
  spray.material = ShaderMaterial.new()
  spray.material.shader = Ejecta
  add_child(spray)
  relay = _surface(self,Relay,Vector2(490,240),Vector2(383,120))
  relay.hide()

func _surface(parent: Node, shader: Shader, dimensions: Vector2, center: Vector2) -> ColorRect:
  var rect := ColorRect.new()
  rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rect.size = dimensions
  rect.pivot_offset = center
  rect.material = ShaderMaterial.new()
  rect.material.shader = shader
  parent.add_child(rect)
  return rect

func start(button: Control, seconds: float) -> void:
  pile = button
  descent = seconds
  age = -seconds
  z_index = 12
  set_process(true)
  _process(.0)

func register(card: Control) -> float:
  # The game can deliver the entire group in only a handful of frames.
  # Stagger light and impacts, never the held nodes or the original tasks.
  var when := maxf(age,.085+marks.size()*STEP)
  marks.append(weakref(card))
  delays.append(when)
  return maxf(.0,when-age)

func _contact(i: int) -> Vector2:
  var card := marks[i].get_ref() as Control
  if not is_instance_valid(card) or not card.is_inside_tree():
    return target
  return to_local(card.get_global_transform()*Vector2(-30.,-174.))

func _process(delta: float) -> void:
  age += delta
  if not is_instance_valid(pile) or not pile.is_inside_tree() or age>END:
    queue_free()
    return
  target = to_local(pile.get_global_rect().get_center())
  visible = pile.is_visible_in_tree()
  var heading := Vector2(-1.08,1.).normalized()
  present(age,target,heading,.81)
  # Reveal the pile count again as soon as the traveling flare passes.
  crater.modulate.a = 1.-smoothstep(.34,1.13,age)
  crater.visible = crater.visible and age<1.13
  relay.hide()
  if marks.is_empty():
    return
  var front := target
  var tangent := Vector2.RIGHT
  var last := marks.size()-1
  var fade := 1.-smoothstep(delays[last]+PEAK,delays[last]+PEAK+.095,age)
  if age<.044 or fade<=.0:
    return
  for i in marks.size():
    var a := delays[i-1]+PEAK if i else .044
    var b := delays[i]+PEAK
    var end := _contact(i)
    var u := smoothstep(a,b,age)
    if i==0:
      var high := minf(front.y,end.y)-119.
      var e := Vector2(front.x+245.,high)
      var f := Vector2(end.x-164.,high+30.)
      tangent = (e-front).lerp(end-f,u)
      front = front.bezier_interpolate(e,f,end,u)
    else:
      tangent = end-front
      front = front.lerp(end,u)
    if age<=b:
      break
  trail(front,tangent,age,fade)

func trail(front: Vector2, tangent: Vector2, time: float, fade: float) -> void:
  relay.show()
  relay.rotation = tangent.angle()
  relay.position = front-relay.pivot_offset
  relay.scale = Vector2(.51+.49*fade,1.)
  relay.modulate.a = smoothstep(.0,.076,time)*fade
  relay.material.set_shader_parameter("time",time)

func present(time: float, site: Vector2, direction: Vector2, zoom: float) -> void:
  meteor.visible = time>=-descent and time<.18
  if meteor.visible:
    # Start just below the HUD. Project travel and apparent size together:
    # the last part covers the most screen space, still hitting at time zero.
    var u := clampf(1.+time/descent,.0,1.)
    var approach := .36*u/(1.-.64*u)
    var distance := -(1.-approach)*site.y*.89/direction.y
    meteor.position = site+direction*distance-meteor.pivot_offset
    meteor.rotation = Vector2.DOWN.angle_to(direction)
    meteor.scale = Vector2.ONE*zoom*lerpf(.068,1.32,approach)
    meteor.material.set_shader_parameter("time",time)
    meteor.material.set_shader_parameter("approach",approach)
    nose.material.set_shader_parameter("clock",time)
    nose.modulate.a = smoothstep(.015,.22,approach)*(1.-smoothstep(-.012,.116,time))
  crater.visible = time>=0. and time<END
  if crater.visible:
    crater.position = site-crater.pivot_offset
    crater.scale = Vector2.ONE*zoom
    crater.material.set_shader_parameter("time",time)
  spray.visible = time>=0. and time<2.05
  if spray.visible:
    spray.position = site
    spray.scale = Vector2.ONE*zoom
    spray.material.set_shader_parameter("time",time)
