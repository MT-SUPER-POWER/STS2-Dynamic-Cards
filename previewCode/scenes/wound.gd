extends "res://previewCode/shared/single_card.gd"

const Wound := preload("res://Sts2DynamicCardsCode/wound/wound_frame.gd")
const STAGES := ["初次抽到", "第二次抽到", "第三次及以后"]
@export var compare := false
var frame := Wound.new()
var cards: Array[Control] = []
var wounds: Array[Wound] = []
var labels: Array[Label] = []
var shake := 1.0
var timer := 0.0
var slow := false
var step := 0
var draws := 1

func _ready() -> void:
  if not mount_game():
    frame.free()
    return
  compare = compare or OS.get_cmdline_user_args().has("--compare")
  build_room()
  show_card("wound", frame)
  cards.append(card)
  wounds.append(frame)
  labels.append(caption)
  if compare:
    for i in 2:
      var copy := make_card(self, "wound")
      var fx := Wound.new()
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
  for i in wounds.size():
    wounds[i].restore(i + 1)

func _act(key: Key) -> void:
  if key == KEY_J:
    shake = 0.0
  if key == KEY_G:
    draws = 0
  elif key == KEY_D:
    draws = mini(3, draws + 1)
  elif key in [KEY_1, KEY_2, KEY_3]:
    draws = int(key) - KEY_1 + 1
  for i in wounds.size():
    var fx := wounds[i]
    match key:
      KEY_1, KEY_2, KEY_3:
        if not compare or draws == i + 1:
          fx.cut(draws)
      KEY_D:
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
    if event.keycode not in [KEY_1, KEY_2, KEY_3, KEY_G, KEY_D, KEY_J, KEY_F, KEY_X]:
      return
    automatic = false
    _act(event.keycode)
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
      _act([KEY_G, KEY_D, KEY_J, KEY_D, KEY_F, KEY_D, KEY_F, KEY_X][step])
      timer = 1.75
      step = (step + 1) % 8
  else:
    timer = 0.0
    step = 0
  shake = minf(1.0, shake + delta)
  var offset := sin(shake * 56.) * exp(-shake * 8.) * 16.
  for i in cards.size():
    var view := cards[i]
    var fx := wounds[i]
    if compare:
      view.position = size * .5 + Vector2((i - 1) * 570., -50.)
      view.scale = Vector2.ONE * (.8 if hand_size else 1.57)
      labels[i].position = view.position + Vector2(-500, 246 * view.scale.y)
    view.position.x += offset * view.scale.x
    view.rotation = offset * .0025
    fx.present(clock, delta, effects)
    var state := STAGES[fx.stage - 1] as String
    if not effects:
      state = "原版"
    elif fx.healing:
      state = "消耗 · 合拢结疤"
    elif fx.hurt_age < .34:
      state = "抽痛"
    elif draws == 0 and not compare:
      state = "生成预览"
    elif shake < .4:
      state = "牵扯"
    labels[i].text = "伤口   ·   " + state + ("   × 0.25" if slow else "")
  return "1–3  抽牌阶段    G  生成    D  复抽    左键  晃动    F  受伤    X  消耗    S  慢放"
