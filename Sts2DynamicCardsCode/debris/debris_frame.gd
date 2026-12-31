extends Node2D

const Wreckage := preload("wreckage.gd")
const Motion := preload("motion.gd")
const Space := preload("res://Sts2DynamicCards/debris/space.gdshader")
const Reentry := preload("res://Sts2DynamicCards/debris/reentry.gdshader")
const Heat := preload("res://Sts2DynamicCards/debris/heat.gdshader")
const Sparks := preload("res://Sts2DynamicCards/debris/sparks.gdshader")
const Steam := preload("res://Sts2DynamicCards/debris/steam.gdshader")
const Scar := preload("res://Sts2DynamicCards/debris/scar.gdshader")
const Rocks := preload("rocks.gd")
const Instruments := preload("instruments.gd")
const Flight := preload("flight.gd")
const Ignition := preload("res://Sts2DynamicCards/debris/ignition.gdshader")
const U_STATE := &"state"
const U_IDLE_STATE := &"idle_state"
const U_SPARK_STATE := &"spark_state"
const U_GPU_IDLE := &"gpu_idle"
const U_PHASE := &"phase"
const U_HEAT := &"heat"
const U_CLOCK := &"clock"
const U_DRIFT := &"drift"
const U_SPEED := &"speed"
const U_ENTRY := &"entry"
const U_POSE := &"pose"
const U_IDLE_VARIANT := &"idle_variant"
const U_IDLE_TUMBLE := &"idle_tumble"
const U_IDLE_DRIFT := &"idle_drift"
const U_BODIES := &"bodies"
const U_AXES := &"axes"
const U_TRACES := &"traces"
const U_NEWEST := &"newest"
const U_FRAGMENTS := &"fragments"
const U_JOLT := &"jolt"
const U_SWAY := &"sway"
const U_RELEASE := &"release"
const U_FLOW := &"flow"
const U_GUST := &"gust"
const U_AGE := &"age"
const U_VARIANT := &"variant"
const U_HITS := &"hits"

# MeshInstance2D with mouse_filter compatibility for smoke assertions (Node2D never blocks input).
class OverlayMesh extends MeshInstance2D:
  var mouse_filter := Control.MOUSE_FILTER_IGNORE

static var paint: Texture2D
static var spray: MultiMesh
static var _steam_idle_mesh: ArrayMesh
static var _steam_entry_mesh: ArrayMesh
static var _damage_mesh: ArrayMesh
static var _glow_mesh: ArrayMesh

var motion := Motion.new()
var view: Control
var art: MeshInstance2D
var sky: MeshInstance2D
var edge: MeshInstance2D
var hardware: MeshInstance2D
var glow: OverlayMesh
var damage: MeshInstance2D
var steam: MeshInstance2D
var flash: ColorRect
var sparks: MultiMeshInstance2D
var heading := Vector2(.321,-.947)
var show_art := true
var show_frame := true
var delayed := 0.
var playing := false
var departed := false
var burn: Flight
var pointer := Vector2.ZERO
var pickup := Vector2.ZERO
var in_hand := false
var _sky_mat: ShaderMaterial
var _art_mat: ShaderMaterial
var _edge_mat: ShaderMaterial
var _hardware_mat: ShaderMaterial
var _steam_mat: ShaderMaterial
var _damage_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _flash_mat: ShaderMaterial
var _sparks_mat: ShaderMaterial
var _has_xform := false
var _last_xform := Transform2D.IDENTITY
var _last_inv := Transform2D.IDENTITY
var _has_local := false
var _last_at := Vector2(INF, INF)
var _last_local := Vector2.ZERO
var _last_lift := -1.
var _last_flare := -1.
var _last_drift := Vector2(INF, INF)
var _last_art_drift := Vector2(INF, INF)
var _last_idle_variant := INF
var _last_idle_tumble := INF
var _last_gpu_idle := -1
var _last_steam_puff := -1
var _last_sway := INF
var _last_playing := -1
var _last_wind := Vector2(INF, INF)
var _last_pressure := -1.

