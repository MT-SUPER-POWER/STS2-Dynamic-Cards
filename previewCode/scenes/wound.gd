extends "res://previewCode/shared/single_card.gd"

const PortraitReview := preload("res://previewCode/wound/portrait_review.gd")
const Wound := preload("res://Sts2DynamicCardsCode/wound/wound_frame.gd")
const Stitched := preload("res://previewCode/wound/stitched_wound.gd")
const SEWN_STAGES := ["初次抽到 · 三针", "第二次 · 两针", "第三次 · 一针", "第四次起 · 全断"]
const SEWN_SEQUENCE := [KEY_1, KEY_T, KEY_2, KEY_J, KEY_3, KEY_F, KEY_4, KEY_X]
const STAGES := ["初次抽到", "第二次抽到", "第三次及以后"]
const SEQUENCE := [KEY_G, KEY_D, KEY_T, KEY_D, KEY_J, KEY_D, KEY_F, KEY_X]
@export var compare := false
@export var stitches := false
@export var art_review := false
var frame: Node2D
var stages := STAGES
var sequence := SEQUENCE
var cards: Array[Control] = []
var wounds: Array[Node2D] = []
var labels: Array[Label] = []
var brush := 1.0
var shake := 1.0
var timer := 0.0
var slow := false
var step := 0
var draws := 1

func _make_frame() -> Node2D:
  return Stitched.new() if stitches else Wound.new()

func _ready() -> void:
  var options := OS.get_cmdline_user_args()
  compare = compare or options.has("--compare")
  if art_review or options.has("--art"):
    set_process(false)
    set_process_input(false)
    set_process_unhandled_key_input(false)
    var review := PortraitReview.new()
    review.name = "PortraitReview"
    review.framed = compare
    add_child(review)
    review.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    return
  if not mount_game():
    return
  stitches = stitches or options.has("--stitches")
  if stitches:
    stages = SEWN_STAGES
    sequence = SEWN_SEQUENCE
  frame = _make_frame()
  build_room()
  show_card("wound", frame)
  cards.append(card)
  wounds.append(frame)
  labels.append(caption)
  if compare:
    for i in stages.size() - 1:
      var copy := make_card(self, "wound")
      var fx := _make_frame()
      copy.get_node("%OverlayContainer").add_child(fx)
      cards.append(copy)
      wounds.append(fx)
      labels.append(make_label(29, LABEL))
  for i in wounds.size():
    wounds[i].bind(cards[i].get_node("%Portrait"))
    labels[i].visible = hint.visible
  reset_demo()

func reset_demo() -> void:
  automatic = false
  slow = false
  draws = 1
  timer = 0.0
  step = 0
  shake = 1.0
  brush = 1.0
  for i in wounds.size():
    wounds[i].restore(i + 1)
  if stitches and not compare:
    frame.cut(1)

func _act(key: Key) -> void:
  var capped := stitches and draws == 4 and not compare
  if key == KEY_J:
    shake = 0.0
  brush = 0.0 if key == KEY_T else 1.0
  if key == KEY_G:
    draws = 0
  elif key == KEY_D:
    draws = mini(stages.size(), draws + 1)
  elif key in [KEY_1, KEY_2, KEY_3, KEY_4]:
    draws = int(key) - KEY_1 + 1
  for i in wounds.size():
    var fx = wounds[i]
    match key:
      KEY_1, KEY_2, KEY_3, KEY_4:
        if not compare or draws == i + 1:
          fx.cut(draws)
      KEY_D:
        if capped:
          fx.reopen()
        else:
          fx.cut(fx.stage if compare else draws)
      KEY_G:
        fx.cut(i + 1)
      KEY_F:
        fx.hurt()
      KEY_X:
        fx.heal()

func _input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo():
    return
  if event is InputEventKey:
    if event.keycode == KEY_S:
      slow = not slow
      return
    var key: Key = event.keycode
    if stitches and key in [KEY_ENTER, KEY_KP_ENTER]:
      if event.shift_pressed:
        slow = true
      key = KEY_X
    if key == KEY_4 and not stitches:
      return
    if key not in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_G, KEY_D, KEY_J, KEY_F, KEY_X, KEY_T]:
      return
    automatic = false
    _act(key)
  elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
    for view in cards:
      if Rect2(-150,-211,300,422).has_point(view.get_local_mouse_position()):
        automatic = false
        _act(KEY_J if event.button_index == MOUSE_BUTTON_LEFT else KEY_F)
        return

func update_card(delta: float) -> String:
  if slow:
    clock -= .75 * delta
    delta *= .25
  if automatic:
    timer -= delta
    if timer <= 0.0:
      _act(sequence[step])
      timer = 1.75
      step = (step + 1) % sequence.size()
  else:
    timer = 0.0
    step = 0
  brush = minf(1.0, brush + delta)
  shake = minf(1.0, shake + delta)
  var offset := sin(shake * 56.) * exp(-shake * 8.) * 16.
  for i in cards.size():
    var view := cards[i]
    var fx = wounds[i]
    if compare:
      var offset_x := (i - (cards.size()-1)*.5) * (462. if stitches else 570.)
      view.position = size * .5 + Vector2(offset_x,-50.)
      view.scale = Vector2.ONE * (.8 if hand_size else (1.13 if stitches else 1.57))
      labels[i].position = view.position + Vector2(-500, 246 * view.scale.y)
    view.position.x += offset * view.scale.x
    view.rotation = offset * .0025
    var aim := Vector2.INF
    if brush < .53:
      # Feed the real crossing and release code in card coordinates.
      var x: float = [-49.,6.,56.,-7.][i]
      aim = Vector2(x,.578*x-79.5) + Vector2(24.,-48.) * smoothstep(.042,.155,brush)
    fx.present(clock, delta, effects, aim)
    var state: String = stages[fx.stage - 1]
    if not effects:
      state = "原版"
    elif fx.healing:
      state = "消耗 · 缝合" if stitches else "消耗 · 合拢结疤"
    elif brush < .53 or (fx.hurt_by_touch and fx.hurt_age < .41):
      state = "触碰刀口"
    elif fx.hurt_age < .34:
      state = "受伤 · 抽痛"
    elif draws == 0 and not compare:
      state = "生成预览"
    elif shake < .4:
      state = "牵扯"
    var title := "" if compare and stitches else "伤口   ·   "
    labels[i].text = title + state + ("   × 0.25" if slow and not compare else "")
  if stitches:
    return "1–4  抽牌次数    D  复抽    T  触碰    左键  晃动    F  受伤    X  缝合    S  慢放"
  return "1–3  阶段    G  生成    D  复抽    T  触碰    左键  晃动    F  受伤    X  消耗    S  慢放"
