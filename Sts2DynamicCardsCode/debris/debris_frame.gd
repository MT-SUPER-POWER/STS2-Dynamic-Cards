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
  add_child(sparks)

  motion.enter(0)
  motion.settle((hash(get_instance_id())&1023)*.00613)
  layers(artwork,frame)
  _present()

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
  sparks.material.set_shader_parameter("frame",show_frame)
  sparks.material.set_shader_parameter("art",show_art)
  motion.tracking = false

func enter(index: int, from_pile: bool, wait := 0.) -> void:
  in_hand = true
  playing = false
  departed = false
  delayed = maxf(0.,wait)
  motion.enter(index,from_pile)
  if show_art:
    art.material.set_shader_parameter("incoming",-motion.entry_from.normalized())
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
  if not sparks.visible or absf(xform.determinant())<.0001:
    motion.tracking = false
    return
  var inv := xform.affine_inverse()
  var local := inv*at
  if dt>0. and motion.tracking and Rect2(-240,-275,480,550).has_point(local):
    motion.brush(inv*previous,local,dt,show_art,show_frame)
  motion.step(dt,xform,show_art,show_frame,local)
  _present()

func _present() -> void:
  var time := motion.clock
  var heat := motion.heat
  if show_art:
    sky.material.set_shader_parameter("phase",time)
    sky.material.set_shader_parameter("drift",motion.drift)
    sky.material.set_shader_parameter("heat",heat)
    sky.material.set_shader_parameter("speed",motion.lift)
    art.material.set_shader_parameter("pose",motion.bodies)
    art.material.set_shader_parameter("phase",time)
    art.material.set_shader_parameter("heat",heat)
    art.material.set_shader_parameter("entry",motion.flare)
    art.material.set_shader_parameter("tint",sin(motion.variant))
  if show_frame:
    var velocity := Vector2(motion.velocity.x,motion.velocity.y)
    var wind := Vector2(.3,-1.)+(velocity/1000.).limit_length(1.)
    var pressure := maxf(motion.shock,absf(velocity.x)*motion.lift/1950.)
    var meteor := Vector2(motion.rim[0].x,motion.rim[0].y)
    var sway := clampf(-velocity.x*.0016,-2.,2.)
    edge.material.set_shader_parameter("bodies",motion.rim)
    edge.material.set_shader_parameter("axes",motion.axes)
    edge.material.set_shader_parameter("traces",motion.traces)
    edge.material.set_shader_parameter("newest",motion.newest)
    damage.material.set_shader_parameter("meteor",meteor)
    damage.material.set_shader_parameter("clock",time)
    damage.material.set_shader_parameter("lifting",motion.lift)
    steam.material.set_shader_parameter("stone",meteor)
    for node in [steam,hardware]:
      node.material.set_shader_parameter("clock",time)
      node.material.set_shader_parameter("sway",sway)
      node.material.set_shader_parameter("jolt",motion.lift)
      node.material.set_shader_parameter("release",-.085 if playing else -1.)
    glow.material.set_shader_parameter("heat",heat)
    glow.material.set_shader_parameter("phase",time+motion.variant)
    glow.material.set_shader_parameter("flow",wind.normalized())
    glow.material.set_shader_parameter("gust",pressure)
    sparks.material.set_shader_parameter("fragments",motion.rim)
    sparks.material.set_shader_parameter("heat",heat)
    flash.visible = in_hand and time<.42
    if flash.visible:
      flash.material.set_shader_parameter("age",time)
      flash.material.set_shader_parameter("variant",motion.variant)
  sparks.material.set_shader_parameter("phase",time)
  sparks.material.set_shader_parameter("variant",motion.variant)
  sparks.material.set_shader_parameter("hits",motion.hits)