static func _add_quad(pts: PackedVector2Array, uvs: PackedVector2Array, idx: PackedInt32Array,
    x0: float, y0: float, x1: float, y1: float, ref_size: Vector2) -> void:
  var base := pts.size()
  var inv_w := 1.0 / ref_size.x
  var inv_h := 1.0 / ref_size.y
  var u0 := x0 * inv_w + 0.5
  var u1 := x1 * inv_w + 0.5
  var v0 := y0 * inv_h + 0.5
  var v1 := y1 * inv_h + 0.5
  pts.append(Vector2(x0, y0))
  pts.append(Vector2(x1, y0))
  pts.append(Vector2(x1, y1))
  pts.append(Vector2(x0, y1))
  uvs.append(Vector2(u0, v0))
  uvs.append(Vector2(u1, v0))
  uvs.append(Vector2(u1, v1))
  uvs.append(Vector2(u0, v1))
  idx.append(base)
  idx.append(base + 1)
  idx.append(base + 2)
  idx.append(base)
  idx.append(base + 2)
  idx.append(base + 3)

static func _finish_overlay_mesh(pts: PackedVector2Array, uvs: PackedVector2Array,
    idx: PackedInt32Array, half_bounds: Vector2) -> ArrayMesh:
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = pts
  arrays[Mesh.ARRAY_TEX_UV] = uvs
  arrays[Mesh.ARRAY_INDEX] = idx
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
  mesh.custom_aabb = AABB(Vector3(-half_bounds.x, -half_bounds.y, -1.0),
    Vector3(half_bounds.x * 2.0, half_bounds.y * 2.0, 2.0))
  return mesh

static func _build_hollow_frame(outer: Vector2, inner: Vector2, ref_size: Vector2) -> ArrayMesh:
  var pts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var idx := PackedInt32Array()
  # Top, bottom, left, right strips partitioning (outer \ inner) with zero overlap.
  _add_quad(pts, uvs, idx, -outer.x, -outer.y, outer.x, -inner.y, ref_size)
  _add_quad(pts, uvs, idx, -outer.x, inner.y, outer.x, outer.y, ref_size)
  _add_quad(pts, uvs, idx, -outer.x, -inner.y, -inner.x, inner.y, ref_size)
  _add_quad(pts, uvs, idx, inner.x, -inner.y, outer.x, inner.y, ref_size)
  return _finish_overlay_mesh(pts, uvs, idx, outer)

static func _ensure_overlay_meshes() -> void:
  if _steam_idle_mesh:
    return
  var steam_ref := Vector2(536.0, 620.0)
  var pts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var idx := PackedInt32Array()
  # Exact tight support of the two persistent plumes in steam.gdshader (+2-4px safety pad).
  _add_quad(pts, uvs, idx, 145.0, -268.0, 258.0, -66.0, steam_ref)
  _add_quad(pts, uvs, idx, -258.0, -37.0, -148.0, 166.0, steam_ref)
  _steam_idle_mesh = _finish_overlay_mesh(pts, uvs, idx, steam_ref * 0.5)

  var pts_e := pts.duplicate()
  var uvs_e := uvs.duplicate()
  var idx_e := idx.duplicate()
  # Bottom-right impact puff active only for clock in (0.48333, 3.5).
  _add_quad(pts_e, uvs_e, idx_e, 40.0, 116.0, 268.0, 310.0, steam_ref)
  _steam_entry_mesh = _finish_overlay_mesh(pts_e, uvs_e, idx_e, steam_ref * 0.5)

  # scar.gdshader: non-zero face & wounds lie strictly inside [-151,151]x[-211,211] \ [-118,118]x[-178,178].
  _damage_mesh = _build_hollow_frame(Vector2(151.0, 211.0), Vector2(118.0, 178.0), Vector2(336.0, 458.0))
  # heat.gdshader: smoothstep(-7,-2,d)==0 strictly inside [-136,136]x[-196,196] (corner d = -8.96).
  _glow_mesh = _build_hollow_frame(Vector2(168.0, 229.0), Vector2(136.0, 196.0), Vector2(336.0, 458.0))

func _surface(shader: Shader, size: Vector2) -> ColorRect:
  var panel := ColorRect.new()
  panel.size = size
  panel.position = -size*.5
  panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
  panel.material = ShaderMaterial.new()
  panel.material.shader = shader
  add_child(panel)
  return panel

func _mesh_surface(shader: Shader, geometry: ArrayMesh, with_filter := false) -> MeshInstance2D:
  var panel: MeshInstance2D = OverlayMesh.new() if with_filter else MeshInstance2D.new()
  panel.mesh = geometry
  panel.material = ShaderMaterial.new()
  panel.material.shader = shader
  add_child(panel)
  return panel

