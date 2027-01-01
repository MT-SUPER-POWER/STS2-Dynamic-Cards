extends Node2D

# Standalone discard study. Only the card print travels through the
# off-screen surface. The grounded worm remains in the preview scene.
const Sheet := preload("res://preview/frantic_escape/print.gdshader")
const Grains := preload("res://preview/frantic_escape/discard.gdshader")
const Sand := preload("res://Sts2DynamicCardsCode/frantic_escape/sand.gd")
const SIZE := Vector2(512, 576)
const GRID := Vector2i(138, 180)
const KICK := Vector2(.94, .342)
const FINISH := 1.24
const LANDING := Vector2(.80, 1.075)
static var grains: MultiMesh

var capture: SubViewport
var sheet: Sprite2D
var stream: MultiMeshInstance2D
var burst: Node2D
var rerouted: Array[CanvasItem] = []
var elapsed := 0.
var frozen := false

static func field() -> MultiMesh:
  if not grains:
    grains = MultiMesh.new()
    grains.transform_format = MultiMesh.TRANSFORM_2D
    var quad := QuadMesh.new()
    quad.size = Vector2(2, 2)
    grains.mesh = quad
    grains.instance_count = GRID.x * GRID.y
    grains.custom_aabb = AABB(Vector3(-800,-1000,-1), Vector3(3600,2600,2))
    for i in grains.instance_count:
      grains.set_instance_transform_2d(i, Transform2D.IDENTITY)
  return grains

static func material_for(shader: Shader) -> ShaderMaterial:
  var mat := ShaderMaterial.new()
  mat.shader = shader
  mat.set_shader_parameter("bounds", SIZE)
  mat.set_shader_parameter("kick_axis", KICK.normalized())
  return mat

func start(card: Control, fx: Sand) -> void:
  transform = card.get_transform()
  capture = SubViewport.new()
  capture.size = Vector2i(SIZE * 2.)
  capture.gui_disable_input = true
  capture.transparent_bg = true
  capture.disable_3d = true
  capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
  add_child(capture)
  var source := Node2D.new()
  capture.add_child(source)
  source.position = SIZE
  source.scale = Vector2.ONE * 2.
  stream = MultiMeshInstance2D.new()
  stream.multimesh = field()
  stream.material = material_for(Grains)
  stream.material.set_shader_parameter("grid", Vector2(GRID))
  stream.material.set_shader_parameter("print_tex", capture.get_texture())
  add_child(stream)
  sheet = Sprite2D.new()
  sheet.texture = capture.get_texture()
  sheet.material = material_for(Sheet)
  add_child(sheet)
  # Only route drawing, keeping input, transforms and node ownership intact.
  route(card.get_node("%CardContainer"), source)
  burst = Node2D.new()
  add_child(burst)
  route(fx.cloud, burst)
  route(fx.burst_mesh, burst)

func route(item: CanvasItem, canvas: CanvasItem) -> void:
  RenderingServer.canvas_item_set_parent(item.get_canvas_item(), canvas.get_canvas_item())
  rerouted.append(item)

func advance(time: float, target: Vector2) -> void:
  elapsed = time
  if time >= .19 and not frozen:
    capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
    frozen = true
  sheet.material.set_shader_parameter("age", time)
  stream.material.set_shader_parameter("age", time)
  stream.material.set_shader_parameter("target", transform.affine_inverse() * target)
  stream.material.set_shader_parameter("arc", minf(680., position.y * 1.05) / scale.y)
  sheet.visible = time < .70
  stream.visible = time < FINISH
  # A short spray of grit marks contact. Cut it off before the return gust.
  burst.scale = Vector2.ONE * .51
  var contact := maxf(0., time-Sand.STRIKE)
  burst.position = Sand.CONTACT * .49 + KICK * (33.*(1.-exp(-31.*contact)) + 238.*contact)
  burst.modulate.a = 1. - smoothstep(.096,.181,time)

func restore() -> void:
  for item in rerouted:
    if is_instance_valid(item) and item.get_parent() is CanvasItem:
      RenderingServer.canvas_item_set_parent(item.get_canvas_item(), item.get_parent().get_canvas_item())
  rerouted.clear()
  hide()

func _exit_tree() -> void:
  restore()
