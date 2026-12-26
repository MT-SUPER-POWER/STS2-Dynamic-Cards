extends "res://previewCode/shared/single_card.gd"

const Bane := preload("res://Sts2DynamicCardsCode/ascenders_bane/ascenders_bane_frame.gd")
const HOLD := 5.0
const ANTICIPATION := Bane.Wake.ANTICIPATION
const REPLAY := Bane.Wake.WRAP_TIME + Bane.Wake.DURATION + 0.4
var frame := Bane.new()
var age := 0.0
var exhaust_age := -1.0
var vfx: Node2D
var gaze := Vector2.ZERO
var pointer := Vector2.ZERO
var pointer_age := 10.0

func _ready() -> void:
  if not mount_game():
    return
  build_room("glory", ["00_a", "01_a", "02_b", "03_c"], Color("10091c94"))
  show_card("ascenders_bane", frame)
  frame.bind(card.get_node("%Portrait"))
  caption.visible = hint.visible
  reset_demo()

func layout_card() -> void:
  card.position = size * 0.5 - Vector2(0, 0 if not hint.visible else 50)
  card.scale = Vector2.ONE * (0.8 if hand_size else 1.62)
  caption.position = card.position + Vector2(-500, 249 * card.scale.y)
  if vfx and vfx.get_parent() == self:
    vfx.transform = card.get_transform()

func reset_demo() -> void:
  gaze = Vector2.ZERO
  pointer_age = 10.0
  draw_card()

func draw_card() -> void:
  if vfx:
    vfx.free()
    vfx = null
  card.show()
  age = 0.0
  exhaust_age = -1.0

func exhaust() -> void:
  if vfx:
    return
  exhaust_age = 0.0
  vfx = Node2D.new()
  card.get_node("%CardVfxContainer").add_child(vfx)
  frame.begin_exhaust(vfx)

func update_card(delta: float) -> String:
  age += delta
  pointer_age += delta
  if vfx:
    exhaust_age += delta
    # Mirror QuickVfx leaving the card. Only the preview hides the card.
    if exhaust_age >= ANTICIPATION and vfx.get_parent() != self:
      vfx.reparent(self)
      card.hide()
    vfx.visible = effects
    if exhaust_age >= REPLAY:
      draw_card()
  elif automatic and age >= HOLD:
    exhaust()
  var idle := Vector2(sin(clock * 0.76) * 0.58, cos(clock * 0.9) * 0.32)
  var aim := Bane.aim_at((pointer - card.position) / card.scale)
  if automatic:
    aim = aim.lerp(idle, smoothstep(1.5, 2.5, pointer_age))
  gaze = gaze.lerp(aim, 1.0 - exp(-delta * 7.0))
  frame.pose(clock, gaze, age, effects)
  caption.text = "回合结束   ·   虚无消耗" if vfx else ("抽入手牌" if age < 1.4 else "进阶之灾   ·   手牌中")
  return "移动鼠标  视差     左键 / ←  入手     右键 / →  虚无"

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = make_canvas_position_local(event.position)
    pointer_age = 0.0
  var step := step_input(event, KEY_LEFT, KEY_RIGHT)
  if step:
    automatic = false
    if step > 0:
      draw_card()
    else:
      exhaust()
