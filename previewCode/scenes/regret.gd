extends "res://previewCode/shared/single_card.gd"

const Regret := preload("res://Sts2DynamicCardsCode/regret/regret_frame.gd")
# Zero cues turn end, using the last displayed hand.
const DEMO := [1, 2, 4, 7, 5, 3, 1, 0, 3, 0, 4, 0]
const COUNTS := [1, 3, 4]
const TITLES := ["1 张   ·   单边拖拽", "2～3 张   ·   双边拉扯", "4 张及以上   ·   完全撕裂"]
const TO_CENTER := 0.25
const RISE := 16.0
const REFILL_SPEED := 3.0
@export var compare := false

class Sample:
  var card: Control
  var fx: Regret
  var label: Label
  var count: int
  var refill := 1.0

  func _init(view: Control, effect: Regret, caption: Label, hand: int) -> void:
    card = view
    fx = effect
    label = caption
    count = hand
    fx.bind(card.get_node("%Portrait"))

var samples: Array[Sample] = []
var frame := Regret.new()
var cards := 1
var step := 0
var remaining := 0.0
var slow := false
var phase := 0.0
var pointer := Vector2.ZERO

func _ready() -> void:
  if not mount_game():
    return
  build_room()
  show_card("regret", frame)
  samples.append(Sample.new(card, frame, caption, 1))
  compare = compare or OS.get_cmdline_user_args().has("--compare")
  if compare:
    for i in range(1, COUNTS.size()):
      var view := make_card(self, "regret")
      var fx := Regret.new()
      view.get_node("%OverlayContainer").add_child(fx)
      samples.append(Sample.new(view, fx, make_label(29, LABEL), COUNTS[i]))
  reset_demo()

func reset_demo() -> void:
  step = 0
  cards = 1
  remaining = 1.1 if compare else 1.6
  slow = false
  phase = 0.0
  for sample in samples:
    sample.refill = 1.0
    sample.fx.reset()

func _lift(slow_motion: bool) -> void:
  slow = slow_motion
  for sample in samples:
    sample.refill = 1.0
    sample.fx.lift(sample.count if compare else cards)

func update_card(delta: float) -> String:
  var dt := delta * .3 if slow and frame.resolving else delta
  phase += dt
  if automatic:
    remaining -= dt
    if remaining <= 0.0 and compare:
      _lift(true)
      remaining = 2.55
    elif remaining <= 0.0:
      step = (step + 1) % DEMO.size()
      if DEMO[step] == 0:
        _lift(false)
      else:
        cards = DEMO[step]
      remaining = 1.6 if step == 0 or DEMO[step] == 0 or DEMO[step] >= 4 else 1.15
  if compare:
    for i in samples.size():
      var sample := samples[i]
      var center := Vector2(size.x * (i + .5) / 3.0, size.y * .5 - 52)
      var zoom := .8 if hand_size else 1.60
      sample.card.position = center
      sample.card.scale = Vector2.ONE * zoom
      sample.label.position = center + Vector2(-500, 251 * zoom)
      sample.label.text = TITLES[i]
      _animate(sample, dt)
    return "点击卡牌或 Shift + 回车  同步慢放     回车  同步结算"
  samples[0].count = cards
  _animate(samples[0], dt)
  var title := "悔恨"
  if frame.resolving:
    title = "回合结束" if frame.lifting else "失去 %d 点生命" % cards
    if slow:
      title = "慢放   ·   " + title
  caption.text = title + "   ·   手牌 %d 张" % cards
  return "← → 或滚轮  调整手牌     回车  结束回合     Shift + 回车  慢放"

func _animate(sample: Sample, dt: float) -> void:
  var view := sample.card
  var fx := sample.fx
  var home := view.position
  if fx.lifting and fx.elapsed + dt >= TO_CENTER:
    dt = fx.elapsed + dt - TO_CENTER
    # The burst records the raised card's transform before it leaves.
    view.position.y -= RISE
    fx.strike(sample.count)
  if fx.struck and fx.elapsed + dt >= Regret.DURATION:
    dt = fx.elapsed + dt - Regret.DURATION
    var flow := fx.current
    sample.refill = 0.0
    fx.reset()
    fx.current = flow
  sample.refill = minf(1.0, sample.refill + dt * REFILL_SPEED)
  var aim := Regret.aim_at((pointer - home) / view.scale)
  fx.pose(phase, dt, sample.count, aim, effects)
  _preview_motion(sample, home)

# Only the standalone preview simulates raising the card. It stays in place
# through the tear and shadow retraction instead of flying to Discard.
func _preview_motion(sample: Sample, home: Vector2) -> void:
  var view := sample.card
  var fx := sample.fx
  view.position = home
  view.modulate.a = 1.0
  view.rotation = 0.0
  if not fx.resolving:
    if sample.refill < 1.0:
      fx.shadows.ink.set_shader_parameter("withdraw", 1.0 - smoothstep(0.0, 1.0, sample.refill))
    return
  if fx.lifting:
    view.position.y -= RISE * smoothstep(0.0, TO_CENTER, fx.elapsed)
    return
  view.position.y -= RISE * (1.0 - smoothstep(0.31, Regret.DURATION, fx.elapsed))

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = make_canvas_position_local(event.position)
    return
  if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
    automatic = false
    _lift(event.shift_pressed)
    return
  if compare:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
      for sample in samples:
        var local := sample.card.get_transform().affine_inverse() * make_canvas_position_local(event.position)
        if Rect2(-150,-211,300,422).has_point(local):
          automatic = false
          _lift(true)
          break
    return
  var change := step_input(event, KEY_RIGHT, KEY_LEFT)
  if event is InputEventMouseButton and event.pressed and over_card(make_canvas_position_local(event.position)):
    if event.button_index == MOUSE_BUTTON_WHEEL_UP:
      change = 1
    elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
      change = -1
  if change:
    automatic = false
    if frame.resolving:
      frame.reset()
      samples[0].refill = 1.0
    cards = clampi(cards + change, 1, 10)
