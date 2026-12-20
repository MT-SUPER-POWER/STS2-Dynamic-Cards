extends "res://previewCode/shared/single_card.gd"

const VoidFrame := preload("res://Sts2DynamicCardsCode/void/void_frame.gd")
var frame := VoidFrame.new()
var draw_age := -1.0

func _ready() -> void:
  if not mount_game():
    return
  build_backdrop(Color(0.44, 0.25, 0.71))
  show_card("void", frame)
  frame.bind(card.get_node("%Portrait"))

func reset_demo() -> void:
  draw_age = -1.0

func update_card(delta: float) -> String:
  if automatic:
    draw_age = fposmod(clock - 2.6, 5.0)
  elif draw_age >= 0.0:
    draw_age += delta
  if draw_age >= VoidFrame.DURATION:
    draw_age = -1.0
  frame.pose(clock, draw_age, effects)
  return "点击卡牌或按右键  抽到虚空"

func _input(event: InputEvent) -> void:
  if event is InputEventMouseButton and event.pressed:
    var clicked_card: bool = event.button_index == MOUSE_BUTTON_LEFT and over_card(make_canvas_position_local(event.position))
    if event.button_index == MOUSE_BUTTON_RIGHT or clicked_card:
      automatic = false
      draw_age = 0.0
