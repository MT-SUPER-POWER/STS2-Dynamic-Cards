extends ColorRect

const Shroud := preload("res://Sts2DynamicCards/ascenders_bane/shroud.gdshader")
const CardEcho := preload("card_echo.gd")
const BOUNDS := Rect2(-176, -244, 352, 488)
# v0.115.0's quick VFX emits its final cloud and embers when it leaves
# CardVfxContainer. Only this VFX instance waits for the smoke to close.
const WRAP_TIME := 0.44
const SEALED_TIME := 0.06
const PUFF_TIME := WRAP_TIME + SEALED_TIME
const DURATION := 0.64

var released := false
var age := 0.0
var echo: CardEcho
var _open_at := PUFF_TIME
var _holder_id := 0
var _start := 0.0
var _hand_angle := 0.0

func _init(rim: ShaderMaterial, surface: TextureRect, sky_speed: float) -> void:
  position = BOUNDS.position
  size = BOUNDS.size
  pivot_offset = -position
  mouse_filter = Control.MOUSE_FILTER_IGNORE
  _start = rim.get_shader_parameter("phase")
  material = ShaderMaterial.new()
  material.shader = Shroud
  material.set_shader_parameter("smoke", rim.get_shader_parameter("smoke"))
  material.set_shader_parameter("bounds", size)
  material.set_shader_parameter("phase", _start)
  material.set_shader_parameter("cover", 0.0)
  material.set_shader_parameter("dissolve", 0.0)
  # The source references are needed only while entering CardVfxContainer.
  tree_entered.connect(_prepare_echo.bind(rim, surface, sky_speed), CONNECT_ONE_SHOT)

func _prepare_echo(rim: ShaderMaterial, surface: TextureRect, sky_speed: float) -> void:
  var parts := get_node_or_null("../../..")
  if not parts or not parts.has_node("PortraitCanvasGroup/Portrait"):
    return
  # Draw the same face above the stock 0.2s erosion from the start.
  # Waiting until reparenting would briefly burn the face, then restore it.
  echo = CardEcho.new(parts, surface, rim, sky_speed)
  echo.position = -position
  add_child(echo)

func sync_puff(vfx: Node) -> void:
  # CardPileCmd starts PlayAnimation without awaiting its visual timer.
  # Leave other exhaust types and any longer delays from other mods alone.
  var delay = vfx.get("_anticipationDuration")
  if delay is float and delay > 0.0 and delay < PUFF_TIME:
    vfx.set("_anticipationDuration", PUFF_TIME)

# Quick exhaust first lives on the card, then the game reparents the VFX
# and frees the card. No reference to the pooled view survives the move.
func _enter_tree() -> void:
  var holder := get_parent().get_parent()
  if _holder_id == 0:
    _holder_id = holder.get_instance_id()
  elif holder.get_instance_id() != _holder_id and not released:
    released = true
    _open_at = maxf(age, PUFF_TIME)
    if echo:
      echo.leave_hand()
    _preserve_angle.call_deferred()

func _exit_tree() -> void:
  if not released:
    _hand_angle = get_global_transform().get_rotation()

func _preserve_angle() -> void:
  # QuickVfx restores the card scale but uses its own local rotation.
  if is_inside_tree():
    rotation += _hand_angle - get_global_transform().get_rotation()

func _process(delta: float) -> void:
  age += delta
  material.set_shader_parameter("phase", _start + age)
  material.set_shader_parameter("cover", minf(age / WRAP_TIME, 1.0))
  if echo:
    echo.advance(_start + age)
  if not released or age < _open_at:
    return
  # Leave the face covered until the stock puff has started.
  if echo:
    echo.hide()
    echo.queue_free()
    echo = null
  if age >= _open_at + DURATION:
    hide()
    queue_free()
    return
  material.set_shader_parameter("dissolve", (age - _open_at) / DURATION)
