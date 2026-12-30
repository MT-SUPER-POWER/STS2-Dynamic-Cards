extends MeshInstance2D

# Both layers enabled only. Route this card's draw commands into a transparent
# texture. The scene tree, mouse targets, visibility and stock materials stay
# intact. A screen read would also pick up the other cards in a fanned hand.
const Split := preload("res://Sts2DynamicCards/wound/split.gdshader")
const SIZE := Vector2i(384, 512)
static var _paper: QuadMesh
static var _ink: ShaderMaterial
var capture: SubViewport
var printing := false
var _origin: Node2D
var _body: Control
var _density := 0

func _init(body: Control) -> void:
  _body = body
  hide()
  if not _paper:
    _paper = QuadMesh.new()
    _paper.size = Vector2(458, 556)
    _ink = ShaderMaterial.new()
    _ink.shader = Split
  mesh = _paper
  material = _ink
  capture = SubViewport.new()
  capture.disable_3d = true
  capture.gui_disable_input = true
  capture.transparent_bg = true
  capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
  add_child(capture)
  _origin = Node2D.new()
  capture.add_child(_origin)
  texture = capture.get_texture()

func pose(pulse: Vector4, motion: Vector4, lift: Vector4, contact: Vector4) -> void:
  if not is_inside_tree() or not is_instance_valid(_body) or not _body.is_inside_tree():
    return
  # Use hysteresis so hovering around the resolution boundary doesn't
  # recreate a render target every frame. A hand card normally stays at 1x.
  var zoom := _body.get_global_transform().x.length()
  var resize := _density == 0 or (zoom > 1.2 and _density == 1) or (zoom < .9 and _density == 2)
  if resize:
    _density = 2 if zoom > 1.2 else 1
    capture.size = SIZE * _density
  var local := _body.get_transform()
  if is_zero_approx(local.determinant()):
    release()
    return
  if transform != local or not printing or resize:
    transform = local
    var basis := Transform2D(0., Vector2.ONE * _density, 0., Vector2(capture.size) * .5)
    _origin.transform = basis * local.affine_inverse()
  if not printing:
    # Change our own drawing parent first, otherwise the sheet would be
    # sampling itself. Both items continue to inherit NCard's tint and clip.
    RenderingServer.canvas_item_set_parent(get_canvas_item(), _body.get_parent().get_canvas_item())
    RenderingServer.canvas_item_set_draw_index(get_canvas_item(), _body.get_index())
    RenderingServer.canvas_item_set_parent(_body.get_canvas_item(), _origin.get_canvas_item())
    # UPDATE_WHEN_VISIBLE waits for the first texture lookup, which makes
    # the entire card disappear for one frame. frame.gd explicitly suspends
    # the target on cull, and release() always disables it.
    capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    printing = true
    show()
  set_instance_shader_parameter("pulse", pulse)
  set_instance_shader_parameter("motion", motion)
  set_instance_shader_parameter("lift", lift)
  set_instance_shader_parameter("contact", contact)

func release() -> void:
  if not printing:
    return
  printing = false
  hide()
  capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
  if is_instance_valid(_body) and _body.is_inside_tree() and _body.get_parent() is CanvasItem:
    RenderingServer.canvas_item_set_parent(_body.get_canvas_item(), _body.get_parent().get_canvas_item())
  if is_inside_tree() and get_parent() is CanvasItem:
    RenderingServer.canvas_item_set_parent(get_canvas_item(), get_parent().get_canvas_item())

func _exit_tree() -> void:
  release()
