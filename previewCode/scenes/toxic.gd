extends "res://previewCode/shared/status_event.gd"

const Toxic := preload("res://Sts2DynamicCardsCode/toxic/toxic_frame.gd")

func _ready() -> void:
  setup("toxic", Toxic.new(), Color("378456"), "模拟毒素留在手中到回合结束")

func update_card(delta: float) -> String:
  var controls := super.update_card(delta)
  # Show the normal 250 ms cubic lift, then keep the card in view so
  # the last bubbles are visible. Only the preview moves the card.
  var lift := (1.0 - pow(1.0 - minf(age / 0.25, 1.0), 3.0)) * (1.0 - smoothstep(0.45, Toxic.DURATION, age))
  card.position.y += 56.0 - 82.0 * lift
  card.scale = Vector2.ONE * (1.54 + 0.42 * lift)
  atmosphere.set_shader_parameter("lift", lift)
  return controls
