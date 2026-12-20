extends "res://previewCode/shared/status_event.gd"

const Burn := preload("res://Sts2DynamicCardsCode/burn/burn_frame.gd")

func _ready() -> void:
  setup("burn", Burn.new(), Color(0.94, 0.27, 0.09), "回合末结算灼伤")
