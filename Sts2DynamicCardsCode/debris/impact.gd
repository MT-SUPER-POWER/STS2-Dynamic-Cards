extends Node2D

# Coordinates belong to the combat UI. The original pile button, cards,
# holders and input stay untouched throughout the cue.
const Rocks := preload("rocks.gd")
const Wreckage := preload("wreckage.gd")
const Rupture := preload("res://Sts2DynamicCards/debris/rupture.gdshader")
const Wake := preload("discard_wake.gd")
const Meteor := preload("res://Sts2DynamicCards/debris/meteor.gdshader")
const Crater := preload("res://Sts2DynamicCards/debris/crater.gdshader")
const Ejecta := preload("res://Sts2DynamicCards/debris/ejecta.gdshader")
const Relay := preload("res://Sts2DynamicCards/debris/relay.gdshader")
const SITE_OFFSET := Vector2(85.,-26.)
const RIM := Vector2(-30.,-188.)
const HEADING := Vector2(-1.08,1.)
const ZOOM := .81
const CAPACITY := 10
const FIRST := .195
const STEP := .048
const PEAK := .144
const END := 1.55
static var hardware: MultiMesh
static var bits: MultiMesh
static var fragments: MultiMesh
var meteor: ColorRect
var nose: MeshInstance2D
var crater: ColorRect
var spray := MultiMeshInstance2D.new()
var relay := MultiMeshInstance2D.new()
var burst := MultiMeshInstance2D.new()
var pile: Control
var age := -.37
var descent := .37
var marks: Array[WeakRef] = []
var delays := PackedFloat32Array()
var launches := PackedFloat32Array()
var arrivals := PackedVector4Array()
var target := Vector2.ZERO

func _ready() -> void:
  set_process(false)
  meteor = _surface(Meteor,Vector2(576,1440),Vector2(288,1152))
  nose = Rocks.make(true)
  meteor.add_child(nose)
  nose.position = meteor.pivot_offset
  crater = _surface(Crater,Vector2(1344,768),Vector2(672,384))
  if not bits:
    hardware = _instances(Wreckage.mesh(),8,AABB(Vector3(-480,-2100,-1),Vector3(5000,2530,2)))
    bits = _quads(256,AABB(Vector3(-800,-920,-1),Vector3(1600,1700,2)))
    fragments = _quads(CAPACITY*64,AABB(Vector3(-600,-1600,-1),Vector3(4600,2200,2)))
  _particles(spray,bits,Ejecta)
  _particles(relay,fragments,Relay)
  _particles(burst,hardware,Rupture)
  burst.material.set_shader_parameter(&"painting",load("res://images/packed/card_portraits/status/debris.png"))
  arrivals.resize(CAPACITY)

func _quads(count: int, bounds: AABB) -> MultiMesh:
  var quad := QuadMesh.new()
  quad.size = Vector2(2,2)
  return _instances(quad,count,bounds)

func _instances(geometry: Mesh, count: int, bounds: AABB) -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.mesh = geometry
  mesh.instance_count = count
  mesh.custom_aabb = bounds
  for i in count:
    mesh.set_instance_transform_2d(i,Transform2D.IDENTITY)
  return mesh

func _particles(node: MultiMeshInstance2D, mesh: MultiMesh, shader: Shader) -> void:
  node.multimesh = mesh
  node.material = ShaderMaterial.new()
  node.material.shader = shader
  add_child(node)
  node.hide()

func _surface(shader: Shader, dimensions: Vector2, center: Vector2) -> ColorRect:
  var rect := ColorRect.new()
  rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rect.size = dimensions
  rect.pivot_offset = center
  rect.material = ShaderMaterial.new()
  rect.material.shader = shader
  add_child(rect)
  return rect

func start(button: Control, seconds: float) -> void:
  pile = button
  descent = seconds
  age = -seconds
  z_index = 12
  set_process(true)
  _process(.0)

static func departure_time(index: int) -> float:
  return .023+.004*index

