extends Node2D

# Runtime GPU-optimized Silver Mirror effect for Bad Luck:
# - Sharing static ArrayMeshes (LooseGlass, Faults idle/full, GlassMesh) and
#   textures (PortraitCracks, baked PrintGuides mask & CleanPrint+Silvering bg).
# - Eliminating per-card background/mask SubViewports (0 per card) and MSAA on sheet.
# - Freezing the 2D sheet SubViewport once shattered (age >= 0.074).
# - Keeping the 700x720 3D shatter stage SubViewport lazy & suspended while idle.
# - Supporting independent Frame/Art toggles and clean vanilla NCard restoration.

const MirrorCache := preload("res://Sts2DynamicCardsCode/bad_luck/mirror_cache.gd")
const PortraitCracks := preload("res://Sts2DynamicCardsCode/bad_luck/portrait_cracks.gd")
const Faults := preload("res://Sts2DynamicCardsCode/bad_luck/fractures.gd")
const GlassMesh := preload("res://Sts2DynamicCardsCode/bad_luck/glass_mesh.gd")
const LooseGlass := preload("res://Sts2DynamicCardsCode/bad_luck/loose_glass.gd")
const Silver := preload("res://Sts2DynamicCards/bad_luck/silver.gdshader")
const Foreground := preload("res://Sts2DynamicCards/bad_luck/foreground.gdshader")
const Ribbon := preload("res://Sts2DynamicCards/bad_luck/ribbon.gdshader")
const FracturesShader := preload("res://Sts2DynamicCards/bad_luck/fractures.gdshader")
const Falling := preload("res://Sts2DynamicCards/bad_luck/fall.gdshader")
const Fringe := preload("res://Sts2DynamicCards/bad_luck/fringe.gdshader")
const LooseSurface := preload("res://Sts2DynamicCards/bad_luck/loose_glass.gdshader")

const CONTACT := .25
const SPREAD := CONTACT + PortraitCracks.DURATION
const FRACTURED := .27
const RELEASE := .20
const GONE := 1.10
const SHEET := Vector2i(336, 428)
const SCALE := 2.0
const STAGE_SIZE := Vector2i(1400, 1440)
const STRIKE_WAIT := .25
const SPLIT_NORMAL := .20
const SPLIT_FAST := .10
const FLIGHT_SPEED := 1.175
const FLIGHT_ACCEL := 2.25
const FLIGHT_DISTANCE := 1.375
const FLIGHT_ARC := 750.0
const FLIGHT_DURATION := (sqrt(FLIGHT_SPEED * FLIGHT_SPEED + 2.0 * FLIGHT_ACCEL * FLIGHT_DISTANCE) - FLIGHT_SPEED) / FLIGHT_ACCEL
const LIFT_HEIGHT := 316.0

const P_MOTION := &"motion"
const P_SHEET_AGE := &"sheet_age"
const P_LOOK := &"look"
const P_AGE := &"age"
const P_GLEAM := &"gleam"
const P_INERTIA := &"inertia"
const P_PILE_PATH := &"pile_path"
const P_SPLIT := &"split"

const VANILLA_PARTS := [
  "CardContainer/Shadow", "%PortraitCanvasGroup", "%Frame", "%PortraitBorder",
  "%TitleBanner", "%TitleLabel", "%DescriptionLabel", "%TypePlaque",
]
const IMPRINT_PARTS := ["TitleBanner", "TitleLabel", "DescriptionLabel", "TypePlaque"]

enum Mode { IDLE, LIFT, STRIKE, FLY, EXHAUST }

class ExhaustCarrier extends Node2D:
  var released := false
  var owner_frame: Node
  var sheet_vp: SubViewport
  var stage_vp: SubViewport
  var stage_rid: RID
  var falling_sprite: Sprite2D
  var glass_mat: ShaderMaterial
  var chip_layers: Array[MeshInstance2D] = []
  var chip_mats: Array[ShaderMaterial] = []
  var muted_nodes: Array[CanvasItem] = []
  var muted_visible: Array[bool] = []
  var clock := .0
  var fall_clock := RELEASE
  var look := Vector2.ZERO
  var _holder_id := 0

  func mute(item: CanvasItem) -> void:
    if item != null:
      muted_nodes.append(item)
      muted_visible.append(item.visible)
      item.visible = false

  func restore_muted() -> void:
    for i in muted_nodes.size():
      var item := muted_nodes[i]
      if is_instance_valid(item):
        item.visible = muted_visible[i]
    muted_nodes.clear()
    muted_visible.clear()

  # v0.115.0 moves NCardExhaustQuickVfx from CardVfxContainer to combat UI
  # right before freeing NCard. Detect that reparent to adopt falling shards.
  func _enter_tree() -> void:
    var p := get_parent()
    if p == null or p.get_parent() == null:
      return
    var holder_id := p.get_parent().get_instance_id()
    if _holder_id == 0:
      _holder_id = holder_id
    elif holder_id != _holder_id and not released:
      released = true
      if is_instance_valid(owner_frame) and owner_frame.has_method("_handoff_to_carrier"):
        owner_frame.call("_handoff_to_carrier", self)
      set_process(true)

  func _ready() -> void:
    set_process(released)

  func _process(delta: float) -> void:
    if not released:
      return
    clock += delta
    fall_clock += delta
    if fall_clock >= GONE:
      if is_instance_valid(stage_vp):
        stage_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
      if is_instance_valid(sheet_vp):
        sheet_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
      hide()
      queue_free()
      return
    var motion := Vector4(clock, 0.0, 1.0, 0.0)
    if is_instance_valid(stage_vp) and stage_rid.is_valid() and glass_mat != null:
      RenderingServer.viewport_set_update_mode(stage_rid, RenderingServer.VIEWPORT_UPDATE_ONCE)
      glass_mat.set_shader_parameter(P_AGE, fall_clock)
    if is_instance_valid(falling_sprite):
      var a := smoothstep(0.0, 0.074, fall_clock) * (1.0 - smoothstep(0.93, GONE, fall_clock))
      if falling_sprite.self_modulate.a != a:
        falling_sprite.self_modulate.a = a
    var chips_alive := fall_clock < 0.99
    for i in chip_layers.size():
      var layer := chip_layers[i]
      if not is_instance_valid(layer):
        continue
      if layer.visible != chips_alive:
        layer.visible = chips_alive
      if chips_alive:
        var mat := chip_mats[i]
        mat.set_shader_parameter(P_MOTION, motion)
        mat.set_shader_parameter(P_SHEET_AGE, fall_clock)