func _paint(canvas: Node, geometry: Mesh, shader: Shader) -> MeshInstance2D:
  var node := MeshInstance2D.new()
  node.mesh = geometry
  node.material = ShaderMaterial.new()
  node.material.shader = shader
  node.material.set_shader_parameter("painting",paint)
  canvas.add_child(node)
  return node

func bind(card: Control, artwork := true, frame := true) -> void:
  view = card
  var canvas := view.get_node_or_null("%PortraitCanvasGroup")
  if artwork and canvas:
    if not paint:
      paint = load("res://images/packed/card_portraits/status/debris.png")
    sky = _paint(canvas,Wreckage.backdrop(),Space)
    art = _paint(canvas,Wreckage.mesh(),Reentry)
    _sky_mat = sky.material
    _art_mat = art.material
    _art_mat.set_shader_parameter("homes",Motion.homes)
  if frame:
    _ensure_overlay_meshes()
    steam = _mesh_surface(Steam,_steam_idle_mesh)
    damage = _mesh_surface(Scar,_damage_mesh)
    glow = _mesh_surface(Heat,_glow_mesh,true)
    hardware = Instruments.make()
    add_child(hardware)
    edge = Rocks.make()
    add_child(edge)
    flash = _surface(Ignition,Vector2(430,522))
    flash.hide()
    _steam_mat = steam.material
    _damage_mat = damage.material
    _glow_mat = glow.material
    _hardware_mat = hardware.material
    _edge_mat = edge.material
    _flash_mat = flash.material
  if not spray:
    spray = MultiMesh.new()
    spray.transform_format = MultiMesh.TRANSFORM_2D
    var quad := QuadMesh.new()
    quad.size = Vector2(2,2)
    spray.mesh = quad
    spray.instance_count = 196
    spray.custom_aabb = AABB(Vector3(-440,-490,-1),Vector3(880,1040,2))
    for i in spray.instance_count:
      spray.set_instance_transform_2d(i,Transform2D.IDENTITY)
  sparks = MultiMeshInstance2D.new()
  sparks.multimesh = spray
  sparks.material = ShaderMaterial.new()
  sparks.material.shader = Sparks
  _sparks_mat = sparks.material
  add_child(sparks)

  motion.enter(0)
  motion.settle((hash(get_instance_id())&1023)*.00613)
  # Initialize array uniforms once so shader parameter reads & exhaust handoff always see valid sizes.
  motion.sync_idle()
  if _art_mat:
    _art_mat.set_shader_parameter("pose",motion._bodies)
  if _edge_mat:
    _edge_mat.set_shader_parameter("bodies",motion._rim)
    _edge_mat.set_shader_parameter("axes",motion._axes)
  _sparks_mat.set_shader_parameter("fragments",motion._rim)
  layers(artwork,frame)
  _present()

func _invalidate_uniforms() -> void:
  _last_lift = -1.
  _last_flare = -1.
  _last_drift = Vector2(INF, INF)
  _last_art_drift = Vector2(INF, INF)
  _last_idle_variant = INF
  _last_idle_tumble = INF
  _last_gpu_idle = -1
  _last_steam_puff = -1
  _last_sway = INF
  _last_playing = -1
  _last_wind = Vector2(INF, INF)
  _last_pressure = -1.
  motion.traces_dirty = true
  motion.hits_dirty = true
  if _art_mat:
    _art_mat.set_shader_parameter("tint",sin(motion.variant))
  if _sparks_mat:
    _sparks_mat.set_shader_parameter("variant",motion.variant)

func layers(artwork: bool, frame: bool) -> void:
  show_art = artwork and art != null
  show_frame = frame and edge != null
  if art:
    art.visible = show_art
    sky.visible = show_art
  if edge:
    hardware.visible = show_frame
    steam.visible = show_frame
    edge.visible = show_frame
    glow.visible = show_frame
    damage.visible = show_frame
    flash.visible = false
  sparks.visible = show_art or show_frame
  _sparks_mat.set_shader_parameter("frame",show_frame)
  _sparks_mat.set_shader_parameter("art",show_art)
  motion.tracking = false
  _has_xform = false
  _has_local = false
  _invalidate_uniforms()

