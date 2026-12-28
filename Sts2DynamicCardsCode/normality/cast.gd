extends Node2D

const CAST := preload("res://Sts2DynamicCards/normality/cast.gdshader")
const HOLD := .18
const REEL := .17

var origin: Node2D
var flight: float
var socket: Vector2
var chain := ShaderMaterial.new()
var span := 0.0

func _init(source: Node2D, duration: float, show_art: bool, links: Texture2D) -> void:
  origin = source
  flight = duration
  socket = Vector2(0, -67 if show_art else -228)
  chain.shader = CAST
  chain.set_shader_parameter("links", links)
  material = chain
  # A short-lived bridge above the holders. It has no input surface and
  # is still owned by the receiving lock for cancellation / pool cleanup.
  top_level = true
  z_index = 1
  hide()

func _draw() -> void:
  draw_rect(Rect2(-12., -78., span + 56., 156.), Color.WHITE)

# Age is relative to impact. Sample the actual endpoints through fan,
# focus and layout changes. Never bridge to a hidden or recycled card.
func pose(target: Node2D, age: float) -> bool:
  if age >= HOLD + REEL or not is_instance_valid(origin) or origin.is_queued_for_deletion():
    return false
  if age < -flight or not origin.is_visible_in_tree() or not target.is_visible_in_tree():
    hide()
    return true
  var a := origin.to_global(socket)
  var b := target.to_global(socket)
  var unit := minf(origin.global_transform.x.length(), target.global_transform.x.length())
  if unit < .01 or absf(a.y - b.y) > unit * 153.0:
    hide()
    return true
  var length := a.distance_to(b) / unit
  if length < 70. or length > 500.:
    hide()
    return true
  show()
  if absf(length - span) > .1:
    span = length
    queue_redraw()
  global_transform = Transform2D((b-a).angle(),a).scaled_local(Vector2.ONE * unit)
  var travel := clampf(1. + age / flight, 0., 1.)
  var kick := clampf(1. - absf(age) / .12, 0., 1.)
  var wind := smoothstep(HOLD, HOLD + REEL, age)
  var arch := sin(PI * travel) * minf(48., span * .18)
  var bounce := sin(maxf(age,0.) * 49.) * kick * 12.
  chain.set_shader_parameter("span", span)
  chain.set_shader_parameter("flight", travel)
  chain.set_shader_parameter("reach", span * pow(travel, .82))
  chain.set_shader_parameter("bow", signf(b.x - a.x) * (-arch + bounce))
  chain.set_shader_parameter("recoil", kick)
  chain.set_shader_parameter("wind", wind)
  return true
