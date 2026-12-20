extends "res://previewCode/shared/status_event.gd"

const Dazed := preload("res://Sts2DynamicCardsCode/dazed/dazed_frame.gd")

func _ready() -> void:
  setup("dazed", Dazed.new(), Color(0.23, 0.46, 0.96), "晕眩进入手牌")
