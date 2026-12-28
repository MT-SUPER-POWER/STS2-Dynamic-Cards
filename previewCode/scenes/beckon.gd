extends "res://previewCode/shared/single_card.gd"

const BeckonFrame := preload("res://Sts2DynamicCardsCode/beckon/beckon_frame.gd")
const WispPreview := preload("res://previewCode/beckon/wisps.gd")
const LOSS := 6
const Action := BeckonFrame.Action
const SPEEDS := ["普通", "快速", "瞬间"]
const TRAVEL := [0.25, 0.10, 0.01]

var frame: BeckonFrame
var style := ""
var comparison_start := 0.0
var action := Action.WATCH
var next := Action.LIFT
var slow := false
var pointer := Vector2.ZERO
var speed := 1
var holding := false
var pickup_y := 0.0

func _ready() -> void:
  if not mount_game():
    return
  for arg in OS.get_cmdline_user_args():
    if arg in ["--soul=a2", "--soul=b4"]:
      style = arg.get_slice("=", 1)
  frame = WispPreview.new() if style == "a2" else BeckonFrame.new()
  build_room("soul_fysh_boss", ["00_a", "01_b", "02_a", "03_a", "04_b"], Color("03101d91"))
  show_card("beckon", frame)
  if not style.is_empty():
    var label := "A2  四帧游魂" if style == "a2" else "B4  柔边火苗"
    get_window().title += "  /  " + label
    var badge := make_label(36, Color("93f7df"))
    badge.text = label
    badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    badge.position = Vector2(54, 38)
    comparison_start = OS.get_environment("STS2_BECKON_START_MS").to_float() / 1000.0
  set_text(card, strings["BECKON.description"].replace("{HpLoss}", str(LOSS)))
  frame.bind(card.get_node("%Portrait"))
  pointer = get_viewport().get_mouse_position()
  get_window().focus_exited.connect(cancel_pull)
  reset_demo()

func reset_demo() -> void:
  slow = false
  holding = false
  speed = 1
  next = Action.LIFT
  start(Action.REVEAL)

func start(event: BeckonFrame.Action) -> void:
  holding = false
  action = event
  frame.start(event, TRAVEL[speed])
  caption.add_theme_color_override("font_color", LABEL)
  match event:
    Action.REVEAL:
      caption.text = "异鱼   ·   呼唤"
    Action.DRAW:
      caption.text = "进入手牌   ·   吸入魂火"
      caption.add_theme_color_override("font_color", Color("8dffde"))
    Action.WATCH:
      caption.text = "呼唤   ·   手牌中"
    Action.PLAY:
      caption.text = "打出呼唤   ·   花费 1 点能量"
      caption.add_theme_color_override("font_color", Color("8dffde"))
    Action.LIFT:
      caption.text = "回合结束   ·   留在手中"
    Action.STRIKE:
      caption.text = "回合结束   ·   失去 %d 点生命" % LOSS
      caption.add_theme_color_override("font_color", Color("ffad86"))

func _process(delta: float) -> void:
  super(delta * 0.25 if slow else delta)

# A shared start time keeps the two processes aligned even if one took
# longer to load. Manual controls remain local to the active window.
func sync_demo(elapsed: float, delta: float) -> void:
  clock = elapsed
  var t := fposmod(elapsed, 12.0)
  var step := Action.WATCH
  var since := t
  if t >= 10.0 + TRAVEL[speed]:
    step = Action.STRIKE
    since = t - 10.0 - TRAVEL[speed]
  elif t >= 10.0:
    step = Action.LIFT
    since = t - 10.0
  elif t >= 6.0 + BeckonFrame.DRAW_TIME:
    since = t - 6.0 - BeckonFrame.DRAW_TIME
  elif t >= 6.0:
    step = Action.DRAW
    since = t - 6.0
  elif t >= 4.8:
    step = Action.PLAY
    since = t - 4.8
  elif t < BeckonFrame.DRAW_TIME:
    step = Action.DRAW
  if action != step:
    start(step)
  frame.age = since - delta

func update_card(delta: float) -> String:
  var local := make_canvas_position_local(pointer)
  var paired := comparison_start > 0 and automatic and not slow
  if paired:
    sync_demo(Time.get_unix_time_from_system() - comparison_start, delta)
  if holding:
    frame.pull(clampf((pickup_y - local.y) / (size.y * 0.16), 0.0, 1.0))
  frame.present(clock, delta, pointer, over_card(local), effects)
  # Let the preview linger briefly between simulated pile changes. In a
  # run only the game's hand, play and damage callbacks advance the story.
  match action if not paired else -1:
    Action.REVEAL:
      if frame.age >= 1.15:
        start(Action.DRAW)
    Action.DRAW:
      if frame.age >= BeckonFrame.DRAW_TIME:
        start(Action.WATCH)
    Action.WATCH:
      if automatic and frame.age >= 3.6:
        start(next)
        next = Action.PLAY if next == Action.LIFT else Action.LIFT
    Action.LIFT:
      if frame.age >= frame.play_travel:
        start(Action.STRIKE)
    Action.STRIKE, Action.PLAY:
      if frame.age >= 0.95:
        start(Action.DRAW)
  var controls := "上拖眯眼   松开打出   右键撤回" if holding else "D  入手   左键打出   右键回合末"
  return "%s   F  %s   S  %s" % [controls, SPEEDS[speed], "原速" if slow else "慢放"]

func cancel_pull() -> void:
  if holding:
    start(Action.WATCH)

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = event.position
  if event is InputEventKey and event.pressed and not event.echo:
    if event.keycode == KEY_D:
      automatic = false
      start(Action.DRAW)
    elif event.keycode == KEY_S:
      slow = not slow
    elif event.keycode == KEY_F:
      speed = (speed + 1) % SPEEDS.size()
  if event is InputEventMouseButton:
    pointer = event.position
    if event.canceled or (event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and holding):
      cancel_pull()
    elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
      automatic = false
      start(Action.LIFT)
    elif event.button_index == MOUSE_BUTTON_LEFT:
      if event.pressed:
        automatic = false
        start(Action.WATCH)
        holding = true
        pickup_y = make_canvas_position_local(pointer).y
        caption.text = "提起呼唤   ·   松开打出"
      elif holding:
        start(Action.PLAY)
