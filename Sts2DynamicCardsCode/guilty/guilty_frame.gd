extends Node2D

const ShadowPlay := preload("res://Sts2DynamicCards/guilty/shadow_play.gdshader")
const GuiltyFrameShader := preload("res://Sts2DynamicCards/guilty/guilty_frame.gdshader")
const Ribbons := preload("res://Sts2DynamicCardsCode/guilty/ribbons.gd")
const Redemption := preload("res://Sts2DynamicCardsCode/guilty/redemption.gd")
const ToonHandComposite := preload("res://Sts2DynamicCards/guilty/toon_hand_composite.gdshader")
const SpectralHands := preload("res://Sts2DynamicCardsCode/guilty/spectral_hands.gd")

# The hands and painted grip share a slower clock. Mist, ribbons and
# the removal effect keep their own timing.
const HAND_RATE := 2. / 3.
const LOOP := SpectralHands.LOOP
const ROUTE_LENGTH := SpectralHands.ROUTE_LENGTH/HAND_RATE
enum Mode { COMBINED, LIGHT_ONLY }
static var _cloud: ImageTexture
static var _sky: ImageTexture
static var _art: Texture2D
var mode := Mode.COMBINED

var frame_sheet: Ribbons
var frame_mat: ShaderMaterial
var spectral: SpectralHands
var toon_hand_rect: TextureRect
var toon_comp_mat: ShaderMaterial
var _card: Control
var _left: CanvasItem
var _right: CanvasItem
var _in_hand := false

var painting: TextureRect
var light := ShaderMaterial.new()
var animate_art := true
var freedom := 0.
var removal := -1.
var waiting := false
var _alpha := -1.
var redemption: Redemption
var _title: Label
var _outline: Color

var _had_outline := false
var _tint: Color
var _chrome: Array[CanvasItem] = []
var _originals: Array[Material] = []
var _tints: Array[ShaderMaterial] = []
var _last_dawn := -1.

static func _ensure_cloud() -> void:
  # The installed cloud has no mip levels. Share one filtered copy
  # between the portrait, the perimeter and the grips.
  if not _cloud:
    var noise: Image = load("res://images/vfx/noise_cloud_seamless.png").get_image()
    if noise.is_compressed(): noise.decompress()
    noise.generate_mipmaps()
    _cloud = ImageTexture.create_from_image(noise)

