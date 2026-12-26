extends "res://previewCode/shared/single_card.gd"

const Regret := preload("res://Sts2DynamicCardsCode/regret/regret_frame.gd")
# Show a draw, a partial release, then the last tug. Zero cues turn end.
const DEMO := [1, 2, 4, 7, 5, 3, 0]
const TO_CENTER := 0.25
const DISCARD := 0.20
const EXIT := 0.54
const RISE := 16.0
var frame := Regret.new()
var cards := 1
var step := 0
var remaining := 0.0
var slow := false
var phase := 0.0
var pointer := Vector2.ZERO
var refill := 1.0

func _ready() -> void:
  if not mount_game():
    return
  build_room()
  show_card("regret", frame)
  frame.bind(card.get_node("%Portrait"))
  reset_demo()

func reset_demo() -> void:
  step = 0
  cards = 1
  remaining = 1.6
  slow = false
  phase = 0.0
  refill = 1.0
  frame.reset()

func update_card(delta: float) -> String:
  var home := card.position
  var dt := delta * .3 if slow and frame.resolving else delta
  phase += dt
  if automatic:
    remaining -= dt
    if remaining <= 0.0:
      step = (step + 1) % DEMO.size()
      if DEMO[step] == 0:
        slow = false
        frame.lift(cards)
      else:
        cards = DEMO[step]
      remaining = 1.6 if step == 0 or DEMO[step] >= 4 else 1.15
  if frame.lifting and frame.elapsed + dt >= TO_CENTER:
    dt = frame.elapsed + dt - TO_CENTER
    # The burst records the raised card's transform before it leaves.
    card.position.y -= RISE
    frame.strike(cards)
  if frame.struck and frame.elapsed + dt >= EXIT:
    dt = frame.elapsed + dt - EXIT
    refill = 0.0
    frame.reset()
  refill = minf(1.0, refill + dt * 6.0)
  var aim := Regret.aim_at((pointer - home) / card.scale)
  frame.pose(phase, dt, cards, aim, effects)
  _preview_motion(home)
  var title := "悔恨"
  if frame.resolving:
    title = "回合结束" if frame.lifting else "失去 %d 点生命" % cards
    if slow:
      title = "慢放   ·   " + title
  caption.text = title + "   ·   手牌 %d 张" % cards
  return "← → 或滚轮  调整手牌     回车  结束回合     Shift + 回车  慢放"

# Only the standalone preview simulates travel. In combat the game moves
# the real card into Play and then sends it to the discard pile.
func _preview_motion(home: Vector2) -> void:
  card.position = home
  card.modulate.a = 1.0
  card.rotation = 0.0
  if not frame.resolving:
    card.modulate.a = smoothstep(0.0, 1.0, refill)
    return
  if frame.lifting:
    card.position.y -= RISE * smoothstep(0.0, TO_CENTER, frame.elapsed)
    return
  var fly := smoothstep(DISCARD, EXIT, frame.elapsed)
  card.modulate.a = 1.0 - smoothstep(.22, .92, fly)
  card.position += Vector2(465.0 * fly, -RISE + 380.0 * fly * fly - 146.0 * fly)
  card.scale *= 1.0 - .65 * fly
  card.rotation = .5 * fly

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = make_canvas_position_local(event.position)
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
    cards = clampi(cards + change, 1, 10)
  elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
    automatic = false
    slow = event.shift_pressed
    frame.lift(cards)