var show_art := true
var show_frame := true
var active_mode: int = Mode.IDLE

var sheet: SubViewport
var stage: SubViewport
var front: Sprite2D
var surface: ShaderMaterial
var ribbon: ShaderMaterial
var faults: MeshInstance2D
var faults_mat: ShaderMaterial
var falling: Sprite2D
var glass: ShaderMaterial
var shards: MeshInstance3D
var hand: ColorRect
var fingers: ShaderMaterial
var chips: Array[MeshInstance2D] = []
var glass_mesh: ArrayMesh:
  get:
    return GlassMesh.mesh()

var _card: Control
var _host_frame: Node
var _imprint_root: Control
var _imprint_sync_seq := 0
var _vanilla_nodes: Array[CanvasItem] = []
var _vanilla_visible: Array[bool] = []
var _chip_mats: Array[ShaderMaterial] = []
var _sheet_rid: RID
var _stage_rid: RID
var _sheet_frozen := false
var _sheet_freeze_frame := -1
var _sheet_disabled := false
var _stage_disabled := true
var _faults_full := false
var _sheet_last_age := NAN
var _sheet_last_look := Vector2(NAN, NAN)
var _faults_last_age := NAN
var _faults_last_gleam := NAN
var _glass_last_age := NAN
var _glass_last_pile := Vector4(NAN, NAN, NAN, NAN)
var _glass_last_split := NAN
var _chip_last_look := Vector2(NAN, NAN)
var _chip_last_age := NAN
var _chip_last_inertia := Vector2(NAN, NAN)
var _chip_last_pile := Vector4(NAN, NAN, NAN, NAN)
var _chip_last_split := NAN
var _detached := false
var _last_clock := 0.0
var _focus := 0.0
var _look := Vector2.ZERO
var _phase_time := 0.0
var _lift_travel := 0.25
var _strike_wait := STRIKE_WAIT
var _strike_split := SPLIT_NORMAL
var _play_pos := Vector2.ZERO
var _play_scale := 0.8
var _discard_pos := Vector2.ZERO
var _fly_start := Vector2.ZERO
var _fly_end := Vector2.ZERO
var _fly_arc := FLIGHT_ARC
var _fly_duration := FLIGHT_DURATION
var _fly_speed := FLIGHT_SPEED
var _fly_accel := FLIGHT_ACCEL
var _fly_time := 0.0
var _exhaust_anticipation := 0.4
var _exhaust_carrier: ExhaustCarrier
var _current_fall := -1.0

# Lightweight 2-spring vertical inertia (light & heavy chip mass) for hover/movement.
var _has_prev_y := false
var _prev_y := 0.0
var _spring_pos := Vector2.ZERO
var _spring_vel := Vector2.ZERO

func _make_viewport(parent: Node, dimensions: Vector2i) -> SubViewport:
  var view := SubViewport.new()
  view.size = dimensions
  view.disable_3d = true
  view.transparent_bg = true
  view.gui_disable_input = true
  view.render_target_update_mode = SubViewport.UPDATE_ONCE
  parent.add_child(view)
  return view

func _make_rect(parent: Node, dimensions: Vector2, material: ShaderMaterial) -> ColorRect:
  var rect := ColorRect.new()
  rect.size = dimensions
  rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rect.material = material
  parent.add_child(rect)
  return rect