func register(frame: Node2D) -> float:
  # The game can deliver the whole hand in one frame. Only stagger our
  # overlays. Keep a short arc even if damage resolution arrives late.
  if marks.size()>=CAPACITY:
    return 0.
  var when := maxf(age+.054,FIRST if delays.is_empty() else delays[-1]+STEP)
  marks.append(weakref(frame))
  delays.append(when)
  launches.append(maxf(age,departure_time(launches.size())))
  return when-age

func follow(fly: Node2D, card: Control) -> void:
  var wake := Wake.new()
  fly.add_child(wake)
  wake.track(card)

func _process(delta: float) -> void:
  age += delta
  var finish := END if delays.is_empty() else maxf(END,delays[-1]+PEAK+.53)
  if not is_instance_valid(pile) or not pile.is_inside_tree() or age>finish:
    queue_free()
    return
  var transform_to_ui := get_global_transform_with_canvas().affine_inverse()
  var center := transform_to_ui*pile.get_global_transform_with_canvas()*(pile.size*.5)
  target = center+SITE_OFFSET
  visible = pile.is_visible_in_tree()
  present(age,target,ZOOM)
  arrivals.fill(Vector4.ZERO)
  for i in marks.size():
    # The overlay dies on detach even if its NCard is reused by the pool.
    var frame := marks[i].get_ref() as Node2D
    if not is_instance_valid(frame) or frame.is_queued_for_deletion() or not frame.is_visible_in_tree():
      continue
    var rim := transform_to_ui*frame.get_global_transform_with_canvas()*RIM
    aim(i,rim,delays[i],launches[i])
  launch()

func aim(i: int, rim: Vector2, reveal: float, departure: float) -> void:
  var contact := reveal+PEAK
  var offset := rim-target
  var duration := contact-departure
  arrivals[i] = Vector4(offset.x,offset.y,duration,age-contact)

func launch() -> void:
  for hit in arrivals:
    if hit.z>0. and hit.w>=-hit.z and hit.w<.52:
      relay.position = target
      relay.material.set_shader_parameter(&"arrivals",arrivals)
      relay.show()
      return
  relay.hide()

func present(time: float, site: Vector2, zoom: float) -> void:
  target = site
  age = time
  meteor.visible = time>=-descent and time<.24
  if meteor.visible:
    # Start just below the HUD. Project travel and apparent size together:
    # the last part covers the most screen space, still hitting at time zero.
    var u := clampf(1.+time/descent,.0,1.)
    var approach := .36*u/(1.-.64*u)
    var direction := HEADING.normalized()
    var distance := -(1.-approach)*site.y*.89/direction.y
    meteor.position = site+direction*distance-meteor.pivot_offset
    meteor.rotation = Vector2.DOWN.angle_to(direction)
    meteor.scale = Vector2.ONE*zoom*lerpf(.068,1.32,approach)
    meteor.material.set_shader_parameter("time",time)
    meteor.material.set_shader_parameter("approach",approach)
    nose.material.set_shader_parameter("clock",time)
    nose.modulate.a = smoothstep(.015,.22,approach)*(1.-smoothstep(-.012,.116,time))
  crater.visible = time>=0. and time<.42
  if crater.visible:
    crater.position = site-crater.pivot_offset
    crater.scale = Vector2.ONE*zoom
    crater.material.set_shader_parameter("time",time)
  # The initial spray is independent of hand callbacks and of the
  # meteor zoom. Use the actual visible area, including wide windows.
  burst.visible = time>=0. and time<.54
  if burst.visible:
    var top_right := get_global_transform_with_canvas().affine_inverse()*(get_viewport_rect().size*Vector2.RIGHT)
    burst.position = site
    burst.material.set_shader_parameter(&"span",(top_right-site).abs())
    burst.material.set_shader_parameter(&"time",time)
  spray.visible = time>=0. and time<1.24
  if spray.visible:
    spray.position = site
    spray.scale = Vector2.ONE*zoom
    spray.material.set_shader_parameter("time",time)
