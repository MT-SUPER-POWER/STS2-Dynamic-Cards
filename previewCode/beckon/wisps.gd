extends "res://Sts2DynamicCardsCode/beckon/beckon_frame.gd"

# A2 is retained only for the side-by-side preview. B4 uses the runtime card.
func bind(portrait: TextureRect) -> void:
  _custom_wisps = true
  super(portrait)
  sprite = load("res://images/vfx/vfx_heal_osty/spirit_asset.png")
  if _wisps_node:
    _wisps_node.hide()

func _draw() -> void:
  if presence <= 0.012:
    return
  for i in SOULS:
    var head := _head_positions[i]
    var alpha := presence * smoothstep(3.0, 22.0, head.distance_to(pupil))
    if alpha < 0.01:
      continue
    var seed := 2.4 * i
    var sway := sin(clock * 3.8 + seed)
    var scale_factor := (0.96 + 0.13 * sin(seed) + 0.06 * heartbeat) * (1.0 - 0.25 * draw_in)
    var tilt := 0.18 * sway + 0.18 * cos(seed + clock * 1.8)
    draw_set_transform(head, tilt, Vector2(-1 if i % 2 else 1, 1) * scale_factor)
    var src := Rect2(Vector2.ZERO, sprite.get_size())
    src.size.x *= 0.25
    src.position.x = (floori(clock * 9.0 + i * 1.7) % 4) * src.size.x
    var tint := MINT.lerp(Color("c2fff0"), 0.25 + 0.2 * heartbeat)
    var rect := Rect2(-Vector2(36, 53) * 0.5, Vector2(36, 53))
    draw_texture_rect_region(sprite, rect.grow(3.0), src, Color(SEA, alpha * 0.92))
    draw_texture_rect_region(sprite, rect, src, Color(tint, alpha))
    draw_set_transform(Vector2.ZERO)
