extends Node2D

const LINKS := preload("res://Sts2DynamicCards/normality/bound_links.gdshader")
static var _bound_scene: PackedScene
var metal := ShaderMaterial.new()
var border: TextureRect
var glow: TextureRect
var strands: TextureRect
var tint: TextureRect
var lower: Sprite2D
var taut := false

# Use one visual treatment for the curse and the cards it catches. The
# mounted Bound scene is our own instance, never the game's affliction.
func _init(tensioned: bool, frame_only: bool, source := false) -> void:
  if _bound_scene == null:
    _bound_scene = load("res://scenes/cards/overlays/afflictions/bound.tscn")
  var layer: Control = _bound_scene.instantiate()
  layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
  var effect := layer.get_child(0)
  tint = effect.get_node("card_mask")
  var vignette: TextureRect = effect.get_node("card_mask/card_vignette")
  vignette.visible = not frame_only
  vignette.self_modulate = Color("25083b83")
  border = effect.get_node("card_mask/border")
  glow = effect.get_node("card_mask/card_glow")
  var sparks: GPUParticles2D = effect.get_node("card_mask/vfx_common_specks")
  if source:
    sparks.local_coords = true
    sparks.self_modulate = Color("ffbc64")
  else:
    # One emitter on Normality is enough for the whole hand.
    sparks.free()
  strands = effect.get_node("vfx_container/main")
  metal.shader = LINKS
  if not source:
    # After the relay the neighbours sleep. Let the shader carry the
    # trailing motion, with a different phase for each card.
    metal.set_shader_parameter("hand_phase", float(get_instance_id() % 127) * .05)
  metal.set_shader_parameter("frame_only", frame_only)
  set_taut(tensioned)
  strands.material = metal
  strands.self_modulate = Color.WHITE
  strands.scale = Vector2.ONE * 1.20
  add_child(layer)

func set_taut(value: bool) -> void:
  taut = value
  metal.set_shader_parameter("taut", taut)

# v0.115.0 draws Frame, DescriptionLabel, PortraitBorder, then overlays.
# Keep the lower run above our tint but under the lettering. Only our two
# draw items change parent. The nodes' lifetime stays tied to the lock.
func protect_text(overlay: Node) -> void:
  var label := overlay.get_node_or_null("%DescriptionLabel") as RichTextLabel
  var frame := overlay.get_node_or_null("%Frame") as TextureRect
  if not label or not frame or not frame.visible or label.get_content_width() < 174:
    return
  lower = Sprite2D.new()
  lower.texture = strands.texture
  lower.scale = Vector2.ONE * 506.4 / lower.texture.get_width()
  lower.material = metal
  lower.set_instance_shader_parameter("body_pass", true)
  metal.set_shader_parameter("split_body", true)
  tint.tree_entered.connect(_draw_under_label.bind(frame, tint, 0))
  _draw_under_label(frame, tint, 0)
  lower.tree_entered.connect(func():
    lower.position = frame.size * .5
    _draw_under_label(frame, lower, 1))
  add_child(lower)

func _draw_under_label(frame: TextureRect, item: CanvasItem, index: int) -> void:
  RenderingServer.canvas_item_set_parent(item.get_canvas_item(), frame.get_canvas_item())
  RenderingServer.canvas_item_set_draw_index(item.get_canvas_item(), index)

func set_strength(alpha: float) -> void:
  modulate.a = alpha
  if lower:
    tint.modulate.a = alpha
    lower.self_modulate.a = alpha
    lower.visible = strands.visible

# The two diagonals take up slack at different times. A short, fast draw is
# followed by a few pixels of backlash, never a full reversal of the chain.
static func _feed(t: float) -> float:
  var phase := fposmod(t, 2.55)
  return 28.0 * t + 92.0 * floorf(t / 2.55) + 98.0 * smoothstep(.04,.28,phase) - 6.0 * smoothstep(.28,.36,phase)

static func kick(t: float) -> float:
  var since := fposmod(t,2.55) - .23
  return 0.0 if since < 0.0 else 2.6 * sin(since * 59.0) * exp(-since * 13.0)

static func travel(time: float, amount: Vector3, hit: float) -> Vector4:
  var a := time + .83
  var b := time + 2.16
  var bite := amount.z * 64.0
  return Vector4(_feed(a) + amount.x * 85. + bite, _feed(b) + amount.y * 85. + bite,
    kick(a) * (1. - amount.z) + hit * 2.2, kick(b) * (1. - amount.z) - hit * 2.2)

func pose(time: float, amount: Vector3, flash: float, drive: Vector4, hit: float) -> void:
  # Neighbours stop processing after the catch. Settle on the same crimson
  # violet for every card, regardless of when the chain reached it.
  var pulse := .5 + .5 * sin(time * 3.1) * (1. - amount.z)
  var sealed := amount.z * (.7 + .3 * pulse)
  border.self_modulate = Color("743dbece").lerp(Color("9c2449de"), sealed)
  glow.self_modulate = Color("af63ffe6").lerp(Color("ff6553ea"), sealed)
  glow.self_modulate.a = .52 + .23 * pulse + .24 * flash
  metal.set_shader_parameter("catch_amount", amount)
  if taut:
    metal.set_shader_parameter("drive", drive)
  metal.set_shader_parameter("phase", time)
  metal.set_shader_parameter("hit", hit)
  metal.set_shader_parameter("sealed", sealed)
