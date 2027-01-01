extends Node2D

const Mist := preload("res://preview/guilty/mist.gdshader")
const Portrait := preload("res://preview/guilty/portrait.gdshader")
const ShadowPlay := preload("res://preview/guilty/shadow_play.gdshader")
const GuiltyFrameShader := preload("res://preview/guilty/guilty_frame.gdshader")
const Ribbons := preload("res://previewCode/guilty/ribbons.gd")
const Redemption := preload("res://previewCode/guilty/redemption.gd")
const ToonHandComposite := preload("res://preview/guilty/toon_hand_composite.gdshader")
const ToonHands := preload("res://previewCode/guilty/toon_hands.gd")
const GripView := preload("res://previewCode/guilty/grip_view.gd")
const SpectralHands := preload("res://previewCode/guilty/spectral_hands.gd")
const Hands := preload("res://previewCode/guilty/hands.gd")

const FIELD_CLASSIC := Vector2(600, 640)
const LOOP := GripView.LOOP
const ROUTE_LENGTH := SpectralHands.ROUTE_LENGTH
enum Mode { COMBINED, LIGHT_ONLY, CLASSIC }
static var _cloud: ImageTexture
static var _sky: ImageTexture
var mode := Mode.COMBINED

var frame_sheet := Ribbons.new()
var frame_mat := ShaderMaterial.new()
var spectral := SpectralHands.new()
var sketch: ToonHands
var toon_hands: GripView = spectral
var toon_hand_rect := TextureRect.new()
var toon_comp_mat := ShaderMaterial.new()

# Load the larger nine-hand comparison only when the user selects it.
var sheet: ColorRect
var hands: Hands
var veil: ShaderMaterial
var paint: ShaderMaterial

var painting: TextureRect
var light := ShaderMaterial.new()
var animate_art := true
var freedom := 0.
var removal := -1.
var redemption := Redemption.new()
var _title: Label
var _outline: Color

# Cached card chrome nodes & original materials for whole-card dawn color harmony
var _banner_nodes: Array[CanvasItem] = []
var _banner_orig_mat: Material
var _banner_mod_mat: ShaderMaterial
var _frame_node: CanvasItem
var _frame_orig_mat: Material
var _frame_mod_mat: ShaderMaterial
var _last_dawn := -1.

