extends Control

const Assets := preload("res://previewCode/shared/game_assets.gd")
const Gallery := preload("res://previewCode/shared/nexus_gallery.gd")
const LIGHTS := {
  "slimed": Color("92e51a"), "wither": Color("e72876"), "beckon": Color("3cdacf"),
  "normality": Color("bd53fe"), "void": Color("ff3354"),
  "burn": Color("ff681b"), "dazed": Color("2972ff"),
}
var assets := Assets.new()

func _ready() -> void:
  var error := ERR_FILE_NOT_FOUND
  if OS.get_cmdline_user_args().has("--nexus"):
    var gallery := Gallery.new()
    add_child(gallery)
    if gallery.mount_game():
      error = await render_cover("res://dist/nexus/header.png", Vector2i(1300, 372), banner)
      if error == OK:
        error = await gallery.render(create_stage(Vector2i(1920, 1080)), five_cards)
  elif assets.mount(Assets.find_game_pack(), []):
    error = await render_cover("res://workshop/image.png", Vector2i(960, 540), five_cards)
    if error == OK:
      error = await render_cover("res://assets/banner.png", Vector2i(1920, 550), banner)
  get_tree().quit(error)

# Render at a fixed size so editor docking, window size and DPI do not affect the export.
func create_stage(size: Vector2i) -> Control:
  var viewport := SubViewport.new()
  viewport.size = size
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
  return stage

func render_cover(path: String, size: Vector2i, layout: Callable) -> Error:
  var stage := create_stage(size * 2)
  var viewport := stage.get_viewport()
  layout.call(stage)
  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
  var shot := viewport.get_texture().get_image()
  shot.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
  viewport.queue_free()
  return shot.save_png(path)

# Nexus overlays the title on the lower left and the download buttons along the bottom.
func banner(stage: Control) -> void:
  place(stage, "slimed", 248, 492, -13, 0.65)
  place(stage, "void", 1672, 492, 13, 0.65)
  place(stage, "wither", 478, 480, -9, 0.73)
  place(stage, "normality", 1442, 480, 9, 0.73)
  place(stage, "dazed", 719, 487, -5, 0.79)
  place(stage, "burn", 1201, 498, 5, 0.76)
  place(stage, "beckon", 960, 496, 0, 0.90)

func five_cards(stage: Control) -> Dictionary:
  return {
    "slimed": place(stage, "slimed", 323, 631, -20, 1.19),
    "normality": place(stage, "normality", 1597, 631, 20, 1.19),
    "dazed": place(stage, "dazed", 580, 529, -10, 1.52),
    "burn": place(stage, "burn", 1340, 543, 10, 1.48),
    "beckon": place(stage, "beckon", 960, 505, 0, 1.88),
  }

func place(stage: Control, id: String, x: int, y: int, angle: float, zoom: float) -> Node2D:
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
    "burn":
      portrait.position.x += 38
      frame.effect.pose(2.5, 0.65, true)
    "dazed":
      portrait.position.x -= 30
      frame.effect.pose(2.5, 0.55, true)
  return frame.effect