func bind(card: Control, artwork := true, frame := true) -> void:
  _card = card
  _host_frame = get_parent()
  _detached = false
  show_art = artwork
  show_frame = frame
  if not show_art and not show_frame:
    visible = false
    return

  MirrorCache.ensure(self)
  var art := MirrorCache.art()
  var room := MirrorCache.room()
  var mask := MirrorCache.mask()
  var bg := MirrorCache.background()

  if show_art:
    sheet = _make_viewport(self, Vector2i(Vector2(SHEET) * SCALE))
    _sheet_rid = sheet.get_viewport_rid()
    _sheet_disabled = false
    _sheet_frozen = false
    _sheet_freeze_frame = -1

    var print_face := Control.new()
    print_face.position = Vector2(sheet.size) * 0.5
    print_face.scale = Vector2.ONE * SCALE
    print_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sheet.add_child(print_face)

    surface = ShaderMaterial.new()
    surface.shader = Silver
    surface.set_shader_parameter("painting", art)
    surface.set_shader_parameter("guides", mask)
    surface.set_shader_parameter("portrait", bg)
    surface.set_shader_parameter("paths", PortraitCracks.texture())
    surface.set_shader_parameter("duration", PortraitCracks.DURATION)
    surface.set_shader_parameter("room", room)
    _make_rect(print_face, Vector2(300, 422), surface).position = Vector2(-150, -211)

    fingers = ShaderMaterial.new()
    fingers.shader = Foreground
    fingers.set_shader_parameter("painting", art)
    fingers.set_shader_parameter("guides", mask)

    # Dedicated inscription container kept beneath fractures so cracks draw over text.
    _imprint_root = Control.new()
    _imprint_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    print_face.add_child(_imprint_root)

    # Shared static GPU fracture mesh (idle subset while uncracked; full mesh during cracks).
    faults_mat = ShaderMaterial.new()
    faults_mat.shader = FracturesShader
    faults_mat.set_shader_parameter(P_AGE, -1.0)
    faults_mat.set_shader_parameter(P_GLEAM, 0.5)
    faults = MeshInstance2D.new()
    faults.mesh = Faults.idle_mesh()
    _faults_full = false
    faults.material = faults_mat
    print_face.add_child(faults)

    # Record original vanilla visibility before hiding so detach() restores cleanly.
    if _card != null:
      for path in VANILLA_PARTS:
        var node := _card.get_node_or_null(path) as CanvasItem
        if node != null:
          _vanilla_nodes.append(node)
          _vanilla_visible.append(node.visible)
          node.visible = false
    sync_imprint()

  var chip_surface: Texture2D = sheet.get_texture() if show_art else bg
  var shared_chips := LooseGlass.mesh() if show_frame else null

  if show_frame:
    var rear := _add_chips(shared_chips, chip_surface, room, true)
    if not show_art:
      # In Frame-only mode there is no opaque mirror front to occlude rear chips.
      rear.z_index = -1

  if show_art:
    front = Sprite2D.new()
    front.texture = sheet.get_texture()
    front.scale = Vector2.ONE / SCALE
    add_child(front)
    # Tightened to exact integer sub-rect (95..250) x (42..190) matching foreground.gdshader.
    hand = _make_rect(self, Vector2(155.0, 148.0), fingers)
    hand.position = Vector2(-30.0, -126.0)

  if show_frame:
    _add_chips(shared_chips, chip_surface, room, false)

  _apply_visuals(0.0, 0.0, Vector2.ZERO, -1.0, NAN, Vector4.ZERO, 0.0, Vector2.ZERO)

func _add_chips(mesh: ArrayMesh, surf: Texture2D, room: Texture2D, rear: bool) -> MeshInstance2D:
  var layer := MeshInstance2D.new()
  layer.mesh = mesh
  var mat := ShaderMaterial.new()
  mat.shader = LooseSurface
  mat.set_shader_parameter("surface", surf)
  mat.set_shader_parameter("room", room)
  mat.set_shader_parameter("rear", rear)
  layer.material = mat
  chips.append(layer)
  _chip_mats.append(mat)
  add_child(layer)
  return layer

func _on_shared_cache_baked(mask_tex: Texture2D, bg_tex: Texture2D) -> void:
  if _detached:
    return
  _sheet_frozen = false
  _sheet_freeze_frame = -1
  if surface != null:
    surface.set_shader_parameter("guides", mask_tex)
    surface.set_shader_parameter("portrait", bg_tex)
  if fingers != null:
    fingers.set_shader_parameter("guides", mask_tex)
  if not show_art:
    for mat in _chip_mats:
      if mat != null:
        mat.set_shader_parameter("surface", bg_tex)

func _ensure_stage() -> void:
  if not show_art or not is_instance_valid(sheet) or is_instance_valid(stage):
    return
  stage = SubViewport.new()
  stage.size = STAGE_SIZE
  stage.transparent_bg = true
  stage.own_world_3d = true
  stage.gui_disable_input = true
  stage.msaa_3d = Viewport.MSAA_2X
  stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
  add_child(stage)
  _stage_rid = stage.get_viewport_rid()
  _stage_disabled = true
  _glass_last_age = NAN
  _glass_last_pile = Vector4(NAN, NAN, NAN, NAN)
  _glass_last_split = NAN

  var lens := Camera3D.new()
  lens.position.z = 770.0
  lens.fov = rad_to_deg(2.0 * atan(360.0 / lens.position.z))
  lens.far = 1250.0
  stage.add_child(lens)

  shards = MeshInstance3D.new()
  shards.mesh = GlassMesh.mesh()
  glass = ShaderMaterial.new()
  glass.shader = Falling
  glass.set_shader_parameter("face", sheet.get_texture())
  glass.set_shader_parameter("room", MirrorCache.room())
  shards.material_override = glass
  shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  stage.add_child(shards)

  falling = Sprite2D.new()
  falling.texture = stage.get_texture()
  var fade := ShaderMaterial.new()
  fade.shader = Fringe
  falling.material = fade
  falling.scale = Vector2(0.5, 0.5)
  falling.hide()
  add_child(falling)
  # Keep falling shards between front mirror and foreground hand/front chips.
  if is_instance_valid(hand):
    move_child(falling, hand.get_index())

