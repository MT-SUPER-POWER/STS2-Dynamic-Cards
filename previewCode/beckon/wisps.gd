extends "res://Sts2DynamicCardsCode/beckon/beckon_frame.gd"

# A2 is retained only for the side-by-side preview. B4 uses the runtime card.
func bind(portrait: TextureRect) -> void:
  super(portrait)
  sprite = load("res://images/vfx/vfx_heal_osty/spirit_asset.png")

func _draw_wisp(i: int, _sway: float, alpha: float) -> void:
  var src := Rect2(Vector2.ZERO, sprite.get_size())
  src.size.x *= 0.25
  src.position.x = (floori(clock * 9.0 + i * 1.7) % 4) * src.size.x
  _silhouette(Vector2(36, 53), src, alpha)