func _ready() -> void:
  # The installed cloud has no mip levels. Share one filtered copy
  # between the portrait, the perimeter, the grips and the comparison.
  if not _cloud:
    var noise: Image = load("res://images/vfx/noise_cloud_seamless.png").get_image()
    if noise.is_compressed(): noise.decompress()
    noise.generate_mipmaps()
    _cloud = ImageTexture.create_from_image(noise)
  frame_mat.shader = GuiltyFrameShader
  frame_mat.set_shader_parameter("smoke",_cloud)
  frame_mat.set_shader_parameter("vapour",_cloud)
  frame_sheet.material = frame_mat
  add_child(frame_sheet)

  # Side grips and lower hands share one cropped orthographic viewport.
  add_child(toon_hands)
  spectral.setup(SpectralHands.MODEL)
  toon_hand_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  toon_hand_rect.size = GripView.FIELD.size
  toon_hand_rect.position = GripView.FIELD.position
  toon_hand_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  toon_hand_rect.texture = toon_hands.get_texture()
  toon_comp_mat.shader = ToonHandComposite
  toon_comp_mat.set_shader_parameter("vapour",_cloud)
  var bounds := GripView.FIELD
  toon_comp_mat.set_shader_parameter("field", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
  frame_mat.set_shader_parameter("field",toon_comp_mat.get_shader_parameter("field"))
  frame_mat.set_shader_parameter("silhouettes",toon_hands.get_texture())
  toon_hand_rect.material = toon_comp_mat
  add_child(toon_hand_rect)

func use_sketch(enabled: bool) -> void:
  if enabled == (toon_hands==sketch): return
  if enabled and not sketch:
    sketch = ToonHands.new()
    add_child(sketch)
    sketch.setup(ToonHands.MODEL)
  var previous := toon_hands
  previous.render_target_update_mode = SubViewport.UPDATE_DISABLED
  toon_hands = sketch if enabled else spectral
  toon_hands.wandering = previous.wandering
  toon_hands.painted = previous.painted
  toon_hand_rect.texture = toon_hands.get_texture()
  frame_mat.set_shader_parameter("silhouettes",toon_hand_rect.texture)

func _setup_classic() -> void:
  hands = Hands.new()
  sheet = ColorRect.new()
  veil = ShaderMaterial.new()
  sheet.size = FIELD_CLASSIC
  sheet.position = -0.5 * FIELD_CLASSIC
  sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
  veil.shader = Mist
  veil.set_shader_parameter("cloud", _cloud)
  add_child(hands)
  hands.setup()
  hands.render_target_update_mode = SubViewport.UPDATE_DISABLED
  veil.set_shader_parameter("hands", hands.get_texture())
  sheet.material = veil
  sheet.hide()
  add_child(sheet)
  paint = ShaderMaterial.new()
  paint.shader = Portrait
  paint.set_shader_parameter("cloud",_cloud)
  paint.set_shader_parameter("figures",hands.get_texture())
  paint.set_shader_parameter("freedom",freedom)
  set_painted(toon_hands.painted)

func bind_card(card: Control) -> void:
  bind_portrait(card.get_node("%Portrait"))
  card.get_parent().add_child(redemption)
  redemption.bind(card)
  _title = card.get_node("%TitleLabel")
  _outline = _title.get_theme_color("font_outline_color")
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
  painting.texture = original.texture
  # Sample the painted streams from a soft copy. The foreground fingers
  # and their shadows still use the full-resolution portrait.
  if not _sky:
    var sky := original.texture.get_image()
    if sky.is_compressed(): sky.decompress()
    sky.resize(250,190,Image.INTERPOLATE_TRILINEAR)
    sky.generate_mipmaps()
    _sky = ImageTexture.create_from_image(sky)
  light.shader = ShadowPlay
  light.set_shader_parameter("art",painting.texture)
  light.set_shader_parameter("sky_ink",_sky)
  light.set_shader_parameter("vapour",_cloud)
  painting.material = light
  original.add_child(painting)
  painting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func set_freedom(value: float) -> void:
  freedom = value
  if paint: paint.set_shader_parameter("freedom",value)
  light.set_shader_parameter("freedom", value)

func _restore_chrome() -> void:
  if _last_dawn < 0.: return
  _last_dawn = -1.
  if is_instance_valid(_title):
    _title.add_theme_color_override("font_outline_color",_outline)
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
  if dawn == _last_dawn: return
  _last_dawn = dawn
  _title.add_theme_color_override("font_outline_color",_outline.lerp(Color("522e3a"),dawn))
  if _banner_mod_mat != null:
    _banner_mod_mat.set_shader_parameter("h", lerpf(0.27, 0.47, dawn))
    _banner_mod_mat.set_shader_parameter("s", lerpf(1.10, 0.47, dawn))
    for tr in _banner_nodes:
      if is_instance_valid(tr) and tr.material != _banner_mod_mat:
        tr.material = _banner_mod_mat
  if _frame_mod_mat != null:
    _frame_mod_mat.set_shader_parameter("h", lerpf(0.85, 0.99, dawn))
    _frame_mod_mat.set_shader_parameter("s", lerpf(0.05, 0.08, dawn))
    _frame_mod_mat.set_shader_parameter("v", lerpf(0.50, 0.54, dawn))
    if is_instance_valid(_frame_node) and _frame_node.material != _frame_mod_mat:
      _frame_node.material = _frame_mod_mat

func _exit_tree() -> void:
  _restore_chrome()
  if is_instance_valid(redemption):
    redemption.queue_free()
  if is_instance_valid(painting):
    painting.hide()
    painting.queue_free()

func set_painted(value: bool) -> void:
  toon_hands.painted = value
  if hands:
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
  var release := smoothstep(.035,.61,removal)
  var is_classic := mode == Mode.CLASSIC
  var combined := visible and mode == Mode.COMBINED
  var is_new_frame := combined and removal < Redemption.GONE
  var use_toon_hands := is_new_frame and not fog_only and release < .999
  var drifting: bool = use_toon_hands and toon_hands.wandering
  var is_classic_frame := visible and is_classic
  var use_3d_hands := is_classic_frame and not fog_only

  frame_sheet.visible = is_new_frame
  toon_hand_rect.visible = use_toon_hands
  toon_hands.render_target_update_mode = SubViewport.UPDATE_ONCE if use_toon_hands else SubViewport.UPDATE_DISABLED
  if is_classic_frame and not hands: _setup_classic()
  if hands:
    sheet.visible = is_classic_frame
    hands.render_target_update_mode = SubViewport.UPDATE_ONCE if use_3d_hands else SubViewport.UPDATE_DISABLED

  var left_x := _neighbor(left)
  var right_x := _neighbor(right)
  var strength := smoothstep(.25,1.,freedom) if combined and not fog_only else 0.
  redemption.pose(removal,phase,strength,release,left_x,right_x)

  if is_new_frame:
    var woven: bool = drifting and toon_hands.painted
    if woven != (frame_sheet.get_index() > toon_hand_rect.get_index()):
      move_child(frame_sheet,toon_hand_rect.get_index())
    frame_mat.set_shader_parameter("wandering",woven)
    frame_mat.set_shader_parameter("cycle", phase)
    frame_mat.set_shader_parameter("freedom", freedom)
    frame_mat.set_shader_parameter("release", release)
    frame_mat.set_shader_parameter("nestled", nestled)
    frame_mat.set_shader_parameter("left_card", left_x)
    frame_mat.set_shader_parameter("right_card", right_x)
    if use_toon_hands:
      var hand_clock := clock if toon_hands==spectral else fposmod(clock,LOOP)
      var opacity: Vector4 = toon_hands.pose(hand_clock, freedom, nestled, release)
      toon_comp_mat.set_shader_parameter("illustrated",toon_hands.painted)
      toon_comp_mat.set_shader_parameter("wandering",woven)
      toon_comp_mat.set_shader_parameter("cycle",phase)
      if drifting or toon_hands.painted:
        for mat: ShaderMaterial in [frame_mat, toon_comp_mat]:
          mat.set_shader_parameter("roots",toon_hands.roots)
          mat.set_shader_parameter("wakes",toon_hands.wakes)
          mat.set_shader_parameter("immersion",toon_hands.immersion)
      toon_comp_mat.set_shader_parameter("opacity", opacity)
      toon_comp_mat.set_shader_parameter("scratches",toon_hands.scratches)
      toon_comp_mat.set_shader_parameter("scratch_strength",toon_hands.scratch_strength)
      toon_comp_mat.set_shader_parameter("pads",toon_hands.pads)
      toon_comp_mat.set_shader_parameter("cuffs",toon_hands.cuffs)
      toon_comp_mat.set_shader_parameter("freedom", freedom)
      toon_comp_mat.set_shader_parameter("left_card", left_x)
      toon_comp_mat.set_shader_parameter("right_card", right_x)

  if is_classic_frame:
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
  if not is_classic:
    light.set_shader_parameter("release", release)
    light.set_shader_parameter("wandering",drifting)
    light.set_shader_parameter("pressure",toon_hands.pressure)
  if is_classic:
    paint.set_shader_parameter("nestled", nestled)
    if hands.roots.size() > Hands.LEADING_RIGHT:
      paint.set_shader_parameter("left_wrist", hands.roots[Hands.LEADING_LEFT])
      paint.set_shader_parameter("right_wrist", hands.roots[Hands.LEADING_RIGHT])
