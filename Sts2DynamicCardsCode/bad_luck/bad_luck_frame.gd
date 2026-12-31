extends Node2D

# Runtime GPU-optimized Silver Mirror effect for Bad Luck:
# - Sharing static ArrayMeshes (LooseGlass, Faults, GlassMesh) and textures
#   (PortraitCracks, baked PrintGuides mask & CleanPrint+Silvering background).
# - Eliminating per-card background/mask SubViewports (0 per card).
# - Replacing per-frame CPU draw_line() in fractures with a shared GPU ArrayMesh.
# - Keeping the 1400x1440 3D shatter stage SubViewport lazy & suspended while idle.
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
const SCALE := 2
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

const VANILLA_PARTS := [
  "CardContainer/Shadow", "%PortraitCanvasGroup", "%Frame", "%PortraitBorder",
  "%TitleBanner", "%TitleLabel", "%DescriptionLabel", "%TypePlaque",
]
const IMPRINT_PARTS := ["TitleBanner", "TitleLabel", "DescriptionLabel", "TypePlaque"]

enum Mode { IDLE, LIFT, STRIKE, EXHAUST }

class ExhaustCarrier extends Node2D:
  var released := false
  var owner_frame: Node
  var sheet_vp: SubViewport
  var stage_vp: SubViewport
  var falling_sprite: Sprite2D
  var glass_mat: ShaderMaterial
  var chip_layers: Array[MeshInstance2D] = []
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
    var alive := fall_clock < GONE
    if not alive:
      if is_instance_valid(stage_vp):
        stage_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
      if is_instance_valid(sheet_vp):
        sheet_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
      hide()
      queue_free()
      return
    var motion := Vector4(clock, 0.0, 1.0, 0.0)
    if is_instance_valid(stage_vp) and is_instance_valid(glass_mat):
      stage_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
      RenderingServer.viewport_set_update_mode(stage_vp.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ONCE)
      glass_mat.set_shader_parameter("age", fall_clock)
      glass_mat.set_shader_parameter("pile_path", Vector4.ZERO)
      glass_mat.set_shader_parameter("split", 0.0)
    if is_instance_valid(falling_sprite):
      falling_sprite.visible = true
      falling_sprite.self_modulate.a = smoothstep(0.0, 0.074, fall_clock) * (1.0 - smoothstep(0.93, GONE, fall_clock))
    for layer in chip_layers:
      if not is_instance_valid(layer):
        continue
      layer.visible = fall_clock < 0.99
      if layer.visible:
        var mat := layer.material as ShaderMaterial
        mat.set_shader_parameter("motion", motion)
        mat.set_shader_parameter("look", look)
        mat.set_shader_parameter("sheet_age", fall_clock)
        mat.set_shader_parameter("inertia", Vector2.ZERO)
        mat.set_shader_parameter("pile_path", Vector4.ZERO)
        mat.set_shader_parameter("split", 0.0)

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
var _vanilla_nodes: Array[CanvasItem] = []
var _vanilla_visible: Array[bool] = []
var _detached := false
var _detached_canvas := false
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
    sheet = _make_viewport(self, SHEET * SCALE)
    sheet.msaa_2d = Viewport.MSAA_2X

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

    # Duplicate the card's inscription onto the mirror before hiding originals.
    if _card != null:
      for part in IMPRINT_PARTS:
        var orig := _card.get_node_or_null("%" + part) as Control
        if orig == null:
          continue
        var imprint := orig.duplicate(0) as Control
        imprint.mouse_filter = Control.MOUSE_FILTER_IGNORE
        print_face.add_child(imprint)
        if part == "TitleBanner":
          ribbon = ShaderMaterial.new()
          ribbon.shader = Ribbon
          imprint.material = ribbon
        elif part == "TitleLabel":
          imprint.add_theme_color_override("font_outline_color", Color("251e42"))
          imprint.add_theme_constant_override("outline_size", 5)
        elif part == "TypePlaque":
          imprint.self_modulate = Color("cfdaed")

    # Shared static GPU fracture mesh (zero per-frame queue_redraw / draw_line).
    faults_mat = ShaderMaterial.new()
    faults_mat.shader = FracturesShader
    faults_mat.set_shader_parameter("age", -1.0)
    faults_mat.set_shader_parameter("gleam", 0.5)
    faults = MeshInstance2D.new()
    faults.mesh = Faults.mesh()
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
    front.scale = Vector2.ONE / float(SCALE)
    add_child(front)
    hand = _make_rect(self, Vector2(250, 190), fingers)
    hand.position = Vector2(-125, -168)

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
  add_child(layer)
  return layer