func enter(index: int, from_pile: bool, wait := 0.) -> void:
  in_hand = true
  playing = false
  departed = false
  delayed = maxf(0.,wait)
  motion.enter(index,from_pile)
  _has_xform = false
  _has_local = false
  _invalidate_uniforms()
  if show_art:
    _art_mat.set_shader_parameter("incoming",-motion.entry_from.normalized())
  if delayed<=0.:
    _reveal()
  else:
    # Only delay the mod's own visuals. The held NCard remains fully usable.
    visible = false
    if art:
      art.hide()
      sky.hide()
  _present()

func take() -> void:
  if delayed>0.:
    _reveal()
  pickup = view.get_global_transform_with_canvas().origin
  motion.take()

func release(accepted: bool) -> void:
  if accepted:
    var travel := view.get_global_transform_with_canvas().origin-pickup
    var x := clampf(travel.x*.0022,-.62,.62)
    heading = Vector2(x if absf(x)>.18 else .32,-1.).normalized()
    motion.holding = false
  else:
    motion.put_back()

func _reveal() -> void:
  delayed = 0.
  show()
  layers(show_art,show_frame)

func play_confirmed() -> void:
  if delayed>0.:
    _reveal()
  playing = true
  motion.holding = true

func exhaust(vfx: Control, fast: bool) -> void:
  if not playing or departed or not vfx:
    return
  burn = Flight.new()
  if not burn.mount(self,vfx,fast):
    burn.free()
    burn = null

func depart() -> void:
  in_hand = false
  departed = true
  if art:
    art.hide()
  if edge:
    edge.hide()
    steam.hide()
    glow.hide()
    flash.hide()
  sparks.hide()

func detach() -> void:
  if is_instance_valid(burn):
    burn.cancel()
  for node in [sky,art]:
    if is_instance_valid(node):
      node.hide()
      node.queue_free()
  view = null

func update(dt: float, can_brush: bool) -> void:
  if departed or not view:
    return
  var xform := view.get_global_transform_with_canvas()
  var at: Vector2
  if can_brush:
    at = get_viewport().get_mouse_position()
  else:
    at = xform.origin
    pointer = at
  _advance_xform(dt, at, pointer, xform)
  pointer = at

func advance(dt: float, at: Vector2, previous: Vector2) -> void:
  _advance_xform(dt, at, previous, view.get_global_transform_with_canvas())

func _advance_xform(dt: float, at: Vector2, previous: Vector2, xform: Transform2D) -> void:
  if delayed>0.:
    delayed -= dt
    if delayed>0.:
      return
    dt = -delayed
    _reveal()
    xform = view.get_global_transform_with_canvas()
  if not sparks.visible:
    motion.tracking = false
    _has_xform = false
    _has_local = false
    return
  var inv: Transform2D
  var same_xform := _has_xform and xform == _last_xform
  if same_xform:
    inv = _last_inv
  else:
    if absf(xform.determinant())<.0001:
      motion.tracking = false
      _has_xform = false
      _has_local = false
      return
    inv = xform.affine_inverse()
    _last_xform = xform
    _last_inv = inv
    _has_xform = true
    _has_local = false
  var local: Vector2
  if _has_local and at == _last_at:
    local = _last_local
  else:
    local = inv * at
    _last_at = at
    _last_local = local
    _has_local = true
  if dt>0. and at != previous and motion.tracking and Rect2(-240,-275,480,550).has_point(local):
    motion.brush(inv*previous,local,dt,show_art,show_frame)
  motion.step(dt,xform,show_art,show_frame,local,true,inv)
  _present()