func _release_stage() -> void:
  if is_instance_valid(stage):
    stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
    stage.queue_free()
  if is_instance_valid(falling):
    falling.hide()
    falling.queue_free()
  stage = null
  _stage_rid = RID()
  _stage_disabled = true
  falling = null
  shards = null
  glass = null

func _request_sheet_redraw() -> void:
  if not show_art or not is_instance_valid(sheet):
    return
  _sheet_frozen = false
  _sheet_freeze_frame = -1
  _sheet_disabled = false
  sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
  if _sheet_rid.is_valid():
    RenderingServer.viewport_set_update_mode(_sheet_rid, RenderingServer.VIEWPORT_UPDATE_ONCE)

func sync_imprint() -> void:
  if _detached or not show_art or not is_instance_valid(_imprint_root) or not is_instance_valid(_card):
    return
  _rebuild_imprint()
  # Increment seq on every call so a later sync_imprint() after
  # MegaRichTextLabel.SetTextAutoSize()'s CallDeferred("AdjustFontSize")
  # supersedes any earlier deferred rebuild from bind().
  _imprint_sync_seq += 1
  _sync_imprint_deferred.call_deferred(_imprint_sync_seq)

func _sync_imprint_deferred(seq: int) -> void:
  if seq != _imprint_sync_seq:
    return
  if _detached or not show_art or not is_instance_valid(_imprint_root) or not is_instance_valid(_card):
    return
  _rebuild_imprint()

func _rebuild_imprint() -> void:
  for child in _imprint_root.get_children():
    _imprint_root.remove_child(child)
    child.queue_free()
  ribbon = null
  for part in IMPRINT_PARTS:
    var orig := _card.get_node_or_null("%" + part) as Control
    if orig == null:
      continue
    var imprint := orig.duplicate(0) as Control
    imprint.visible = true
    imprint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _imprint_root.add_child(imprint)
    if part == "TitleBanner":
      ribbon = ShaderMaterial.new()
      ribbon.shader = Ribbon
      ribbon.set_shader_parameter(P_LOOK, _look)
      imprint.material = ribbon
    elif part == "TitleLabel":
      imprint.add_theme_color_override("font_outline_color", Color("251e42"))
      imprint.add_theme_constant_override("outline_size", 5)
    elif part == "TypePlaque":
      imprint.self_modulate = Color("cfdaed")
    elif part == "DescriptionLabel" and imprint is RichTextLabel and orig is RichTextLabel:
      var dst := imprint as RichTextLabel
      var src := orig as RichTextLabel
      for key in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size", "mono_font_size"]:
        if src.has_theme_font_size_override(key):
          dst.add_theme_font_size_override(key, src.get_theme_font_size(key))
      dst.parse_bbcode(src.text)
  _request_sheet_redraw()

func on_card_reloaded() -> void:
  if _detached:
    return
  if show_art:
    for node in _vanilla_nodes:
      if is_instance_valid(node):
        node.visible = false
    sync_imprint()

func begin_fly(start_pos: Vector2, end_pos: Vector2, arc_dir: float,
    duration: float, speed: float, accel: float) -> bool:
  if _detached or (active_mode != Mode.STRIKE and active_mode != Mode.LIFT) or arc_dir <= 1.0:
    return false
  _cancel_exhaust()
  active_mode = Mode.FLY
  _fly_start = start_pos
  _fly_end = end_pos
  _fly_arc = arc_dir
  _fly_duration = maxf(0.05, duration)
  _fly_speed = maxf(0.01, speed)
  _fly_accel = accel
  _fly_time = 0.0
  _play_pos = start_pos
  _play_scale = _card_scale(_play_scale)
  visible = true
  _ensure_stage()
  _enter_top_level_flight(start_pos)
  _apply_visuals(_last_clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
    RELEASE + 0.18, _flight_pile_path(0.0), 1.0, Vector2.ZERO)
  return true

func _restore_vanilla() -> void:
  for i in _vanilla_nodes.size():
    var node := _vanilla_nodes[i]
    if is_instance_valid(node):
      node.visible = _vanilla_visible[i]
  _vanilla_nodes.clear()
  _vanilla_visible.clear()

func _cancel_exhaust() -> void:
  if is_instance_valid(_exhaust_carrier) and not _exhaust_carrier.released:
    _exhaust_carrier.restore_muted()
    _exhaust_carrier.hide()
    _exhaust_carrier.queue_free()
  _exhaust_carrier = null

func lift(travel := 0.25) -> void:
  if _detached:
    return
  _cancel_exhaust()
  _reset_top_level()
  _release_stage()
  _sheet_frozen = false
  _sheet_freeze_frame = -1
  active_mode = Mode.LIFT
  _phase_time = 0.0
  _lift_travel = maxf(0.01, travel)
  visible = true

