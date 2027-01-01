extends Line2D

# Keep a short history of actual on-screen centers. No duplicated game
# bezier, trail suppression, RNG or writes to the pooled card.
const Fire := preload("res://Sts2DynamicCards/debris/discard_wake.gdshader")
const LIFETIME := .185
var source: WeakRef
var clock := 0.
var times := PackedFloat32Array()

func _ready() -> void:
  width = 57.
  texture_mode = Line2D.LINE_TEXTURE_STRETCH
  material = ShaderMaterial.new()
  material.shader = Fire
  set_process(false)

func track(card: Control) -> void:
  source = weakref(card)
  set_process(true)

func _process(delta: float) -> void:
  var card := source.get_ref() as Control
  if not is_instance_valid(card) or not card.is_visible_in_tree() or card.is_queued_for_deletion():
    queue_free()
    return
  var center := get_global_transform_with_canvas().affine_inverse()*card.get_global_transform_with_canvas().origin
  advance(delta,center)

func advance(delta: float, center: Vector2) -> void:
  clock += delta
  while not times.is_empty() and clock-times[0]>LIFETIME:
    times.remove_at(0)
    remove_point(0)
  if times.is_empty() or get_point_position(get_point_count()-1).distance_squared_to(center)>1.:
    times.append(clock)
    add_point(center)
  visible = get_point_count()>1
  if visible:
    var span := center.distance_to(get_point_position(0))
    modulate.a = smoothstep(0.,142.,span)
    material.set_shader_parameter(&"time",clock)

func restart() -> void:
  clear_points()
  times.clear()
  clock = 0.
  hide()
