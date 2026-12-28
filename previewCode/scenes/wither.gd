extends "res://previewCode/shared/single_card.gd"

const WitherFrame := preload("res://previewCode/wither/frame.gd")
const Portrait := preload("res://previewCode/wither/portrait.gd")
const INTERVAL := 4.85
const TIME_TO_RESET := 1.65
const RESOLVE := 1.12
@export var compare := false

class Sample:
  var card: Control
  var frame: WitherFrame
  var label: Label
  var surface: TextureRect
  var art := Portrait.new()
  var focus := 0.0
  var level := 0
  var area := Rect2()

  func _init(view: Control, fx: WitherFrame, caption: Label) -> void:
    card = view
    frame = fx
    label = caption
    surface = card.get_node("%Portrait")
    surface.add_child(art)

var frame := WitherFrame.new()
var samples: Array[Sample] = []
var portraits: Array[Texture2D]
var level := 0
var age := 10.0
var remaining := INTERVAL
var phase := 0.0
var strike := RESOLVE
var slow := false
var close_up := false
var refined := true
var draw_age := 0.0
var pointer := Vector2.ZERO

func _ready() -> void:
  if not mount_game():
    return
  build_room()
  show_card("wither", frame)
  samples.append(Sample.new(card, frame, caption))
  compare = compare or OS.get_cmdline_user_args().has("--compare")
  if compare:
    for i in range(1, 3):
      var view := make_card(self, "wither")
      var fx := WitherFrame.new()
      view.get_node("%OverlayContainer").add_child(fx)
      samples.append(Sample.new(view, fx, make_label(29, LABEL)))
  for index in 3:
    portraits.append(load("res://images/atlases/card_atlas.sprites/status/wither%d.tres" % (index + 1)))
  for arg in OS.get_cmdline_user_args():
    if not compare and arg.begins_with("--wither=") and arg.get_slice("=", 1).is_valid_int():
      level = maxi(0, arg.get_slice("=", 1).to_int())
      automatic = false
  upgrade(0)

func reset_demo() -> void:
  level = 0
  phase = 0.0
  draw_age = 0.0
  refined = true
  pointer = Vector2.ZERO
  for sample in samples:
    sample.focus = 0.0
  _zoom(false)
  upgrade(0)

func upgrade(change: int) -> void:
  level = maxi(0, level + change)
  age = 0.0 if change > 0 else 10.0
  remaining = INTERVAL
  strike = RESOLVE
  slow = false
  for i in samples.size():
    var sample := samples[i]
    var n := i if compare else level
    # Track the source even while Tab or V has hidden the frame.
    sample.frame.previous = mini(sample.level if change > 0 else n, 2)
    sample.level = n
    sample.surface.texture = portraits[mini(n, 2)]
    sample.art.set_stage(sample.frame.grip.portraits, n, change > 0)
    sample.card.get_node("%TitleLabel").text = strings["WITHER.title"] + ("+%d" % n if n else "")
    var text: String = strings["WITHER.description"].replace("{Damage:diff()}", str(3 + 3*n))
    set_text(sample.card, "[gold]" + keywords["UNPLAYABLE.title"] + "[/gold]。\n" + text)

func _zoom(enabled: bool) -> void:
  if close_up == enabled:
    return
  close_up = enabled
  for sample in samples:
    sample.art.reparent(self if enabled else sample.surface, false)
    sample.card.visible = not enabled

func _resolve(slow_motion: bool) -> void:
  automatic = false
  slow = slow_motion
  strike = 0.0
  draw_age = WitherFrame.DRAW_TIME
  remaining = INTERVAL