func _build_frame() -> void:
  frame_sheet = Ribbons.new()
  frame_mat = ShaderMaterial.new()
  toon_hand_rect = TextureRect.new()
  toon_comp_mat = ShaderMaterial.new()
  frame_mat.shader = GuiltyFrameShader
  frame_mat.set_shader_parameter("smoke",_cloud)
  frame_mat.set_shader_parameter("vapour",_cloud)
  frame_sheet.material = frame_mat
  add_child(frame_sheet)

  # Side grips and lower hands share one cropped orthographic viewport.
  spectral.setup()
  toon_hand_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  toon_hand_rect.size = SpectralHands.FIELD.size
  toon_hand_rect.position = SpectralHands.FIELD.position
  toon_hand_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  toon_hand_rect.texture = spectral.get_texture()
  toon_comp_mat.shader = ToonHandComposite
  toon_comp_mat.set_shader_parameter("vapour",_cloud)
  var bounds := SpectralHands.FIELD
  toon_comp_mat.set_shader_parameter("field", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
  frame_mat.set_shader_parameter("field",toon_comp_mat.get_shader_parameter("field"))
  frame_mat.set_shader_parameter("silhouettes",spectral.get_texture())
  toon_hand_rect.material = toon_comp_mat
  add_child(toon_hand_rect)

func _create_hands() -> SpectralHands:
  return SpectralHands.new()

func bind_card(card: Control, artwork := true, frame := true, stage: Node = null) -> void:
  _ensure_cloud()
  _card = card
  animate_art = artwork
  mode = Mode.COMBINED if frame else Mode.LIGHT_ONLY
  # The regular NCard may show an AtlasTexture. The two shaders need
  # portrait-local UVs from the full image, never coordinates in the atlas.
  if artwork:
    if not _art: _art = load("res://images/packed/card_portraits/curse/guilty.png")
    bind_portrait(card.get_node("%Portrait"))
  if frame:
    spectral = _create_hands()
    add_child(spectral)
    reload_chrome()
    if stage:
      _bind_light(stage)

func _bind_light(host: Node) -> void:
  redemption = Redemption.new()
  host.add_child(redemption)
  redemption.bind(_card,_art if animate_art else null)

func reload_chrome() -> void:
  if not spectral: return
  _restore_chrome()
  _title = _card.get_node("%TitleLabel")
  _had_outline = _title.has_theme_color_override("font_outline_color")
  _outline = _title.get_theme_color("font_outline_color")
  if _chrome.is_empty():
    for node_name in ["%TitleBanner", "%PortraitBorder", "%TypePlaque","%Frame"]:
      var item := _card.get_node_or_null(node_name) as CanvasItem
      if item: _chrome.append(item)
    _originals.resize(_chrome.size())
    _tints.resize(_chrome.size())
  # UpdateVisuals can run repeatedly on one view. Reuse any material
  # copies that still match and create them only once dawn is visible.
  for i in _chrome.size():
    if _chrome[i].material != _originals[i]:
      _originals[i] = _chrome[i].material
      _tints[i] = null

func bind_portrait(original: TextureRect) -> void:
  painting = TextureRect.new()
  painting.name = "GuiltyPainting"
  painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
  painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  painting.texture = _art
  painting.stretch_mode = original.stretch_mode
  # Sample the painted streams from a soft copy. The foreground fingers
  # and their shadows still use the full-resolution portrait.
  if not _sky:
    var sky := _art.get_image()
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
  if freedom==value: return
  freedom = value
  if painting: light.set_shader_parameter("freedom", value)

func _restore_chrome() -> void:
  if _last_dawn < 0.: return
  _last_dawn = -1.
  if is_instance_valid(_title) and _title.get_theme_color("font_outline_color").is_equal_approx(_tint):
    if _had_outline: _title.add_theme_color_override("font_outline_color",_outline)
    else: _title.remove_theme_color_override("font_outline_color")
  for i in _chrome.size():
    if _tints[i] and is_instance_valid(_chrome[i]) and _chrome[i].material == _tints[i]:
      _chrome[i].material = _originals[i]

func _apply_chrome_harmony(enabled: bool) -> void:
  if not enabled or freedom<=.08:
    _restore_chrome()
    return
  var dawn := smoothstep(.08,1.,freedom)
  if dawn == _last_dawn: return
  _last_dawn = dawn
  _tint = _outline.lerp(Color("522e3a"),dawn)
  _title.add_theme_color_override("font_outline_color",_tint)
  for i in _chrome.size():
    var item := _chrome[i]
    if not _originals[i] is ShaderMaterial: continue
    if item.material != _originals[i] and item.material != _tints[i]: continue
    if not _tints[i]: _tints[i] = _originals[i].duplicate() as ShaderMaterial
    var border := item.name == &"Frame"
    _tints[i].set_shader_parameter("h",lerpf(.85,.99,dawn) if border else lerpf(.27,.47,dawn))
    _tints[i].set_shader_parameter("s",lerpf(.05,.08,dawn) if border else lerpf(1.1,.47,dawn))
    _tints[i].set_shader_parameter("v",lerpf(.50,.54,dawn) if border else 1.)
    item.material = _tints[i]

func detach() -> void:
  _restore_alpha()
  _restore_chrome()
  if is_instance_valid(painting):
    painting.hide()
    painting.queue_free()
    painting = null
  if is_instance_valid(redemption):
    redemption.release_card()
    redemption.hide()
    redemption = null
  _left = null
  _right = null
  _card = null

func _exit_tree() -> void:
  # Hand holders can reparent a live NCard. Only undo our material
  # overrides here. Pool return and model changes call detach explicitly.
  _restore_alpha()
  _restore_chrome()

func neighbors(in_hand: bool, left: CanvasItem, right: CanvasItem) -> void:
  _in_hand = in_hand
  _left = left
  _right = right

func update(clock: float, delta: float, remaining: int, focused: bool) -> void:
  set_freedom((5.-clampi(remaining,1,5))*.25)
  if spectral: spectral.aim(focused,delta*HAND_RATE)
  var nestled := 0.
  if _in_hand:
    nestled = 1.-smoothstep(.8,1.,_card.get_global_transform().x.length())
  pose(clock,nestled,_left if is_instance_valid(_left) else null,_right if is_instance_valid(_right) else null)

# Only the expiring preview created by RemoveFromDeck is faded out.
# Preserve the original visibility and restore its alpha on pool return.
func _mute() -> void:
  if _alpha<0.: _alpha = _card.modulate.a
  _card.modulate.a = 0.

func _restore_alpha() -> void:
  if _alpha>=0. and is_instance_valid(_card) and _card.modulate.a==0.:
    _card.modulate.a = _alpha
  _alpha = -1.
  waiting = false

func defer_to_map() -> void:
  if not spectral or not animate_art: return
  waiting = true
  _mute()

# Run only on the new map display, never on a hand or deck card.
# The original map opens over .25 s. Keep its input and layout untouched.
func on_map(host: Control) -> Tween:
  if not spectral or not animate_art or _card.get_parent()!=host: return null
  if not redemption: _bind_light(host)
  elif redemption.get_parent()!=host: redemption.reparent(host,false)
  set_freedom(1.)
  _map_pose(0.)
  var scale_at_rest := host.scale
  host.scale = Vector2.ONE*.001
  var animation := host.create_tween()
  animation.tween_interval(.25)
  animation.tween_property(host,"scale",scale_at_rest,.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
  animation.parallel().tween_method(_map_pose,0.,Redemption.END,Redemption.END)
  return animation

func _map_pose(seconds: float) -> void:
  if not is_instance_valid(_card): return
  removal = seconds
  if seconds>=Redemption.GONE: _mute()
  pose(9.5/HAND_RATE+seconds,0.)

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
  var hand_clock := clock*HAND_RATE
  var combined := visible and mode == Mode.COMBINED
  var show_frame := combined and removal < Redemption.GONE
  var show_hands := show_frame and not fog_only and release < .999
  if show_frame and not frame_sheet: _build_frame()
  var drifting := show_hands and spectral.wandering
  if frame_sheet:
    frame_sheet.visible = show_frame
    toon_hand_rect.visible = show_hands
    spectral.render_target_update_mode = SubViewport.UPDATE_ONCE if show_hands else SubViewport.UPDATE_DISABLED

  var left_x := _neighbor(left)
  var right_x := _neighbor(right)
  var strength := smoothstep(.25,1.,freedom) if combined and not fog_only else 0.
  if strength>0. and not redemption: _bind_light(self)
  if redemption:
    redemption.pose(removal,phase,strength,release,left_x,right_x)

  if show_frame:
    var woven: bool = drifting and spectral.painted
    if woven != (frame_sheet.get_index() > toon_hand_rect.get_index()):
      move_child(frame_sheet,toon_hand_rect.get_index())
    frame_mat.set_shader_parameter("wandering",woven)
    frame_mat.set_shader_parameter("cycle", phase)
    frame_mat.set_shader_parameter("freedom", freedom)
    frame_mat.set_shader_parameter("release", release)
    frame_mat.set_shader_parameter("nestled", nestled)
    frame_mat.set_shader_parameter("left_card", left_x)
    frame_mat.set_shader_parameter("right_card", right_x)
    if show_hands:
      var opacity: Vector4 = spectral.pose(hand_clock, freedom, nestled, release)
      toon_comp_mat.set_shader_parameter("illustrated",spectral.painted)
      toon_comp_mat.set_shader_parameter("wandering",woven)
      toon_comp_mat.set_shader_parameter("cycle",phase)
      if drifting or spectral.painted:
        for mat: ShaderMaterial in [frame_mat, toon_comp_mat]:
          mat.set_shader_parameter("roots",spectral.roots)
          mat.set_shader_parameter("wakes",spectral.wakes)
          mat.set_shader_parameter("immersion",spectral.immersion)
      toon_comp_mat.set_shader_parameter("opacity", opacity)
      toon_comp_mat.set_shader_parameter("scratches",spectral.scratches)
      toon_comp_mat.set_shader_parameter("scratch_strength",spectral.scratch_strength)
      toon_comp_mat.set_shader_parameter("pads",spectral.pads)
      toon_comp_mat.set_shader_parameter("cuffs",spectral.cuffs)
      toon_comp_mat.set_shader_parameter("freedom", freedom)
      toon_comp_mat.set_shader_parameter("left_card", left_x)
      toon_comp_mat.set_shader_parameter("right_card", right_x)

  _apply_chrome_harmony(combined and not fog_only)
  if not is_instance_valid(painting): return
  painting.visible = visible and animate_art and not fog_only
  if not painting.visible: return
  light.set_shader_parameter("cycle", phase)
  light.set_shader_parameter("grip_cycle", fposmod(hand_clock,LOOP)/LOOP)
  light.set_shader_parameter("release", release)
  light.set_shader_parameter("wandering",drifting)
  light.set_shader_parameter("pressure",spectral.pressure if spectral else Vector4.ZERO)
