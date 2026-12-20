extends Node2D

const Wither := preload("wither/wither_frame.gd")
const Normality := preload("normality/normality_frame.gd")
const Beckon := preload("beckon/beckon_frame.gd")

var effect: Node2D
var eye: TextureRect
var read_state: Callable
var clock := 0.0
var age := 10.0
var state := -1
var until_sample := 0.0
var gaze := Vector2.ZERO

func bind_card(kind: String, portrait: TextureRect, sample: Callable) -> void:
  read_state = sample
  match kind:
    "wither": effect = Wither.new()
    "normality": effect = Normality.new()
    "beckon":
      effect = Beckon.new()
      # Keep the game's texture, blur material and pooled node untouched.
      eye = TextureRect.new()
      eye.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
      eye.stretch_mode = portrait.stretch_mode
      eye.mouse_filter = Control.MOUSE_FILTER_IGNORE
      portrait.add_child(eye)
      eye.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
      effect.bind(eye)
  add_child(effect)

func detach() -> void:
  set_process(false)
  hide()
  if is_instance_valid(eye):
    eye.hide()
    eye.queue_free()

func _process(delta: float) -> void:
  if not is_visible_in_tree() or not effect:
    return
  clock += delta
  age += delta
  until_sample -= delta
  if until_sample <= 0.0:
    var value: int = read_state.call()
    if value != state:
      if state >= 0 or effect is Beckon:
        age = 0.0
      state = value
    until_sample = 0.05
  if effect is Beckon:
    var aim := ((get_local_mouse_position() - Beckon.EYE) / 123.0).limit_length()
    gaze = gaze.lerp(aim, 1.0 - exp(-delta * 10.5))
    effect.pose(clock, gaze, state == 1, state == 2, age, true)
  else:
    effect.pose(clock, state, age)
