extends Node2D

const Mist := preload("res://preview/guilty/mist.gdshader")
const Portrait := preload("res://preview/guilty/portrait.gdshader")
const ShadowPlay := preload("res://preview/guilty/shadow_play.gdshader")
const GuiltyFrameShader := preload("res://preview/guilty/guilty_frame.gdshader")
const ToonHandComposite := preload("res://preview/guilty/toon_hand_composite.gdshader")
const ToonHands := preload("res://previewCode/guilty/toon_hands.gd")
const Hands := preload("res://previewCode/guilty/hands.gd")

const FIELD_CLASSIC := Vector2(600, 640)
const FIELD_NEW := Vector2(500, 620)
const LOOP := 10.
enum Mode { COMBINED, LIGHT_ONLY, CLASSIC }
var mode := Mode.COMBINED

# New stylized 2D-toon-shaded hand layer + painterly wrap-mist frame
var frame_sheet := ColorRect.new()
var frame_mat := ShaderMaterial.new()
var toon_hands := ToonHands.new()
var toon_hand_rect := TextureRect.new()
var toon_comp_mat := ShaderMaterial.new()

# Legacy 3D layers kept solely for Mode.CLASSIC A/B comparison
var sheet := ColorRect.new()
var hands := Hands.new()
var veil := ShaderMaterial.new()

var painting: TextureRect
var paint := ShaderMaterial.new()
var light := ShaderMaterial.new()
var animate_art := true
var freedom := 0.

# Cached card chrome nodes & original materials for whole-card dawn color harmony
var _banner_nodes: Array[CanvasItem] = []
var _banner_orig_mat: Material
var _banner_mod_mat: ShaderMaterial
var _frame_node: CanvasItem
var _frame_orig_mat: Material
var _frame_mod_mat: ShaderMaterial

func _ready() -> void:
  var noise: Image = load("res://images/vfx/noise_cloud_seamless.png").get_image()
  if noise.is_compressed(): noise.decompress()
  noise.generate_mipmaps()
  var cloud_tex := ImageTexture.create_from_image(noise)

  # Painterly frame overlay (wrap mist + sleek bottom ink + progressive dawn beam).
  frame_sheet.size = FIELD_NEW
  frame_sheet.position = -0.5 * FIELD_NEW
  frame_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
  frame_mat.shader = GuiltyFrameShader
  frame_mat.set_shader_parameter("cloud", cloud_tex)
  frame_sheet.material = frame_mat
  add_child(frame_sheet)

  # Sculpted hand.glb rendered through true 2D comic cel-shading + crisp ink outline.
  add_child(toon_hands)
  toon_hands.setup()
  toon_hand_rect.size = FIELD_NEW
  toon_hand_rect.position = -0.5 * FIELD_NEW
  toon_hand_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  toon_hand_rect.texture = toon_hands.get_texture()
  toon_hand_rect.z_index = 0
  toon_comp_mat.shader = ToonHandComposite
  toon_hand_rect.material = toon_comp_mat
  add_child(toon_hand_rect)

  # Classic 3D comparison study (disabled whenever mode != CLASSIC).
  sheet.size = FIELD_CLASSIC
  sheet.position = -0.5 * FIELD_CLASSIC
  sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
  veil.shader = Mist
  veil.set_shader_parameter("cloud", cloud_tex)
  add_child(hands)
  hands.setup()
  hands.render_target_update_mode = SubViewport.UPDATE_DISABLED
  veil.set_shader_parameter("hands", hands.get_texture())
  sheet.material = veil
  sheet.hide()
  add_child(sheet)

func bind_card(card: Control) -> void:
  bind_portrait(card.get_node("%Portrait"))
  _banner_nodes.clear()
  for node_name in ["%TitleBanner", "%PortraitBorder", "%TypePlaque"]:
    var item := card.get_node_or_null(node_name) as CanvasItem
    if item:
      _banner_nodes.append(item)
  if not _banner_nodes.is_empty():
    _banner_orig_mat = _banner_nodes[0].material
    if _banner_orig_mat is ShaderMaterial:
      _banner_mod_mat = (_banner_orig_mat as ShaderMaterial).duplicate()
  _frame_node = card.get_node_or_null("%Frame") as CanvasItem
  if _frame_node:
    _frame_orig_mat = _frame_node.material
    if _frame_orig_mat is ShaderMaterial:
      _frame_mod_mat = (_frame_orig_mat as ShaderMaterial).duplicate()

func bind_portrait(original: TextureRect) -> void:
  painting = TextureRect.new()
  painting.name = "GuiltyPainting"
  painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
  painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  painting.texture = load("res://images/packed/card_portraits/curse/guilty.png")
  paint.shader = Portrait
  paint.set_shader_parameter("cloud", veil.get_shader_parameter("cloud"))
  paint.set_shader_parameter("figures", hands.get_texture())
  light.shader = ShadowPlay
  painting.material = light
  original.add_child(painting)
  painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_freedom(value: float) -> void:
  freedom = value
  paint.set_shader_parameter("freedom", value)
  light.set_shader_parameter("freedom", value)