func _on_shared_cache_baked(mask_tex: Texture2D, bg_tex: Texture2D) -> void:
  if _detached:
    return
  if surface != null:
    surface.set_shader_parameter("guides", mask_tex)
    surface.set_shader_parameter("portrait", bg_tex)
  if fingers != null:
    fingers.set_shader_parameter("guides", mask_tex)
  if not show_art:
    for layer in chips:
      if is_instance_valid(layer) and layer.material is ShaderMaterial:
        (layer.material as ShaderMaterial).set_shader_parameter("surface", bg_tex)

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

  var lens := Camera3D.new()
  lens.position.z = 770.0
  lens.fov = rad_to_deg(2.0 * atan(stage.size.y * 0.25 / lens.position.z))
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
  falling = null
  shards = null
  glass = null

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
  active_mode = Mode.LIFT
  _phase_time = 0.0
  _lift_travel = maxf(0.01, travel)
  visible = true

func strike(fast := false, instant := false) -> void:
  if _detached:
    return
  _cancel_exhaust()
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
    if is_instance_valid(stage):
      stage.reparent(carrier, false)
      carrier.stage_vp = stage
      carrier.glass_mat = glass
      stage = null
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
    for layer in chips:
      if is_instance_valid(layer):
        layer.z_index = 0
        layer.reparent(carrier, false)
        carrier.chip_layers.append(layer)
    chips.clear()
  visible = false

func returned() -> void:
  if _detached:
    return
  _cancel_exhaust()
  _reset_top_level()
  _release_stage()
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
  _restore_vanilla()
  _card = null
  hide()

func _exit_tree() -> void:
  if _detached_canvas:
    _detached_canvas = false
  if not _detached:
    _restore_vanilla()

func _enter_top_level_flight(anchor: Vector2) -> void:
  top_level = true
  modulate = Color.WHITE
  # %OverlayContainer is a descendant of NCard.Body (%CardContainer), which
  # NCardFlyVfx darkens (White -> Black) and shrinks (1.0 -> 0.1). top_level
  # decouples transform only, not modulate; reparent the canvas item directly
  # to _card (whose Modulate stays White) while shards fly independently.
  if not _detached_canvas and is_inside_tree() and is_instance_valid(_card) and _card.is_inside_tree():
    RenderingServer.canvas_item_set_parent(get_canvas_item(), _card.get_canvas_item())
    _detached_canvas = true
  global_transform = Transform2D(0.0, Vector2.ONE * _play_scale, 0.0, anchor)

func _reset_top_level() -> void:
  if _detached_canvas:
    _detached_canvas = false
    if is_inside_tree():
      var parent := get_parent()
      if parent is CanvasItem and parent.is_inside_tree():
        RenderingServer.canvas_item_set_parent(get_canvas_item(), (parent as CanvasItem).get_canvas_item())
  if top_level:
    top_level = false
    transform = Transform2D.IDENTITY
    modulate = Color.WHITE

func _pile_path_at(u: float) -> Vector4:
  if u >= 1.0:
    return Vector4.ZERO
  var delta := (_discard_pos - _play_pos) / _play_scale
  return Vector4(delta.x, delta.y, 2.0 * FLIGHT_ARC / _play_scale, u)

func _card_scale(fallback := 1.0) -> float:
  if is_instance_valid(_card):
    var s := _card.get_global_transform().x.length()
    if s > 0.05:
      return s
  return fallback