func strike(fast := false, instant := false) -> void:
  if _detached:
    return
  _cancel_exhaust()
  _sheet_frozen = false
  _sheet_freeze_frame = -1
  active_mode = Mode.STRIKE
  _phase_time = 0.0
  _strike_wait = 0.0 if instant else STRIKE_WAIT
  _strike_split = 0.0 if instant else (SPLIT_FAST if fast else SPLIT_NORMAL)
  if is_instance_valid(_card):
    _play_pos = _card.global_position
    _play_scale = _card_scale(0.8)
  else:
    _play_pos = global_position
    _play_scale = 0.8
  var vp_size := get_viewport_rect().size if is_inside_tree() else Vector2(1920.0, 1080.0)
  _discard_pos = vp_size - Vector2(54.0, 55.0)
  visible = true
  if instant:
    _ensure_stage()
    _enter_top_level_flight(_play_pos)
    _apply_visuals(_last_clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
      RELEASE, _pile_path_at(0.0), 1.0, Vector2.ZERO)

func begin_exhaust(vfx: Control, shortened := false) -> void:
  if _detached or vfx == null:
    return
  if is_instance_valid(_exhaust_carrier):
    return
  _reset_top_level()
  _sheet_frozen = false
  _sheet_freeze_frame = -1
  active_mode = Mode.EXHAUST
  _phase_time = 0.0
  var raw = vfx.get("_anticipationDuration")
  var duration := float(raw) if (raw is float or raw is int) and float(raw) > 0.0 else 0.4
  _exhaust_anticipation = 0.0 if shortened else duration
  visible = true

  var carrier := ExhaustCarrier.new()
  carrier.owner_frame = self
  if show_art:
    carrier.mute(vfx.get_node_or_null("card_mask") as CanvasItem)
    carrier.mute(vfx.get_node_or_null("vfx_particles") as CanvasItem)
    _ensure_stage()
  _exhaust_carrier = carrier
  vfx.add_child(carrier)
  if shortened:
    _apply_visuals(_last_clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
      RELEASE, Vector4.ZERO, 0.0, Vector2.ZERO)

func _handoff_to_carrier(carrier: ExhaustCarrier) -> void:
  carrier.clock = _last_clock
  carrier.look = _look
  carrier.fall_clock = maxf(RELEASE, _current_fall)
  if show_art:
    _ensure_stage()
    if is_instance_valid(sheet):
      sheet.reparent(carrier, false)
      # Render the final cracked face once after reparenting (crucial in Instant
      # mode where vfx reparents on the same frame before sheet has rendered).
      sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
      if sheet.is_inside_tree():
        RenderingServer.viewport_set_update_mode(sheet.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ONCE)
      carrier.sheet_vp = sheet
      sheet = null
      _sheet_rid = RID()
    if is_instance_valid(stage):
      stage.reparent(carrier, false)
      stage.render_target_update_mode = SubViewport.UPDATE_ONCE
      carrier.stage_vp = stage
      carrier.stage_rid = stage.get_viewport_rid()
      carrier.glass_mat = glass
      if glass != null:
        glass.set_shader_parameter(P_PILE_PATH, Vector4.ZERO)
        glass.set_shader_parameter(P_SPLIT, 0.0)
      stage = null
      _stage_rid = RID()
      glass = null
      shards = null
    if is_instance_valid(falling):
      falling.reparent(carrier, false)
      falling.show()
      carrier.falling_sprite = falling
      falling = null
    if is_instance_valid(front):
      front.hide()
    if is_instance_valid(hand):
      hand.hide()
  if show_frame:
    for i in chips.size():
      var layer := chips[i]
      if is_instance_valid(layer):
        layer.z_index = 0
        layer.reparent(carrier, false)
        var mat := _chip_mats[i]
        mat.set_shader_parameter(P_LOOK, carrier.look)
        mat.set_shader_parameter(P_INERTIA, Vector2.ZERO)
        mat.set_shader_parameter(P_PILE_PATH, Vector4.ZERO)
        mat.set_shader_parameter(P_SPLIT, 0.0)
        carrier.chip_layers.append(layer)
        carrier.chip_mats.append(mat)
    chips.clear()
    _chip_mats.clear()
  visible = false

func returned() -> void:
  if _detached:
    return
  _cancel_exhaust()
  _reset_top_level()
  _release_stage()
  _sheet_frozen = false
  _sheet_freeze_frame = -1
  active_mode = Mode.IDLE
  _phase_time = 0.0
  _current_fall = -1.0
  _focus = 0.0
  _spring_pos = Vector2.ZERO
  _spring_vel = Vector2.ZERO
  _has_prev_y = false
  visible = show_art or show_frame
  if is_instance_valid(front):
    front.visible = true
  if is_instance_valid(hand):
    hand.visible = true
  for layer in chips:
    if is_instance_valid(layer):
      layer.visible = true
  _apply_visuals(_last_clock, 0.0, _look, -1.0, NAN, Vector4.ZERO, 0.0, Vector2.ZERO)

func detach() -> void:
  if _detached:
    return
  _detached = true
  _cancel_exhaust()
  _reset_top_level()
  _release_stage()
  if is_instance_valid(sheet):
    sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
    sheet.queue_free()
    sheet = null
    _sheet_rid = RID()
  _restore_vanilla()
  if get_parent() != _host_frame:
    queue_free()
  _card = null
  hide()

func _notification(what: int) -> void:
  if what == NOTIFICATION_PREDELETE and not _detached:
    _restore_vanilla()

