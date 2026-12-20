extends Node2D

# Shared by the event-driven Burn and Dazed portraits. In the game surface is
# our own child. F6 uses the preview portrait directly for the vanilla toggle.
var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var portrait_fx := ShaderMaterial.new()
var rim := ShaderMaterial.new()
var light: Texture2D
var time := 0.0
var surge := 0.0

func setup(target: TextureRect, id: String, portrait_shader: Shader, rim_shader: Shader) -> void:
  surface = target
  original = surface.texture
  original_material = surface.material
  artwork = load("res://images/packed/card_portraits/status/%s.png" % id)
  light = load("res://images/vfx/light.png")
  var additive := CanvasItemMaterial.new()
  additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
  material = additive
  portrait_fx.shader = portrait_shader
  rim.shader = rim_shader
  var edge := ColorRect.new()
  edge.size = Vector2(416, 544)
  edge.position = -edge.size * 0.5
  edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
  edge.material = rim
  edge.show_behind_parent = true
  add_child(edge)

func update_layers(clock: float, strength: float, enabled: bool) -> void:
  if visible != enabled or (surface.material == portrait_fx) != enabled:
    visible = enabled
    surface.material = portrait_fx if enabled else original_material
    surface.texture = artwork if enabled else original
  if not enabled:
    return
  time = clock
  surge = strength
  for layer in [portrait_fx, rim]:
    layer.set_shader_parameter("phase", time)
    layer.set_shader_parameter("surge", surge)
  queue_redraw()

func glow(at: Vector2, radius: float, color: Color) -> void:
  var half := Vector2.ONE * radius
  draw_texture_rect(light, Rect2(at - half, half * 2.0), false, color)
