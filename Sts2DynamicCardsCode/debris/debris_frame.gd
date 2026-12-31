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

static var paint: Texture2D
static var spray: MultiMesh
var motion := Motion.new()
var view: Control
var art: MeshInstance2D
var sky: MeshInstance2D
var edge: MeshInstance2D
var hardware: MeshInstance2D
var glow: ColorRect
var damage: ColorRect
var steam: ColorRect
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
var _last_lift := -1.
var _last_flare := -1.
var _last_drift := Vector2(INF, INF)
var _last_sway := INF
var _last_playing := -1
var _last_wind := Vector2(INF, INF)
var _last_pressure := -1.

func _surface(shader: Shader, size: Vector2) -> ColorRect:
  var panel := ColorRect.new()
  panel.size = size
  panel.position = -size*.5
  panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
  if frame:
    steam = _surface(Steam,Vector2(536,620))
    damage = _surface(Scar,Vector2(336,458))
    glow = _surface(Heat,Vector2(336,458))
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
  layers(artwork,frame)
  _present()

func _invalidate_uniforms() -> void:
  _last_lift = -1.
  _last_flare = -1.
  _last_drift = Vector2(INF, INF)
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
  motion._sleeping = false
  _has_xform = false
  _invalidate_uniforms()

func enter(index: int, from_pile: bool, wait := 0.) -> void:
  in_hand = true
  playing = false
  departed = false
  delayed = maxf(0.,wait)
  motion.enter(index,from_pile)
  _has_xform = false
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
  var at := get_viewport().get_mouse_position()
  if not can_brush:
    at = view.get_global_transform_with_canvas().origin
    pointer = at
  advance(dt,at,pointer)
  pointer = at

func advance(dt: float, at: Vector2, previous: Vector2) -> void:
  if delayed>0.:
    delayed -= dt
    if delayed>0.:
      return
    dt = -delayed
    _reveal()
  var xform := view.get_global_transform_with_canvas()
  if not sparks.visible:
    motion.tracking = false
    _has_xform = false
    return
  var inv: Transform2D
  if _has_xform and xform == _last_xform:
    inv = _last_inv
  else:
    if absf(xform.determinant())<.0001:
      motion.tracking = false
      _has_xform = false
      return
    inv = xform.affine_inverse()
    _last_xform = xform
    _last_inv = inv
    _has_xform = true
  var local := inv*at
  if dt>0. and at != previous and motion.tracking and Rect2(-240,-275,480,550).has_point(local):
    motion.brush(inv*previous,local,dt,show_art,show_frame)
  motion.step(dt,xform,show_art,show_frame,local,true,inv)
  _present()

func _present() -> void:
  var time := motion.clock
  var heat := motion.heat
  var lift := motion.lift
  var lift_changed := lift != _last_lift
  if show_art:
    _sky_mat.set_shader_parameter("phase",time)
    if motion.drift != _last_drift:
      _sky_mat.set_shader_parameter("drift",motion.drift)
      _last_drift = motion.drift
    _sky_mat.set_shader_parameter("heat",heat)
    if lift_changed:
      _sky_mat.set_shader_parameter("speed",lift)
    _art_mat.set_shader_parameter("pose",motion.bodies)
    _art_mat.set_shader_parameter("phase",time)
    _art_mat.set_shader_parameter("heat",heat)
    if motion.flare != _last_flare:
      _art_mat.set_shader_parameter("entry",motion.flare)
      _last_flare = motion.flare
  if show_frame:
    var vx := motion.velocity.x
    var vy := motion.velocity.y
    var pressure := maxf(motion.shock,absf(vx)*lift/1950.)
    var meteor := Vector2(motion.rim[0].x,motion.rim[0].y)
    var sway := clampf(-vx*.0016,-2.,2.)
    _edge_mat.set_shader_parameter("bodies",motion.rim)
    _edge_mat.set_shader_parameter("axes",motion.axes)
    if motion.traces_dirty:
      _edge_mat.set_shader_parameter("traces",motion.traces)
      _edge_mat.set_shader_parameter("newest",motion.newest)
      motion.traces_dirty = false
    _damage_mat.set_shader_parameter("meteor",meteor)
    _damage_mat.set_shader_parameter("clock",time)
    if lift_changed:
      _damage_mat.set_shader_parameter("lifting",lift)
      _steam_mat.set_shader_parameter("jolt",lift)
      _hardware_mat.set_shader_parameter("jolt",lift)
    _steam_mat.set_shader_parameter("stone",meteor)
    _steam_mat.set_shader_parameter("clock",time)
    _hardware_mat.set_shader_parameter("clock",time)
    if sway != _last_sway:
      _steam_mat.set_shader_parameter("sway",sway)
      _hardware_mat.set_shader_parameter("sway",sway)
      _last_sway = sway
    var play_state := 1 if playing else 0
    if play_state != _last_playing:
      var rel := -.085 if playing else -1.
      _steam_mat.set_shader_parameter("release",rel)
      _hardware_mat.set_shader_parameter("release",rel)
      _last_playing = play_state
    _glow_mat.set_shader_parameter("heat",heat)
    _glow_mat.set_shader_parameter("phase",time+motion.variant)
    var vel := Vector2(vx,vy)
    if vel != _last_wind:
      var wind := Vector2(.3,-1.)+(vel/1000.).limit_length(1.)
      _glow_mat.set_shader_parameter("flow",wind.normalized())
      _last_wind = vel
    if pressure != _last_pressure:
      _glow_mat.set_shader_parameter("gust",pressure)
      _last_pressure = pressure
    _sparks_mat.set_shader_parameter("fragments",motion.rim)
    _sparks_mat.set_shader_parameter("heat",heat)
    var show_flash := in_hand and time<.42
    flash.visible = show_flash
    if show_flash:
      _flash_mat.set_shader_parameter("age",time)
      _flash_mat.set_shader_parameter("variant",motion.variant)
  if lift_changed:
    _last_lift = lift
  _sparks_mat.set_shader_parameter("phase",time)
  if motion.hits_dirty:
    _sparks_mat.set_shader_parameter("hits",motion.hits)
    motion.hits_dirty = false