func _enter_top_level_flight(anchor: Vector2) -> void:
  # %OverlayContainer is a descendant of NCard.Body (%CardContainer), which
  # NCardFlyVfx darkens (White -> Black) and shrinks (1.0 -> 0.1). Reparent
  # directly under _card (whose Modulate stays White) and enable top_level so
  # global_transform is in exact viewport canvas coordinates with zero rotation
  # and zero double-transform (never use canvas_item_set_parent with top_level).
  if is_instance_valid(_card) and get_parent() != _card:
    reparent(_card, false)
  if not top_level:
    top_level = true
    modulate = Color.WHITE
  global_transform = Transform2D(0.0, Vector2.ONE * _play_scale, 0.0, anchor)

func _reset_top_level() -> void:
  if top_level:
    top_level = false
    transform = Transform2D.IDENTITY
    modulate = Color.WHITE
  if is_instance_valid(_host_frame) and get_parent() != _host_frame:
    reparent(_host_frame, false)

func _pile_path_at(u: float) -> Vector4:
  if u >= 1.0:
    return Vector4.ZERO
  var delta := (_discard_pos - _play_pos) / _play_scale
  return Vector4(delta.x, delta.y, 2.0 * FLIGHT_ARC / _play_scale, u)

func _flight_pile_path(u: float) -> Vector4:
  if u >= 1.0:
    return Vector4.ZERO
  var delta := (_fly_end - _fly_start) / _play_scale
  return Vector4(delta.x, delta.y, 2.0 * _fly_arc / _play_scale, u)

func _card_scale(fallback := 1.0) -> float:
  if is_instance_valid(_card):
    var s := _card.get_global_transform().x.length()
    if s > 0.05:
      return s
  return fallback

func _step_inertia(delta: float) -> Vector2:
  var cur_y := _card.global_position.y if is_instance_valid(_card) else global_position.y
  if _has_prev_y and delta > 0.0:
    var dy := cur_y - _prev_y
    if absf(dy) < 350.0 and absf(dy) > 0.01:
      # Card rising (dy < 0) gives positive downward chip lag.
      var impulse := -dy / _card_scale(1.0)
      _spring_pos.x += impulse * 0.123
      _spring_pos.y += impulse * 0.197
  _prev_y = cur_y
  _has_prev_y = true
  if _spring_pos == Vector2.ZERO and _spring_vel == Vector2.ZERO:
    return Vector2.ZERO
  var dt := minf(delta, 0.05)
  if dt > 0.0:
    # Light (omega=13.3, damping=0.615) and heavy (omega=10.1, damping=0.535).
    var acc_l := -176.89 * _spring_pos.x - 16.359 * _spring_vel.x
    var acc_h := -102.01 * _spring_pos.y - 10.807 * _spring_vel.y
    _spring_vel.x += acc_l * dt
    _spring_vel.y += acc_h * dt
    _spring_pos += _spring_vel * dt
    if _spring_pos.length_squared() < 0.0004 and _spring_vel.length_squared() < 0.0004:
      _spring_pos = Vector2.ZERO
      _spring_vel = Vector2.ZERO
  return _spring_pos

static func _recoil(t: float, duration: float, height: float) -> Vector2:
  var speed := 1.0 - smoothstep(0.10, 0.25, duration)
  var light := _spring_closed(t, duration, 13.3 + 4.65 * speed, 0.615, 0.123 - 0.019 * speed)
  var heavy := _spring_closed(t, duration, 10.1 + 4.65 * speed, 0.535, 0.197 - 0.019 * speed)
  return Vector2(light, heavy) * height

static func _spring_closed(t: float, duration: float, omega: float, damping: float, gain: float) -> float:
  var d := omega * damping
  var b := omega * sqrt(1.0 - damping * damping)
  var c := gain * 6.0 / (omega * omega * duration * duration)
  var x0 := c * (1.0 + 2.0 * d / (omega * omega * duration))
  var v0 := (gain * 3.0 / duration - c / duration + d * x0) / b
  var s := minf(t, duration)
  var decay := exp(-d * s)
  var cx := cos(b * s)
  var sx := sin(b * s)
  var x := decay * (x0 * cx + v0 * sx) - x0 + c * s / duration
  if t <= duration:
    return x
  var v := decay * ((v0 * b - d * x0) * cx - (x0 * b + d * v0) * sx) + c / duration
  var r := t - duration
  return exp(-d * r) * (x * cos(b * r) + (v + d * x) / b * sin(b * r))

