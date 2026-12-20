extends Control

const Assets := preload("res://previewCode/shared/game_assets.gd")
const LIGHTS := {
  "slimed": Color("92e51a"), "wither": Color("e72876"), "beckon": Color("3cdacf"),
  "normality": Color("bd53fe"), "void": Color("ff3354"),
}
var assets := Assets.new()

func _ready() -> void:
  if not assets.mount(Assets.find_game_pack(), []):
    push_error("Cannot render covers without the local game PCK.")
    get_tree().quit(1)
    return
  var error := await render_cover(false)
  if error == OK:
    error = await render_cover(true)
  get_tree().quit(error)

# Render at a fixed size so editor docking, window size and DPI do not affect the export.
func render_cover(wide: bool) -> Error:
  var size := Vector2i(1920, 400) if wide else Vector2i(960, 540)
  var viewport := SubViewport.new()
  viewport.size = size * 2
  viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
  add_child(viewport)
  var stage := Control.new()
  stage.size = Vector2(1920, 1080)
  stage.scale = Vector2.ONE * viewport.size.x / stage.size.x
  stage.position.y = (viewport.size.y - stage.size.y * stage.scale.y) / 2
  viewport.add_child(stage)
  for id in ["00_a", "01_b", "02_a", "03_a", "04_b"]:
    var layer := load("res://scenes/backgrounds/soul_fysh_boss/layers/soul_fysh_boss_bg_%s.tscn" % id) as PackedScene
    stage.add_child(layer.instantiate())
  var shade := ColorRect.new()
  shade.size = stage.size
  shade.color = Color("09051e92")
  stage.add_child(shade)

  if wide:
    place(stage, "slimed", 244, 547, -8, 0.71)
    place(stage, "wither", 596, 540, -4, 0.76)
    place(stage, "beckon", 960, 540, 0, 0.79)
    place(stage, "normality", 1324, 540, 4, 0.76)
    place(stage, "void", 1676, 547, 8, 0.71)
  else:
    place(stage, "slimed", 324, 663, -23, 1.23)
    place(stage, "void", 1596, 663, 23, 1.23)
    place(stage, "wither", 584, 539, -11, 1.46)
    place(stage, "normality", 1336, 539, 11, 1.46)
    place(stage, "beckon", 960, 526, 0, 1.84)

  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
  var shot := viewport.get_texture().get_image()
  viewport.queue_free()
  shot.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
  return shot.save_png("res://assets/banner.png" if wide else "res://workshop/image.png")

func place(stage: Control, id: String, x: int, y: int, angle: float, zoom: float) -> void:
  var card := Node2D.new()
  card.position = Vector2(x, y)
  card.rotation_degrees = angle
  card.scale = Vector2.ONE * zoom
  card.z_index = 1
  stage.add_child(card)

  var glow := Sprite2D.new()
  glow.texture = load("res://images/vfx/light.png")
  glow.position = card.position
  glow.scale = Vector2(1270, 1370) * zoom / glow.texture.get_size()
  glow.modulate = Color(LIGHTS[id], 0.48)
  var light_material := CanvasItemMaterial.new()
  light_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
  glow.material = light_material
  stage.add_child(glow)

  # A rounded portrait fills the entire card. Keep each effect in its original
  # coordinate space so the animated border still follows the card's edges.
  var mask := Panel.new()
  var shape := StyleBoxFlat.new()
  shape.set_corner_radius_all(21)
  mask.add_theme_stylebox_override("panel", shape)
  mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
  mask.size = Vector2(300, 422)
  mask.position = -mask.size / 2
  card.add_child(mask)
  var portrait := TextureRect.new()
  portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  portrait.size = Vector2(560, 426)
  portrait.position = (mask.size - portrait.size) / 2
  mask.add_child(portrait)

  var frame := preload("res://Sts2DynamicCards/frame.tscn").instantiate()
  card.add_child(frame)
  frame.set_process(false)
  frame.bind_card(id, portrait, Callable())
  match id:
    "wither":
      portrait.texture = load("res://images/packed/card_portraits/status/wither3.png")
      frame.effect.pose(1.2, 2, 0.55)
    "normality":
      portrait.position.x -= 88
      portrait.texture = load("res://images/packed/card_portraits/curse/normality.png")
      frame.effect.pose(1.2, 3, 1.0)
    "beckon":
      portrait.position.x += 12
      frame.effect.pose(0.06, Vector2.ZERO, false, false, 1.0, true)
    "slimed":
      frame.effect.pose(1.2, 0.0, Vector2.ZERO, card.rotation, -1.0, false, true)
    "void":
      portrait.position.x += 8
      frame.effect.pose(3.0, 1.73, true)
