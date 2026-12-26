extends "res://previewCode/shared/single_card.gd"

const DemoFrame := preload("res://previewCode/toxic/demo_frame.gd")
const PLAY_DISTANCE := 104.0
const MAX_LIFT := 138.0
const SLOP := 10.0
const TAP_TIME := 0.34
const LEAVE := 0.48
const DEAL := 0.68
const RETRY := 0.94
const MINT := Color("c8ffbb")
const GOLD := Color("ffdf94")

enum Mode { READY, PRESSED, DRAG, RETURN, BOIL, PLAY }
var frame := DemoFrame.new()
var mode := Mode.READY
var age := 0.0
var origin := Vector2.ZERO
var offset := Vector2.ZERO
var next_auto := Mode.BOIL
var feedback: Label
var controls: Label
var guide := Node2D.new()

func _ready() -> void:
  if not mount_game():
    frame.free()
    guide.free()
    return
  build_backdrop(Color("378456"))
  show_card("toxic", frame)
  frame.bind(card.get_node("%Portrait"))
  feedback = make_label(33, MINT)
  controls = make_label(27, Color("fff6da"))
  controls.text = "点牌或按 →  回合结束　　　　上拖松手或按 ←  主动打出"
  hint.add_theme_font_size_override("font_size", 23)
  hint.add_theme_color_override("font_color", Color("b3cec0"))
  controls.visible = hint.visible
  feedback.visible = hint.visible
  add_child(guide)
  guide.draw.connect(_draw_guide)
  get_window().focus_exited.connect(cancel_drag)
  get_window().mouse_exited.connect(cancel_drag)
  reset_demo()

func reset_demo() -> void:
  automatic = false
  effects = true
  clock = 0.0
  frame.flow_clock = 0.0
  next_auto = Mode.BOIL
  _enter(Mode.READY)
  _present(0.0)

func _enter(next: Mode) -> void:
  mode = next
  age = 0.0
  if mode in [Mode.READY, Mode.BOIL, Mode.PRESSED]:
    offset = Vector2.ZERO

func _process(delta: float) -> void:
  clock += delta
  age += delta
  match mode:
    Mode.READY:
      if automatic and age >= 1.45:
        _enter(next_auto)
        next_auto = Mode.PLAY if mode == Mode.BOIL else Mode.BOIL
    Mode.PRESSED:
      if age > TAP_TIME:
        _enter(Mode.DRAG)
    Mode.BOIL:
      if age >= DemoFrame.DURATION:
        _enter(Mode.READY)
    Mode.PLAY:
      if age >= RETRY:
        _enter(Mode.READY)
    Mode.RETURN:
      if age >= 0.18:
        _enter(Mode.READY)
  _present(delta)

func _present(delta: float) -> void:
  var home := size * 0.5 - Vector2(0, 32)
  var lift := 0.0
  var scale_factor := 1.54
  var travel := offset
  var play_age := -1.0
  var status := "手牌中"
  var color := MINT
  card.modulate = Color.WHITE
  card.visible = not (mode == Mode.PLAY and age >= LEAVE and age < DEAL)
  match mode:
    Mode.DRAG:
      lift = clampf(-offset.y / PLAY_DISTANCE, 0.0, 1.0)
      if lift >= 1.0:
        status = "松手打出  ·  下拉可撤回"
        color = GOLD
      else:
        status = "继续上拖  ·  松手撤回"
    Mode.RETURN:
      travel *= pow(1.0 - age / 0.18, 3.0)
      status = "已撤回"
    Mode.BOIL:
      lift = (1.0 - pow(1.0 - minf(age / 0.25, 1.0), 3.0)) * (1.0 - smoothstep(0.45, DemoFrame.DURATION, age))
      travel.y -= 50.0 * lift
      scale_factor += 0.27 * lift
      status = "回合结束  ·  受到 5 点伤害"
      color = GOLD
    Mode.PLAY:
      lift = 1.0 - smoothstep(LEAVE, DEAL, age)
      color = GOLD
      status = "主动打出  ·  消耗 1 点能量" if age < DemoFrame.CLEAR_TIME else "毒素已消耗"
      if age < DEAL:
        play_age = age
        # A keyboard play starts on the table. A drag starts exactly at release.
        var depart := smoothstep(DemoFrame.CLEAR_TIME, LEAVE, age)
        travel.y -= (28.0 + 28.0 * depart) * smoothstep(0.0, 0.26, age)
        travel.y = maxf(travel.y, -MAX_LIFT)
        scale_factor *= 1.0 - 0.24 * depart
        card.modulate = Color.WHITE.lerp(Color(0.14, 0.25, 0.21, 0.0), depart)
      else:
        var deal := smoothstep(DEAL, RETRY, age)
        travel = Vector2(0, 38.0 * (1.0 - deal))
        scale_factor *= 0.90 + 0.10 * deal
        card.modulate.a = deal
  card.position = home + travel
  card.scale = Vector2.ONE * scale_factor
  frame.present(clock, delta, age if mode == Mode.BOIL else DemoFrame.DURATION, play_age, effects)
  atmosphere.set_shader_parameter("phase", clock)
  atmosphere.set_shader_parameter("lift", lift)
  guide.visible = hint.visible and mode == Mode.DRAG
  if guide.visible:
    guide.position = home + Vector2(travel.x + 305.0, 0)
    guide.queue_redraw()
  if not hint.visible:
    return
  feedback.position = size * 0.5 + Vector2(-500, 318)
  feedback.text = status
  if feedback.get_theme_color("font_color") != color:
    feedback.add_theme_color_override("font_color", color)
  controls.position = size * 0.5 + Vector2(-500, 385)
  hint.position = size * 0.5 + Vector2(-900, 447)
  hint.text = "空格  %s　　 V  %s　　 R  重置" % [
    "切换手动" if automatic else "自动演示", "原版对照" if effects else "恢复动效"]