func update(clock: float, delta: float, hovered: bool, mouse_pos: Vector2) -> void:
  if _detached or (not show_art and not show_frame):
    return
  if is_instance_valid(_exhaust_carrier) and _exhaust_carrier.released:
    return
  _last_clock = clock

  # Compute local look vector from viewport mouse position.
  var target_look := Vector2.ZERO
  if active_mode == Mode.IDLE:
    var xform := get_global_transform_with_canvas()
    if absf(xform.determinant()) >= 0.0001:
      var local_mouse := xform.affine_inverse() * mouse_pos
      var pointer := local_mouse / Vector2(150.0, 211.0)
      var dist := maxf(absf(pointer.x), absf(pointer.y))
      var falloff := 1.0 if hovered else (1.0 - smoothstep(1.0, 1.55, dist))
      if falloff > 0.001:
        target_look = pointer.limit_length() * falloff
  if _look != target_look:
    _look = _look.lerp(target_look, 1.0 - exp(-delta * 9.0))
    if _look.distance_squared_to(target_look) < 1e-8:
      _look = target_look

  match active_mode:
    Mode.IDLE:
      _focus = move_toward(_focus, 1.0 if hovered else 0.0, delta * 1.33)
      var inertia := _step_inertia(delta) if show_frame else Vector2.ZERO
      _apply_visuals(clock, smoothstep(0.0, 1.0, _focus), _look, -1.0, NAN, Vector4.ZERO, 0.0, inertia)

    Mode.LIFT:
      _phase_time += delta
      var lift_frac := clampf(_phase_time / _lift_travel, 0.0, 1.0)
      var print_clock := CONTACT * lift_frac
      var sc := _card_scale(0.8)
      var inertia := _recoil(_phase_time, _lift_travel, LIFT_HEIGHT) / maxf(sc, 0.2) if show_frame else Vector2.ZERO
      var focus_val := smoothstep(0.0, 1.0, _focus) * (1.0 - lift_frac)
      _apply_visuals(clock, focus_val, _look, print_clock, NAN, Vector4.ZERO, 0.0, inertia)

    Mode.STRIKE:
      _phase_time += delta
      var wait := _strike_wait
      if _phase_time < wait:
        var frac := clampf(_phase_time / maxf(wait, 0.001), 0.0, 1.0)
        var print_clock := CONTACT + frac * (PortraitCracks.DURATION + FRACTURED)
        var pre_fall := minf(0.035, print_clock - SPREAD)
        if _phase_time >= wait - 0.05:
          _ensure_stage()
        var settle := 1.0 - smoothstep(maxf(0.0, wait - 0.12), wait, _phase_time)
        var inertia := _recoil(_lift_travel + _phase_time, _lift_travel, LIFT_HEIGHT) * settle / maxf(_play_scale, 0.2) if show_frame else Vector2.ZERO
        _apply_visuals(clock, 0.0, _look, print_clock, pre_fall, Vector4.ZERO, 0.0, inertia)
      else:
        _ensure_stage()
        var split_t := _phase_time - wait
        var split_val := 1.0 if _strike_split <= 0.0 else clampf(split_t / _strike_split, 0.0, 1.0)
        var fall_clock := lerpf(RELEASE, RELEASE + 0.18, split_val)
        var pile_path := _pile_path_at(0.0)
        # Hold shards poised at _card.global_position until NCardFlyVfx._Ready
        # triggers begin_fly(); never fly off early while damage resolves.
        var anchor := _card.global_position if is_instance_valid(_card) else _play_pos
        _enter_top_level_flight(anchor)
        _apply_visuals(clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
          fall_clock, pile_path, split_val, Vector2.ZERO)

    Mode.FLY:
      _fly_time += _fly_speed * delta
      _fly_speed += _fly_accel * delta
      var u := clampf(_fly_time / _fly_duration, 0.0, 1.0)
      var fall_clock := lerpf(RELEASE + 0.18, GONE, u)
      var pile_path := _flight_pile_path(u)
      if u < 1.0:
        var anchor := _fly_start.lerp(_fly_end, u) + Vector2(0.0, -2.0 * _fly_arc * u * (1.0 - u))
        _enter_top_level_flight(anchor)
      else:
        _reset_top_level()
        _release_stage()
      _apply_visuals(clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
        fall_clock, pile_path, 1.0, Vector2.ZERO)

    Mode.EXHAUST:
      _phase_time += delta
      var ant := _exhaust_anticipation
      if _phase_time < ant:
        var frac := clampf(_phase_time / maxf(ant, 0.001), 0.0, 1.0)
        var print_clock := lerpf(0.0, CONTACT + PortraitCracks.DURATION + FRACTURED, frac)
        var pre_fall := minf(0.035, print_clock - SPREAD)
        _apply_visuals(clock, 0.0, _look, print_clock, pre_fall, Vector4.ZERO, 0.0, Vector2.ZERO)
      else:
        _ensure_stage()
        var fall_clock := RELEASE + (_phase_time - ant)
        if fall_clock >= GONE:
          _release_stage()
        _apply_visuals(clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
          fall_clock, Vector4.ZERO, 0.0, Vector2.ZERO)

