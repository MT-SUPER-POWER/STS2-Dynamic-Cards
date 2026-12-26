extends ColorRect

const Shroud := preload("res://Sts2DynamicCards/ascenders_bane/shroud.gdshader")
const BOUNDS := Rect2(-176, -244, 352, 488)
const DURATION := 0.52

var released := false
var _wrap_time := 0.2
var _elapsed := 0.0
var _holder_id := 0
var _phase := 0.0

func _init(rim: ShaderMaterial, anticipation: Variant) -> void:
  position = BOUNDS.position
  size = BOUNDS.size
  pivot_offset = -position
  mouse_filter = Control.MOUSE_FILTER_IGNORE
  show_behind_parent = true
  if anticipation is float and anticipation > 0.0:
    _wrap_time = anticipation
  _phase = rim.get_shader_parameter("phase")
  material = ShaderMaterial.new()
  material.shader = Shroud
  material.set_shader_parameter("smoke", rim.get_shader_parameter("smoke"))
  material.set_shader_parameter("bounds", size)
  var gaze: Vector2 = rim.get_shader_parameter("gaze")
  var settling: float = rim.get_shader_parameter("settling")
  material.set_shader_parameter("start_pose", Vector3(gaze.x, gaze.y, settling))
  material.set_shader_parameter("phase", _phase)
  material.set_shader_parameter("cover", 0.0)
  material.set_shader_parameter("dissolve", 0.0)

# v0.115.0 moves QuickVfx from CardVfxContainer to combat UI just before
# emitting its puff. Follow that event even when the game skips the wait.
func _enter_tree() -> void:
  var holder := get_parent().get_parent()
  if _holder_id == 0:
    _holder_id = holder.get_instance_id()
  elif holder.get_instance_id() != _holder_id and not released:
    released = true
    _elapsed = 0.0
    material.set_shader_parameter("released", true)

func _process(delta: float) -> void:
  _elapsed += delta
  _phase += delta
  material.set_shader_parameter("phase", _phase)
  if not released:
    material.set_shader_parameter("cover", minf(_elapsed / _wrap_time, 1.0))
  elif _elapsed >= DURATION:
    hide()
    queue_free()
  else:
    material.set_shader_parameter("dissolve", _elapsed / DURATION)