func _present() -> void:
  var time := motion.clock
  var heat := motion.heat
  var lift := motion.lift
  var lift_changed := lift != _last_lift
  var idle_flag := 1 if motion.gpu_idle else 0
  if idle_flag != _last_gpu_idle:
    _last_gpu_idle = idle_flag
    var is_idle := idle_flag == 1
    if _art_mat:
      _art_mat.set_shader_parameter(U_GPU_IDLE,is_idle)
    if _edge_mat:
      _edge_mat.set_shader_parameter(U_GPU_IDLE,is_idle)
    _sparks_mat.set_shader_parameter(U_GPU_IDLE,is_idle)
  if show_art:
    var art_state := Vector2(time, heat)
    _sky_mat.set_shader_parameter(U_STATE,art_state)
    if motion.drift != _last_drift:
      _sky_mat.set_shader_parameter(U_DRIFT,motion.drift)
      _last_drift = motion.drift
    if lift_changed:
      _sky_mat.set_shader_parameter(U_SPEED,lift)
    if idle_flag == 1:
      if motion.variant != _last_idle_variant:
        _art_mat.set_shader_parameter(U_IDLE_VARIANT,motion.variant)
        _last_idle_variant = motion.variant
      if motion.tumble != _last_idle_tumble:
        _art_mat.set_shader_parameter(U_IDLE_TUMBLE,motion.tumble)
        _last_idle_tumble = motion.tumble
      if motion.drift != _last_art_drift:
        _art_mat.set_shader_parameter(U_IDLE_DRIFT,motion.drift)
        _last_art_drift = motion.drift
    else:
      _art_mat.set_shader_parameter(U_POSE,motion._bodies)
    _art_mat.set_shader_parameter(U_STATE,art_state)
    if motion.flare != _last_flare:
      _art_mat.set_shader_parameter(U_ENTRY,motion.flare)
      _last_flare = motion.flare
  if show_frame:
    var vx := motion.velocity.x
    var vy := motion.velocity.y
    var pressure := maxf(motion.shock,absf(vx)*lift/1950.)
    var meteor := motion.meteor_pos
    var sway := clampf(-vx*.0016,-2.,2.)
    if idle_flag == 1:
      _edge_mat.set_shader_parameter(U_IDLE_STATE,Vector2(motion.orbit_phase,heat))
    else:
      _edge_mat.set_shader_parameter(U_BODIES,motion._rim)
      _edge_mat.set_shader_parameter(U_AXES,motion._axes)
      _sparks_mat.set_shader_parameter(U_FRAGMENTS,motion._rim)
    if motion.traces_dirty:
      _edge_mat.set_shader_parameter(U_TRACES,motion.traces)
      _edge_mat.set_shader_parameter(U_NEWEST,motion.newest)
      motion.traces_dirty = false
    var frame_state := Vector4(meteor.x,meteor.y,time,lift)
    _damage_mat.set_shader_parameter(U_STATE,frame_state)
    if lift_changed:
      _hardware_mat.set_shader_parameter(U_JOLT,lift)
    var puff_flag := 1 if (time > .48333 and time < 3.5) else 0
    if puff_flag != _last_steam_puff:
      steam.mesh = _steam_entry_mesh if puff_flag == 1 else _steam_idle_mesh
      _last_steam_puff = puff_flag
    _steam_mat.set_shader_parameter(U_STATE,frame_state)
    _hardware_mat.set_shader_parameter(U_CLOCK,time)
    if sway != _last_sway:
      _steam_mat.set_shader_parameter(U_SWAY,sway)
      _hardware_mat.set_shader_parameter(U_SWAY,sway)
      _last_sway = sway
    var play_state := 1 if playing else 0
    if play_state != _last_playing:
      var rel := -.085 if playing else -1.
      _steam_mat.set_shader_parameter(U_RELEASE,rel)
      _hardware_mat.set_shader_parameter(U_RELEASE,rel)
      _last_playing = play_state
    _glow_mat.set_shader_parameter(U_HEAT,heat)
    _glow_mat.set_shader_parameter(U_PHASE,time+motion.variant)
    var vel := Vector2(vx,vy)
    if vel != _last_wind:
      var wind := Vector2(.3,-1.)+(vel/1000.).limit_length(1.)
      _glow_mat.set_shader_parameter(U_FLOW,wind.normalized())
      _last_wind = vel
    if pressure != _last_pressure:
      _glow_mat.set_shader_parameter(U_GUST,pressure)
      _last_pressure = pressure
    var show_flash := in_hand and time<.42
    if flash.visible != show_flash:
      flash.visible = show_flash
    if show_flash:
      _flash_mat.set_shader_parameter(U_AGE,time)
      _flash_mat.set_shader_parameter(U_VARIANT,motion.variant)
  if lift_changed:
    _last_lift = lift
  _sparks_mat.set_shader_parameter(U_SPARK_STATE,Vector3(time,heat,motion.orbit_phase))
  if motion.hits_dirty:
    _sparks_mat.set_shader_parameter(U_HITS,motion.hits)
    motion.hits_dirty = false
