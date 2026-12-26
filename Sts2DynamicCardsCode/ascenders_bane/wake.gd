extends ColorRect

const Shroud := preload("res://Sts2DynamicCards/ascenders_bane/shroud.gdshader")
const BOUNDS := Rect2(-176, -244, 352, 488)
# Match the buildup in v0.115.0 vfx_card_exhaust_quick.tscn.
# The move to combat UI starts the release, even in fast mode.
const ANTICIPATION := 0.2
const DURATION := 1.14

var released := false
var age := 0.0
var _holder_id := 0
var _start := 0.0

func _init(rim: ShaderMaterial) -> void:
  position = BOUNDS.position
  size = BOUNDS.size
  mouse_filter = Control.MOUSE_FILTER_IGNORE
  _start = rim.get_shader_parameter("phase")
  material = ShaderMaterial.new()
  material.shader = Shroud
  material.set_shader_parameter("smoke", rim.get_shader_parameter("smoke"))
  material.set_shader_parameter("bounds", size)
  material.set_shader_parameter("phase", _start)
  material.set_shader_parameter("cover", 0.0)
  material.set_shader_parameter("dissolve", 0.0)

# Quick exhaust first lives on the card, then the game reparents the VFX
# and frees the card. Only keep the VFX parent's ID and our own material.
func _enter_tree() -> void:
  var holder := get_parent().get_parent()
  if _holder_id == 0:
    _holder_id = holder.get_instance_id()
  elif holder.get_instance_id() != _holder_id and not released:
    released = true
    _start += age
    age = 0.0
    material.set_shader_parameter("cover", 1.0)
    _process(0.0)

func _process(delta: float) -> void:
  age += delta
  material.set_shader_parameter("phase", _start + age)
  if not released:
    # Close a frame early so the original card can leave under solid cloud.
    material.set_shader_parameter("cover", minf(1.0, age / (ANTICIPATION * 0.86)))
    return
  if age >= DURATION:
    hide()
    queue_free()
    return
  material.set_shader_parameter("dissolve", age / DURATION)