func _present(sample: Sample, index: int, dt: float) -> void:
  var center := Vector2(size.x * (index + .5) / samples.size(), size.y * .5 - 62.)
  var zoom := .8 if hand_size else (1.56 if compare else 1.8)
  sample.card.position = center
  sample.card.scale = Vector2.ONE * zoom
  sample.frame.visible = effects and not close_up
  var half := Vector2(150, 211) * zoom
  if close_up:
    var scale_art := minf((size.x / samples.size() - 40.) / Portrait.ART.x, (size.y - 212.) / Portrait.ART.y)
    half = Portrait.ART * scale_art * .5
    sample.art.scale = Vector2.ONE * scale_art
    sample.art.position = center - half
  else:
    sample.art.position = Vector2.ZERO
    sample.art.scale = sample.surface.size / Portrait.ART
  sample.area = Rect2(center - half, half * 2.)
  sample.focus = lerpf(sample.focus, 1.0 if sample.area.has_point(pointer) else 0.0, 1.0-exp(-dt*9.0))
  if sample.frame.visible:
    sample.frame.present(phase, sample.level, age, draw_age, strike, sample.focus, refined)
  sample.art.visible = effects or close_up
  if sample.art.visible:
    sample.art.pose(phase, age, strike, sample.focus, effects)
  sample.label.position = center + Vector2(-500., half.y + (24. if close_up else 30.*zoom))
  var action := "回合末" if strike < RESOLVE else ("强化" if age < 1.12 else "")
  var title := "凋萎" + (" +%d" % sample.level if sample.level else "")
  if not effects:
    action = "原版"
  elif slow and strike < RESOLVE:
    action += "慢放"
  elif draw_age < WitherFrame.DRAW_TIME and not close_up and refined and age > 1.12:
    action = "入手"
  if not refined and not close_up and effects:
    title += "   旧卡框"
  sample.label.text = title + "   ·   " + (action + "   " if action else "") + "%d 点伤害" % (3 + 3*sample.level)

func update_card(delta: float) -> String:
  var dt := delta * .32 if slow and strike < RESOLVE else delta
  age += dt
  phase += dt
  draw_age = minf(WitherFrame.DRAW_TIME,draw_age+dt)
  strike = minf(RESOLVE, strike + dt)
  if automatic:
    if remaining > TIME_TO_RESET and remaining - dt <= TIME_TO_RESET:
      strike = TIME_TO_RESET - (remaining - dt)
      slow = false
    remaining -= dt
    if remaining <= 0:
      if compare:
        remaining = INTERVAL
      else:
        upgrade(1 if level < 2 else -level)
        if level == 0:
          draw_age = 0.0
  for i in samples.size():
    _present(samples[i], i, dt)
  var controls := "点击  同步慢放" if compare else "↑ ↓  强化"
  if effects and not close_up:
    controls += "     D  入手     B  旧卡框" if refined else "     B  新卡框"
  return controls + "     回车  结算     Shift + 回车  慢放     Tab  " + ("卡牌" if close_up else "放大卡图")

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = make_canvas_position_local(event.position)
    return
  if event is InputEventKey and event.pressed and not event.echo:
    if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
      _resolve(event.shift_pressed)
      return
    if event.keycode == KEY_TAB:
      _zoom(not close_up)
      get_viewport().set_input_as_handled()
      return
    if event.keycode == KEY_H and close_up:
      _zoom(false)
      hand_size = false
    if event.keycode == KEY_B and not close_up and effects:
      refined = not refined
      return
    if event.keycode == KEY_D and refined and not close_up and effects:
      automatic = false
      draw_age = 0.0
      strike = RESOLVE
      remaining = INTERVAL
      slow = false
      return
  if event is InputEventMouseButton and event.pressed:
    var point := make_canvas_position_local(event.position)
    for sample in samples:
      if not sample.area.has_point(point):
        continue
      if compare and event.button_index == MOUSE_BUTTON_LEFT:
        _resolve(true)
      elif not compare and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
        automatic = false
        upgrade(1 if event.button_index == MOUSE_BUTTON_LEFT else -1)
      break
    return
  if compare:
    return
  var step := step_input(event, KEY_UP, KEY_DOWN)
  if step:
    automatic = false
    upgrade(step)
