extends Node2D

# Shared by the event-driven status portraits. In the game surface is
# our own child. F6 uses the preview portrait directly for the vanilla toggle.
static var _additive_material: CanvasItemMaterial
static var _light_texture: Texture2D
static var _artworks := {}

var surface: TextureRect
var show_frame := true
var uses_custom_draw := false
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var portrait_fx: ShaderMaterial
var rim: ShaderMaterial
var light: Texture2D
var time := 0.0
var surge := 0.0
var _last_surge := -1.0

func setup(target: TextureRect, id: String, portrait_shader: Shader, rim_shader: Shader) -> void:
  surface = target
  if surface:
    original = surface.texture
    original_material = surface.material
    artwork = _artworks.get(id)
    if artwork == null:
      artwork = load("res://images/packed/card_portraits/status/%s.png" % id)
      _artworks[id] = artwork
    portrait_fx = ShaderMaterial.new()
    portrait_fx.shader = portrait_shader
  if show_frame:
    if _light_texture == null:
      _light_texture = load("res://images/vfx/light.png")
    if _additive_material == null:
      _additive_material = CanvasItemMaterial.new()
      _additive_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    light = _light_texture
    material = _additive_material
    rim = ShaderMaterial.new()
    rim.shader = rim_shader
    rim.set_shader_parameter("frame_only", not surface)
    var edge := ColorRect.new()
    edge.size = Vector2(416, 544)
    edge.position = -edge.size * 0.5
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    edge.material = rim
    edge.show_behind_parent = true
    add_child(edge)

func update_layers(clock: float, strength: float, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == portrait_fx) != enabled:
    surface.material = portrait_fx if enabled else original_material
    surface.texture = artwork if enabled else original
  if not enabled:
    return
  time = clock
  surge = strength
  if surface:
    portrait_fx.set_shader_parameter("phase", time)
  if show_frame:
    rim.set_shader_parameter("phase", time)
  if surge != _last_surge:
    _last_surge = surge
    if surface:
      portrait_fx.set_shader_parameter("surge", surge)
    if show_frame:
      rim.set_shader_parameter("surge", surge)
  if show_frame and uses_custom_draw:
    queue_redraw()

func glow(at: Vector2, radius: float, color: Color) -> void:
  var half := Vector2.ONE * radius
  draw_texture_rect(light, Rect2(at - half, half * 2.0), false, color)
