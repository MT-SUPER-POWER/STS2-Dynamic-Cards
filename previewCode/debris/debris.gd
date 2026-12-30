extends Node2D

const Wreckage := preload("wreckage.gd")
const Motion := preload("motion.gd")
const Space := preload("res://preview/debris/space.gdshader")
const Reentry := preload("res://preview/debris/reentry.gdshader")
const Sparks := preload("res://preview/debris/sparks.gdshader")
const Burn := preload("res://preview/debris/ablation.gdshader")
const DURATION := 1.31

static var paint: Texture2D
static var spray: MultiMesh

var motion := Motion.new()
var view: Control
var art: MeshInstance2D
var edge: MeshInstance2D
var sky: MeshInstance2D
var sparks: MultiMeshInstance2D
var burning: Sprite2D
var capture: SubViewport
var flight := -1.
var heading := Vector2.UP

func _batch(parent: Node, frame: bool) -> MeshInstance2D:
  var batch := MeshInstance2D.new()
  batch.mesh = Wreckage.mesh(frame)
  batch.material = ShaderMaterial.new()
  batch.material.shader = Reentry
  batch.material.set_shader_parameter("painting",paint)
  batch.material.set_shader_parameter("frame",frame)
  parent.add_child(batch)
  return batch

func bind(card: Control) -> void:
  view = card
  if not paint:
    paint = load("res://images/packed/card_portraits/status/debris.png")
  # Leave the atlas portrait and its texture intact. The artwork and
  # border are siblings under their own hosts, including in frame-only mode.
  var canvas := view.get_node("%PortraitCanvasGroup")
  sky = MeshInstance2D.new()
  sky.mesh = Wreckage.backdrop()
  sky.material = ShaderMaterial.new()
  sky.material.shader = Space
  sky.material.set_shader_parameter("painting",paint)
  canvas.add_child(sky)
  art = _batch(canvas,false)
  edge = _batch(self,true)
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

func enter(index: int, from_pile: bool) -> void:
  motion.enter(index,from_pile)
  var incoming := -motion.entry_from.normalized()
  art.material.set_shader_parameter("incoming",incoming)
  edge.material.set_shader_parameter("incoming",incoming)

func layers(show_art: bool, show_frame: bool) -> void:
  art.visible = show_art
  sky.visible = show_art
  edge.visible = show_frame
  sparks.visible = show_art or show_frame
  sparks.material.set_shader_parameter("frame",show_frame)
  sparks.material.set_shader_parameter("art",show_art)
  motion.tracking = false

func play(direction: Vector2) -> void:
  if flight >= 0.:
    return
  heading = direction.normalized()
  flight = 0.
  motion.holding = false
  if not edge.visible and not art.visible:
    return
  # As in the Soot effect, divert only the draw commands. A single capture
  # burns away behind the moving debris. Nothing is cloned or reparented.
  capture = SubViewport.new()
  capture.disable_3d = true
  capture.transparent_bg = true
  capture.gui_disable_input = true
  capture.size = Vector2i(768,960)
  capture.render_target_update_mode = SubViewport.UPDATE_ONCE
  add_child(capture)
  var origin := Node2D.new()
  origin.position = Vector2(capture.size)*.5
  origin.scale = Vector2.ONE*2.
  capture.add_child(origin)
  burning = Sprite2D.new()
  burning.texture = capture.get_texture()
  burning.scale = Vector2.ONE*.5
  burning.z_index = -2
  burning.material = ShaderMaterial.new()
  burning.material.shader = Burn
  burning.material.set_shader_parameter("heading",heading)
  add_child(burning)
  var body: Control = view.get_node("%CardContainer")
  RenderingServer.canvas_item_set_parent(get_canvas_item(),view.get_canvas_item())
  RenderingServer.canvas_item_set_parent(art.get_canvas_item(),get_canvas_item())
  RenderingServer.canvas_item_set_parent(body.get_canvas_item(),origin.get_canvas_item())
  art.z_index = -1
  for batch in [art,edge,sparks]:
    batch.material.set_shader_parameter("heading",heading)

func restore() -> void:
  flight = -1.
  if not burning:
    return
  var body: Control = view.get_node("%CardContainer")
  for item in [body,self,art]:
    RenderingServer.canvas_item_set_parent(item.get_canvas_item(),item.get_parent().get_canvas_item())
  art.z_index = 0
  burning.free()
  capture.free()
  burning = null
  capture = null

func advance(dt: float, pointer: Vector2, previous: Vector2) -> void:
  var xform := view.get_global_transform()
  if flight >= 0.:
    flight += dt
    if burning:
      burning.visible = flight < .63
      burning.material.set_shader_parameter("age",flight)
    motion.clock += dt
  else:
    if not view.is_visible_in_tree() or not sparks.visible or xform.x.length_squared() < .0001:
      motion.tracking = false
      return
    var bounds := xform * Rect2(-197,-255,394,510)
    if not bounds.intersects(get_viewport_rect()):
      motion.tracking = false
      return
    var inv := xform.affine_inverse()
    var local := inv * pointer
    if dt > 0. and bounds.has_point(pointer):
      motion.brush(inv*previous,local,dt,art.visible,edge.visible)
    motion.step(dt,xform,art.visible,edge.visible,local)
  var heat := motion.heat if flight<0. else 1.36
  if art.visible:
    sky.material.set_shader_parameter("phase",motion.clock)
    sky.material.set_shader_parameter("drift",motion.drift)
    sky.material.set_shader_parameter("heat",heat)
    sky.material.set_shader_parameter("speed",motion.lift)
    _send(art.material,motion.bodies,heat)
  if edge.visible:
    _send(edge.material,motion.rim,heat)
  if sparks.visible:
    sparks.material.set_shader_parameter("phase",motion.clock)
    sparks.material.set_shader_parameter("variant",motion.variant)
    sparks.material.set_shader_parameter("flight",flight)
    sparks.material.set_shader_parameter("hits",motion.hits)

func _send(mat: ShaderMaterial, poses: PackedVector4Array, heat: float) -> void:
  mat.set_shader_parameter("pose",poses)
  mat.set_shader_parameter("phase",motion.clock)
  mat.set_shader_parameter("flight",flight)
  mat.set_shader_parameter("heat",heat)
  mat.set_shader_parameter("entry",motion.flare)
  mat.set_shader_parameter("tint",sin(motion.variant))