func _apply_visuals(time: float, focus_val: float, look_vec: Vector2, elapsed: float,
    fall_clock: float, pile_path: Vector4, split_val: float, inertia: Vector2) -> void:
  var touch_age := elapsed - CONTACT
  var crack_age := elapsed - SPREAD
  var age := crack_age if is_nan(fall_clock) else fall_clock
  _current_fall = age
  var carried := pile_path.z > 0.0
  var active := age < GONE
  if visible != active:
    visible = active

  if not active:
    if is_instance_valid(sheet) and not _sheet_disabled:
      sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
      _sheet_disabled = true
    if is_instance_valid(stage) and not _stage_disabled:
      stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
      _stage_disabled = true
    if is_instance_valid(hand) and hand.visible:
      hand.hide()
    if is_instance_valid(falling) and falling.visible:
      falling.hide()
    for layer in chips:
      if is_instance_valid(layer) and layer.visible:
        layer.hide()
    return

  # Zero velocity at the tap; wrist eases back with a small damped overshoot.
  var reach: float
  if touch_age <= -CONTACT:
    reach = 0.7 * focus_val
  else:
    reach = lerpf(0.7 * focus_val, 1.0, smoothstep(-CONTACT, 0.0, touch_age))
    var retreat := maxf(0.0, touch_age - 0.016)
    if retreat > 0.0:
      reach *= exp(-12.0 * retreat) * (cos(9.0 * retreat) + 4.0 / 3.0 * sin(9.0 * retreat))
  var motion := Vector4(time, reach, touch_age, focus_val)

  if show_art and is_instance_valid(sheet):
    var show_front := age < 0.074
    if is_instance_valid(front) and front.visible != show_front:
      front.visible = show_front

    # Render sheet while intact, plus at most one final cracked frame once shattered.
    var render_sheet := show_front or not _sheet_frozen
    if render_sheet:
      if show_front:
        _sheet_frozen = false
        _sheet_freeze_frame = -1
      else:
        _sheet_frozen = true
        _sheet_freeze_frame = Engine.get_process_frames()
      if _sheet_disabled:
        sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
        _sheet_disabled = false
      if _sheet_rid.is_valid():
        RenderingServer.viewport_set_update_mode(_sheet_rid, RenderingServer.VIEWPORT_UPDATE_ONCE)
      surface.set_shader_parameter(P_MOTION, motion)
      if _sheet_last_age != age:
        _sheet_last_age = age
        surface.set_shader_parameter(P_SHEET_AGE, age)
      if _sheet_last_look != look_vec:
        _sheet_last_look = look_vec
        surface.set_shader_parameter(P_LOOK, look_vec)
        if ribbon != null:
          ribbon.set_shader_parameter(P_LOOK, look_vec)
      if faults_mat != null:
        var need_full := crack_age > 0.0
        if need_full != _faults_full:
          _faults_full = need_full
          faults.mesh = Faults.mesh() if need_full else Faults.idle_mesh()
        if _faults_last_age != crack_age:
          _faults_last_age = crack_age
          faults_mat.set_shader_parameter(P_AGE, crack_age)
        var gleam := 0.5 + 0.5 * look_vec.x
        if _faults_last_gleam != gleam:
          _faults_last_gleam = gleam
          faults_mat.set_shader_parameter(P_GLEAM, gleam)
    elif not _sheet_disabled and Engine.get_process_frames() != _sheet_freeze_frame:
      sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
      _sheet_disabled = true

    if is_instance_valid(hand):
      var show_hand := touch_age < 0.424
      if hand.visible != show_hand:
        hand.visible = show_hand
      if show_hand:
        fingers.set_shader_parameter(P_MOTION, motion)

    if is_instance_valid(stage) and is_instance_valid(falling) and glass != null:
      if age >= -0.05:
        if _stage_disabled:
          stage.render_target_update_mode = SubViewport.UPDATE_ONCE
          _stage_disabled = false
        if _stage_rid.is_valid():
          RenderingServer.viewport_set_update_mode(_stage_rid, RenderingServer.VIEWPORT_UPDATE_ONCE)
      elif not _stage_disabled:
        stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
        _stage_disabled = true
      var show_falling := age >= 0.0
      if falling.visible != show_falling:
        falling.visible = show_falling
      if show_falling:
        var fa := 1.0 if carried else smoothstep(0.0, 0.074, age) * (1.0 - smoothstep(0.93, GONE, age))
        if falling.self_modulate.a != fa:
          falling.self_modulate.a = fa
      if _glass_last_age != age:
        _glass_last_age = age
        glass.set_shader_parameter(P_AGE, age)
      if _glass_last_pile != pile_path:
        _glass_last_pile = pile_path
        glass.set_shader_parameter(P_PILE_PATH, pile_path)
      if _glass_last_split != split_val:
        _glass_last_split = split_val
        glass.set_shader_parameter(P_SPLIT, split_val)

  if show_frame and not chips.is_empty():
    var show_chips := carried or age < 0.99
    if show_chips:
      var look_dirty := _chip_last_look != look_vec
      var age_dirty := _chip_last_age != age
      var inertia_dirty := _chip_last_inertia != inertia
      var pile_dirty := _chip_last_pile != pile_path
      var split_dirty := _chip_last_split != split_val
      if look_dirty:
        _chip_last_look = look_vec
      if age_dirty:
        _chip_last_age = age
      if inertia_dirty:
        _chip_last_inertia = inertia
      if pile_dirty:
        _chip_last_pile = pile_path
      if split_dirty:
        _chip_last_split = split_val
      for i in chips.size():
        var layer := chips[i]
        if not is_instance_valid(layer):
          continue
        if not layer.visible:
          layer.visible = true
        var mat := _chip_mats[i]
        mat.set_shader_parameter(P_MOTION, motion)
        if look_dirty:
          mat.set_shader_parameter(P_LOOK, look_vec)
        if age_dirty:
          mat.set_shader_parameter(P_SHEET_AGE, age)
        if inertia_dirty:
          mat.set_shader_parameter(P_INERTIA, inertia)
        if pile_dirty:
          mat.set_shader_parameter(P_PILE_PATH, pile_path)
        if split_dirty:
          mat.set_shader_parameter(P_SPLIT, split_val)
    else:
      for layer in chips:
        if is_instance_valid(layer) and layer.visible:
          layer.visible = false
