extends "res://previewCode/shared/single_card.gd"

const Regret := preload("res://Sts2DynamicCardsCode/regret/regret_frame.gd")
# Show a draw, a partial release, then the last tug. Zero cues turn end.
const DEMO := [1, 2, 4, 7, 5, 3, 0]
var frame := Regret.new()
var cards := 1
var step := 0
var remaining := 0.0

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
  frame.reset()

func update_card(delta: float) -> String:
  if automatic:
    remaining -= delta
    if remaining <= 0.0:
      step = (step + 1) % DEMO.size()
      if DEMO[step] == 0:
        frame.resolve(cards)
      else:
        cards = DEMO[step]
      remaining = 1.6 if step == 0 or DEMO[step] >= 4 else 1.15
  frame.pose(clock, delta, cards, effects)
  caption.text = ("回合结束" if frame.resolving else "悔恨") + "   ·   手牌 %d 张" % cards
  return "← →  减 / 加手牌     左键  抽牌     右键  出牌     回车  结束回合"

func _input(event: InputEvent) -> void:
  var change := step_input(event, KEY_RIGHT, KEY_LEFT)
  if change:
    automatic = false
    if frame.resolving:
      frame.reset()
    cards = clampi(cards + change, 1, 10)
  elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
    automatic = false
    frame.resolve(cards)
