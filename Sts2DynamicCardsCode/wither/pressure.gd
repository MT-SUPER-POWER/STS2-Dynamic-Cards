extends Node2D

# Limit the screen reads to the two contact strips. Draw
# each displaced patch immediately after its own copy and before the hands.
const CRUSH := preload("res://Sts2DynamicCards/wither/pressure.gdshader")
const BANDS := [Rect2(-173, -163, 121, 236), Rect2(78, -62, 95, 265)]
const START := .315
const END := 1.105
var ink: ShaderMaterial
var copies: Array[BackBufferCopy] = []
var mapped := Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
var frame_only := false
var start_time := -1.
var form := -1

func _init() -> void:
  hide()

# Most copies are in piles or previews. They never need screen reads.
func _build() -> void:
  set_notify_transform(true)
  ink = ShaderMaterial.new()
  ink.shader = CRUSH
  ink.set_shader_parameter("frame_only", frame_only)
  for band: Rect2 in BANDS:
    var copy := BackBufferCopy.new()
    copy.copy_mode = BackBufferCopy.COPY_MODE_RECT
    copies.append(copy)
    add_child(copy)
    var patch := Polygon2D.new()
    patch.polygon = PackedVector2Array([band.position, Vector2(band.end.x,band.position.y),
      band.end, Vector2(band.position.x,band.end.y)])
    patch.material = ink
    add_child(patch)

func _notification(what: int) -> void:
  if what == NOTIFICATION_TRANSFORM_CHANGED and is_visible_in_tree():
    _map_bands()

func _map_bands() -> void:
  # Godot 4.5.1 Forward+ uses CopyBackBuffer.rect in render-target pixels.
  var pixels := get_viewport().get_final_transform() * get_global_transform_with_canvas()
  if not mapped.is_equal_approx(pixels):
    mapped = pixels
    for i in copies.size():
      copies[i].rect = (pixels * BANDS[i]).grow(2.)

func pose(time: float, beat: float, stage: int, focus: float, enabled: bool) -> void:
  if not enabled or beat <= START or beat >= END or not is_inside_tree():
    if visible:
      hide()
    return
  if not ink:
    _build()
  if form != stage or not is_equal_approx(start_time, time-beat):
    start_time = time-beat
    form = stage
    ink.set_shader_parameter("phase", start_time)
    ink.set_shader_parameter("focus", focus)
    ink.set_shader_parameter("form_index", form)
  ink.set_shader_parameter("strike", beat)
  _map_bands()
  show()