func _step_inertia(delta: float) -> Vector2:
  var cur_y := _card.global_position.y if is_instance_valid(_card) else global_position.y
  var sc := _card_scale(1.0)
  if _has_prev_y and delta > 0.0:
    var dy := cur_y - _prev_y
    if absf(dy) < 350.0 and absf(dy) > 0.01:
      # Card rising (dy < 0) gives positive downward chip lag.
      var impulse := -dy / sc
      _spring_pos.x += impulse * 0.123
      _spring_pos.y += impulse * 0.197
  _prev_y = cur_y
  _has_prev_y = true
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
  _look = _look.lerp(target_look, 1.0 - exp(-delta * 9.0))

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
        var s := maxf(0.0, split_t - _strike_split)
        var u := clampf((FLIGHT_SPEED * s + 0.5 * FLIGHT_ACCEL * s * s) / FLIGHT_DISTANCE, 0.0, 1.0)
        var total_fly := _strike_split + FLIGHT_DURATION
        var fall_clock := lerpf(RELEASE, GONE, clampf(split_t / maxf(total_fly, 0.001), 0.0, 1.0))
        var pile_path := _pile_path_at(u)
        if fall_clock < GONE:
          # Isolate both transform and modulate from NCard.Body during split & discard flight.
          var anchor := _play_pos.lerp(_discard_pos, u) + Vector2(0.0, -2.0 * FLIGHT_ARC * u * (1.0 - u))
          if is_instance_valid(_card) and _card.global_position.distance_squared_to(_play_pos) > 16.0:
            anchor = _card.global_position
          _enter_top_level_flight(anchor)
        else:
          _reset_top_level()
          _release_stage()
        _apply_visuals(clock, 0.0, _look, CONTACT + PortraitCracks.DURATION + FRACTURED,
          fall_clock, pile_path, split_val, Vector2.ZERO)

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
  visible = active

  if not active:
    if is_instance_valid(sheet):
      sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
    if is_instance_valid(stage):
      stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
    if is_instance_valid(hand):
      hand.hide()
    if is_instance_valid(falling):
      falling.hide()
    for layer in chips:
      if is_instance_valid(layer):
        layer.hide()
    return

  # Zero velocity at the tap; wrist eases back with a small damped overshoot.
  var reach := lerpf(0.7 * focus_val, 1.0, smoothstep(-CONTACT, 0.0, touch_age))
  var retreat := maxf(0.0, touch_age - 0.016)
  reach *= exp(-12.0 * retreat) * (cos(9.0 * retreat) + 4.0 / 3.0 * sin(9.0 * retreat))
  var motion := Vector4(time, reach, touch_age, focus_val)

  if show_art and is_instance_valid(sheet):
    # Queue one frame render on active updates; sleeps automatically when culled.
    sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
    if sheet.is_inside_tree():
      RenderingServer.viewport_set_update_mode(sheet.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ONCE)
    surface.set_shader_parameter("motion", motion)
    surface.set_shader_parameter("sheet_age", age)
    surface.set_shader_parameter("look", look_vec)
    if ribbon != null:
      ribbon.set_shader_parameter("look", look_vec)
    if is_instance_valid(hand):
      hand.visible = touch_age < 0.424
      fingers.set_shader_parameter("motion", motion)
    if faults_mat != null:
      faults_mat.set_shader_parameter("age", crack_age)
      faults_mat.set_shader_parameter("gleam", 0.5 + 0.5 * look_vec.x)
    if is_instance_valid(front):
      front.visible = age < 0.074
    if is_instance_valid(stage) and is_instance_valid(falling) and glass != null:
      if age >= -0.05:
        stage.render_target_update_mode = SubViewport.UPDATE_ONCE
        if stage.is_inside_tree():
          RenderingServer.viewport_set_update_mode(stage.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ONCE)
      else:
        stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
      falling.visible = age >= 0.0
      falling.self_modulate.a = 1.0 if carried else smoothstep(0.0, 0.074, age) * (1.0 - smoothstep(0.93, GONE, age))
      glass.set_shader_parameter("age", age)
      glass.set_shader_parameter("pile_path", pile_path)
      glass.set_shader_parameter("split", split_val)

  if show_frame:
    for layer in chips:
      if not is_instance_valid(layer):
        continue
      layer.visible = carried or age < 0.99
      if layer.visible:
        var mat := layer.material as ShaderMaterial
        mat.set_shader_parameter("motion", motion)
        mat.set_shader_parameter("look", look_vec)
        mat.set_shader_parameter("sheet_age", age)
        mat.set_shader_parameter("inertia", inertia)
        mat.set_shader_parameter("pile_path", pile_path)
        mat.set_shader_parameter("split", split_val)
