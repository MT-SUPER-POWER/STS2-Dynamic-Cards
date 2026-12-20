extends "res://previewCode/shared/single_card.gd"

const BeckonFrame := preload("res://Sts2DynamicCardsCode/beckon/beckon_frame.gd")
const LOSS := 6
const REPLAY_AFTER := 2.4
const IDLE_DURATION := 4.2
enum Action {HOLD, PLAY, END_TURN}

var frame := BeckonFrame.new()
var since_action := 0.0
var action := Action.HOLD
var next := Action.END_TURN
var focus := Vector2.ZERO
var pointer := Vector2.ZERO
var pointer_age := 10.0

func _ready() -> void:
  if not mount_game():
    return
  build_room("soul_fysh_boss", ["00_a", "01_b", "02_a", "03_a", "04_b"], Color("03101d91"))
  show_card("beckon", frame)
  set_text(card, strings["BECKON.description"].replace("{HpLoss}", str(LOSS)))
  frame.bind(card.get_node("%Portrait"))
  reset_demo()

func reset_demo() -> void:
  next = Action.END_TURN
  start(Action.HOLD)

func start(event: Action) -> void:
  action = event
  since_action = 0
  match action:
    Action.HOLD:
      caption.text = "呼唤   ·   手牌中"
      caption.add_theme_color_override("font_color", LABEL)
    Action.PLAY:
      caption.text = "打出呼唤   ·   花费 1 点能量"
      caption.add_theme_color_override("font_color", Color("8dffde"))
    Action.END_TURN:
      caption.text = "回合结束   ·   失去 %d 点生命" % LOSS
      caption.add_theme_color_override("font_color", Color("ffad86"))

func update_card(delta: float) -> String:
  since_action += delta
  pointer_age += delta
  if action != Action.HOLD and since_action >= REPLAY_AFTER:
    start(Action.HOLD)
  elif action == Action.HOLD and automatic and since_action >= IDLE_DURATION:
    start(next)
    next = Action.PLAY if next == Action.END_TURN else Action.END_TURN
  var aim := (pointer - card.position - BeckonFrame.EYE * card.scale) / (123.0 * card.scale.x)
  var idle := Vector2(sin(1.57 * clock) * 0.53 + 0.15 * sin(3.17 * clock), cos(1.12 * clock) * 0.44)
  aim = aim.limit_length().lerp(idle, smoothstep(1.8, 3.0, pointer_age))
  focus = focus.lerp(aim, 1.0 - exp(-delta * 10.5))
  frame.pose(clock, focus, action == Action.PLAY, action == Action.END_TURN, since_action, effects)
  return "左键  打出     右键  结束回合"

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = make_canvas_position_local(event.position)
    pointer_age = 0.0
  if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
    automatic = false
    start(Action.PLAY if event.button_index == MOUSE_BUTTON_LEFT else Action.END_TURN)
