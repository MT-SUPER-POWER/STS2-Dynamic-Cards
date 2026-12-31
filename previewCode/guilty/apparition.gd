extends Node2D

const Mist := preload("res://preview/guilty/mist.gdshader")
const Portrait := preload("res://preview/guilty/portrait.gdshader")
const ShadowPlay := preload("res://preview/guilty/shadow_play.gdshader")
const Hands := preload("res://previewCode/guilty/hands.gd")
const FIELD := Vector2(600,640)
const LOOP := 10.
enum Mode { COMBINED, LIGHT_ONLY, CLASSIC }
var mode := Mode.COMBINED
var sheet := ColorRect.new()
var hands := Hands.new()
var veil := ShaderMaterial.new()
var painting: TextureRect
var paint := ShaderMaterial.new()
var light := ShaderMaterial.new()
var animate_art := true
var freedom := 0.

func _ready() -> void:
  sheet.size = FIELD
  sheet.position = -.5*FIELD
  sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
  veil.shader = Mist
  # Mipmaps keep the turbulent folds from sparkling at hand size.
  var noise: Image = load("res://images/vfx/noise_cloud_seamless.png").get_image()
  if noise.is_compressed(): noise.decompress()
  noise.generate_mipmaps()
  veil.set_shader_parameter("cloud",ImageTexture.create_from_image(noise))
  add_child(hands)
  hands.setup()
  veil.set_shader_parameter("hands",hands.get_texture())
  sheet.material = veil
  add_child(sheet)

# The extra surface follows the original portrait's clip and draw order.
# The overlay lives elsewhere, so remove its surface explicitly on detach.
func bind_portrait(original: TextureRect) -> void:
  painting = TextureRect.new()
  painting.name = "GuiltyPainting"
  painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
  painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  painting.texture = load("res://images/packed/card_portraits/curse/guilty.png")
  paint.shader = Portrait
  paint.set_shader_parameter("cloud",veil.get_shader_parameter("cloud"))
  paint.set_shader_parameter("figures",hands.get_texture())
  light.shader = ShadowPlay
  painting.material = light
  original.add_child(painting)
  painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_freedom(value: float) -> void:
  freedom = value
  paint.set_shader_parameter("freedom",value)
  light.set_shader_parameter("freedom",value)

static func mist_weight(released: float) -> float:
  return 1.-.89*smoothstep(.0,1.,released)

func _exit_tree() -> void:
  if is_instance_valid(painting):
    painting.hide()
    painting.queue_free()

func set_painted(value: bool) -> void:
  hands.set_painted(value)
  veil.set_shader_parameter("painted",value)

func _neighbor(card: CanvasItem) -> Vector4:
  if not is_instance_valid(card) or not card.is_visible_in_tree():
    return Vector4.ZERO
  var to_screen := card.get_global_transform_with_canvas()
  if is_zero_approx(to_screen.determinant()): return Vector4.ZERO
  var to_card := to_screen.affine_inverse()*get_global_transform_with_canvas()
  return Vector4(to_card.origin.x,to_card.origin.y,to_card.x.x,to_card.x.y)

func pose(clock: float, nestled: float, left: CanvasItem = null, right: CanvasItem = null, fog_only := false) -> void:
  var phase := fposmod(clock,LOOP)/LOOP
  sheet.visible = mode != Mode.LIGHT_ONLY
  var frame_active := visible and sheet.visible
  var use_hands := frame_active and not fog_only
  hands.render_target_update_mode = SubViewport.UPDATE_ALWAYS if use_hands else SubViewport.UPDATE_DISABLED
  if frame_active:
    sheet.self_modulate.a = mist_weight(freedom) if mode == Mode.COMBINED and animate_art and not fog_only else 1.
    veil.set_shader_parameter("cycle",phase)
    veil.set_shader_parameter("nestled",nestled)
    veil.set_shader_parameter("left_card",_neighbor(left))
    veil.set_shader_parameter("right_card",_neighbor(right))
    veil.set_shader_parameter("reaching",use_hands)
    if use_hands:
      hands.pose(clock,nestled)
      veil.set_shader_parameter("roots",hands.roots)

  if not is_instance_valid(painting): return
  painting.visible = visible and animate_art and not fog_only
  if not painting.visible: return
  # New lighting uses only the game's own artwork. The previous study
  # keeps its 3D projection for a same-time comparison.
  var active := paint if mode == Mode.CLASSIC else light
  if painting.material != active:
    painting.material = active
  active.set_shader_parameter("cycle",phase)
  if mode == Mode.CLASSIC:
    paint.set_shader_parameter("nestled",nestled)
    if hands.roots.size() > Hands.LEADING_RIGHT:
      paint.set_shader_parameter("left_wrist",hands.roots[Hands.LEADING_LEFT])
      paint.set_shader_parameter("right_wrist",hands.roots[Hands.LEADING_RIGHT])