static func mist_weight(released: float) -> float:
  return 1. - .89 * smoothstep(.0, 1., released)

func _restore_chrome() -> void:
  for tr in _banner_nodes:
    if is_instance_valid(tr):
      tr.material = _banner_orig_mat
  if is_instance_valid(_frame_node):
    _frame_node.material = _frame_orig_mat

func _apply_chrome_harmony(enabled: bool) -> void:
  if not enabled:
    _restore_chrome()
    return
  var dawn := smoothstep(.08, 1., freedom)
  if _banner_mod_mat != null:
    _banner_mod_mat.set_shader_parameter("h", lerpf(0.27, 0.34, dawn))
    _banner_mod_mat.set_shader_parameter("s", lerpf(1.10, 0.36, dawn))
    _banner_mod_mat.set_shader_parameter("v", lerpf(0.86, 1.00, dawn))
    for tr in _banner_nodes:
      if is_instance_valid(tr) and tr.material != _banner_mod_mat:
        tr.material = _banner_mod_mat
  if _frame_mod_mat != null:
    _frame_mod_mat.set_shader_parameter("h", lerpf(0.85, 0.62, dawn))
    _frame_mod_mat.set_shader_parameter("s", lerpf(0.05, 0.14, dawn))
    _frame_mod_mat.set_shader_parameter("v", lerpf(0.50, 0.62, dawn))
    if is_instance_valid(_frame_node) and _frame_node.material != _frame_mod_mat:
      _frame_node.material = _frame_mod_mat

func _exit_tree() -> void:
  _restore_chrome()
  if is_instance_valid(painting):
    painting.hide()
    painting.queue_free()

func set_painted(value: bool) -> void:
  hands.set_painted(value)
  veil.set_shader_parameter("painted", value)

func _neighbor(card: CanvasItem) -> Vector4:
  if not is_instance_valid(card) or not card.is_visible_in_tree():
    return Vector4.ZERO
  var to_screen := card.get_global_transform_with_canvas()
  if is_zero_approx(to_screen.determinant()): return Vector4.ZERO
  var to_card := to_screen.affine_inverse() * get_global_transform_with_canvas()
  return Vector4(to_card.origin.x, to_card.origin.y, to_card.x.x, to_card.x.y)

func pose(clock: float, nestled: float, left: CanvasItem = null, right: CanvasItem = null, fog_only := false) -> void:
  var phase := fposmod(clock, LOOP) / LOOP
  var is_classic := mode == Mode.CLASSIC
  var is_new_frame := visible and mode == Mode.COMBINED
  var use_toon_hands := is_new_frame and not fog_only
  var is_classic_frame := visible and is_classic
  var use_3d_hands := is_classic_frame and not fog_only

  frame_sheet.visible = is_new_frame
  toon_hand_rect.visible = use_toon_hands
  toon_hands.render_target_update_mode = SubViewport.UPDATE_ALWAYS if use_toon_hands else SubViewport.UPDATE_DISABLED
  sheet.visible = is_classic_frame
  hands.render_target_update_mode = SubViewport.UPDATE_ALWAYS if use_3d_hands else SubViewport.UPDATE_DISABLED

  var left_x := _neighbor(left)
  var right_x := _neighbor(right)

  if is_new_frame:
    frame_mat.set_shader_parameter("cycle", phase)
    frame_mat.set_shader_parameter("freedom", freedom)
    frame_mat.set_shader_parameter("nestled", nestled)
    frame_mat.set_shader_parameter("left_card", left_x)
    frame_mat.set_shader_parameter("right_card", right_x)
    if use_toon_hands:
      toon_hands.pose(clock, freedom, nestled)
      toon_comp_mat.set_shader_parameter("freedom", freedom)
      toon_comp_mat.set_shader_parameter("left_card", left_x)
      toon_comp_mat.set_shader_parameter("right_card", right_x)

  if is_classic_frame:
    sheet.self_modulate.a = 1.
    veil.set_shader_parameter("cycle", phase)
    veil.set_shader_parameter("nestled", nestled)
    veil.set_shader_parameter("left_card", left_x)
    veil.set_shader_parameter("right_card", right_x)
    veil.set_shader_parameter("reaching", use_3d_hands)
    if use_3d_hands:
      hands.pose(clock, nestled)
      veil.set_shader_parameter("roots", hands.roots)

  _apply_chrome_harmony(visible and not is_classic and not fog_only and animate_art)

  if not is_instance_valid(painting): return
  painting.visible = visible and animate_art and not fog_only
  if not painting.visible: return
  var active := paint if is_classic else light
  if painting.material != active:
    painting.material = active
  active.set_shader_parameter("cycle", phase)
  if is_classic:
    paint.set_shader_parameter("nestled", nestled)
    if hands.roots.size() > Hands.LEADING_RIGHT:
      paint.set_shader_parameter("left_wrist", hands.roots[Hands.LEADING_LEFT])
      paint.set_shader_parameter("right_wrist", hands.roots[Hands.LEADING_RIGHT])
