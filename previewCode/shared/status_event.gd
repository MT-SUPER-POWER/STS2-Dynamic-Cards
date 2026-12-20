extends "res://previewCode/shared/single_card.gd"

var frame: Node2D
var action: String
var age := 10.0

func setup(id: String, effect: Node2D, tint: Color, label: String) -> void:
  frame = effect
  if not mount_game():
    frame.free()
    return
  action = label
  build_backdrop(tint)
  show_card(id, frame)
  frame.bind(card.get_node("%Portrait"))

func reset_demo() -> void:
  age = 10.0

func update_card(delta: float) -> String:
  age = fposmod(clock - 2.0, 5.0) if automatic else age + delta
  frame.pose(clock, age, effects)
  return "点击卡牌或按右键  " + action

func _input(event: InputEvent) -> void:
  if event is InputEventMouseButton and event.pressed:
    var clicked: bool = event.button_index == MOUSE_BUTTON_LEFT and over_card(make_canvas_position_local(event.position))
    if event.button_index == MOUSE_BUTTON_RIGHT or clicked:
      automatic = false
      age = 0.0
