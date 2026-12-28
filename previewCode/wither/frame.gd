extends "res://Sts2DynamicCardsCode/wither/wither_frame.gd"

# Keep the B-key comparison and the old four-pass hands out of the mod.
const Legacy := preload("legacy_grip.gd")
var legacy: Legacy

func present(time: float, n: int, since_upgrade: float, arrival: float, beat: float,
    attention: float, refined: bool) -> void:
  if not refined and not legacy:
    legacy = Legacy.new()
    add_child(legacy)
  grip.visible = refined
  if legacy:
    legacy.visible = not refined
    if not refined:
      legacy.pose(time, n, since_upgrade)
  pose(time, n, since_upgrade, arrival, beat, attention)
