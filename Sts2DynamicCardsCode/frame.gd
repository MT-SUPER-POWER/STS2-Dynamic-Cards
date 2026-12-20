extends Node2D

const Wither := preload("wither/wither_frame.gd")
const Normality := preload("normality/normality_frame.gd")
const Beckon := preload("beckon/beckon_frame.gd")
const Slimed := preload("slimed/slimed_frame.gd")
const VoidFrame := preload("void/void_frame.gd")

var effect: Node2D
var surface: TextureRect
var read_state: Callable
var clock := 0.0
var age := 10.0
var state := -1
var until_sample := 0.0
var gaze := Vector2.ZERO
var dragging := false
var drag_origin := Transform2D.IDENTITY
var released_from := Vector2.ZERO
var snapped := false

func bind_card(kind: String, portrait: TextureRect, sample: Callable) -> void:
  read_state = sample
  match kind:
    "wither": effect = Wither.new()
    "normality": effect = Normality.new()
    "beckon": effect = Beckon.new()
    "slimed": effect = Slimed.new()
    "void": effect = VoidFrame.new()
  if effect is Beckon or effect is Slimed or effect is VoidFrame:
    # Keep the game's texture, blur material and pooled node untouched.
    surface = TextureRect.new()
    surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    surface.stretch_mode = portrait.stretch_mode
    surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    portrait.add_child(surface)
    surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    effect.bind(surface)
  add_child(effect)

func detach() -> void:
  set_process(false)
  read_state = Callable()
  dragging = false
  hide()
  if is_instance_valid(surface):
    surface.hide()
    surface.queue_free()

func card_drawn() -> void:
  if effect is VoidFrame:
    age = 0.0

func begin_drag() -> void:
  if not effect is Slimed or is_zero_approx(global_transform.determinant()):
    return
  # The holder has already raised the card. Measure only the subsequent
  # movement, in this card's coordinates, regardless of viewport scale.
  drag_origin = global_transform.affine_inverse()
  dragging = true
  snapped = false
  effect.track(Vector2.ZERO, 0.0)

func finish_play(played: bool) -> void:
  if not effect is Slimed or is_queued_for_deletion():
    return
  dragging = false
  age = 0.0
  snapped = played
  # The card can already have been reparented to the queue when Finished
  # fires. Never use that jump as a new drag or move the original card.
  released_from = effect.release_offset(played)

func _update_slime(delta: float) -> void:
  var offset := Vector2.ZERO
  var tilt := 0.0
  if dragging:
    var relative := drag_origin * global_transform
    offset = relative.origin
    tilt = clampf(relative.get_rotation(), -0.1, 0.1)
  else:
    offset = released_from * Slimed.return_factor(age, snapped)
  effect.pose(clock, delta, offset, tilt, age, snapped, true)

func _process(delta: float) -> void:
  if not is_visible_in_tree() or not effect:
    return
  clock += delta
  age += delta
  if effect is Slimed:
    _update_slime(delta)
    return
  if effect is VoidFrame:
    effect.pose(clock, age if age < VoidFrame.DURATION else -1.0, true)
    return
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