func _draw_guide() -> void:
  var stop := Vector2.UP * PLAY_DISTANCE
  var here := Vector2(0, minf(0.0, offset.y))
  var ink := GOLD if -offset.y >= PLAY_DISTANCE else MINT
  guide.draw_line(Vector2.ZERO, stop, Color("527366"), 5.0, true)
  guide.draw_line(Vector2.ZERO, here, ink, 5.0, true)
  guide.draw_line(stop - Vector2(19, 0), stop + Vector2(19, 0), ink, 4.0, true)
  guide.draw_circle(here, 9.0, ink, true, -1, true)

func cancel_drag() -> void:
  if mode in [Mode.PRESSED, Mode.DRAG]:
    _enter(Mode.RETURN)

func _track(point: Vector2) -> void:
  var movement := point - origin
  # Once a drag starts it cannot turn back into a tap, even at the origin.
  if mode == Mode.PRESSED and movement.length() > SLOP:
    _enter(Mode.DRAG)
  if mode == Mode.DRAG:
    offset = movement.clamp(Vector2(-225, -MAX_LIFT), Vector2(225, 20))

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion and mode in [Mode.PRESSED, Mode.DRAG]:
    if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
      _track(make_canvas_position_local(event.position))
    else:
      cancel_drag()
  if not event is InputEventMouseButton:
    return
  if event.button_index == MOUSE_BUTTON_RIGHT or event.canceled:
    cancel_drag()
    return
  if event.button_index != MOUSE_BUTTON_LEFT:
    return
  var point := make_canvas_position_local(event.position)
  if event.pressed:
    if mode == Mode.READY and over_card(point):
      automatic = false
      origin = point
      _enter(Mode.PRESSED)
  elif mode in [Mode.PRESSED, Mode.DRAG]:
    _track(point)
    if not Rect2(Vector2.ZERO, size).has_point(point):
      cancel_drag()
    elif mode == Mode.PRESSED and age <= TAP_TIME and over_card(point):
      _enter(Mode.BOIL)
    elif mode == Mode.DRAG and -offset.y >= PLAY_DISTANCE:
      _enter(Mode.PLAY)
    else:
      cancel_drag()

func _unhandled_key_input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo():
    return
  match event.keycode:
    KEY_LEFT, KEY_RIGHT:
      automatic = false
      if mode in [Mode.READY, Mode.RETURN, Mode.BOIL]:
        offset = Vector2.ZERO
        _enter(Mode.BOIL if event.keycode == KEY_RIGHT else Mode.PLAY)
    KEY_SPACE:
      cancel_drag()
      automatic = not automatic
      if mode == Mode.READY:
        age = 0.0
    KEY_ESCAPE when mode in [Mode.PRESSED, Mode.DRAG]:
      cancel_drag()
    _:
      super._unhandled_key_input(event)
