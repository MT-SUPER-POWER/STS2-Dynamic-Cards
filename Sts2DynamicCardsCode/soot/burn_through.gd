extends Node2D

const Paper := preload("res://Sts2DynamicCards/soot/burn_through.gdshader")
const Sparks := preload("res://Sts2DynamicCards/soot/fly_ash.gdshader")
const DURATION := 1.36
const SHEET_SIZE := 512

var elapsed := 0.0
var speed := 1.0
var released := false
var sheet: Sprite2D
var embers: MultiMeshInstance2D
var capture: SubViewport
var _body: CanvasItem
var _native: CanvasItem
var _native_tint: Color
var _muted: Array[CanvasItem] = []

# v0.115.0 has two different exhaust scenes. Operate only on this VFX
# instance. A changed scene hierarchy falls back to the vanilla effect.
func mount(card: Control, vfx: Control, quick: bool, noise: Texture2D, seed_value: float) -> bool:
  _body = card.get_node_or_null("%CardContainer")
  if not _body or _body.get_parent() != card:
    return false
  var source: SubViewport
  if quick:
    if not _body.is_ancestor_of(vfx) or not vfx.is_inside_tree():
      return false
    top_level = true
    capture = SubViewport.new()
    capture.transparent_bg = true
    capture.disable_3d = true
    capture.gui_disable_input = true
    var density := clampi(ceili(card.get_global_transform().x.length()),1,2)
    capture.size = Vector2i.ONE * SHEET_SIZE * density
    capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    add_child(capture)
    var origin := Node2D.new()
    origin.position = Vector2(capture.size) * .5
    origin.scale = Vector2.ONE * density
    capture.add_child(origin)
    source = capture
    _mute(vfx.get_node_or_null("card_mask"))
    _mute(vfx.get_node_or_null("vfx_particles"))
  else:
    source = vfx.get_node_or_null("SubViewportContainer/SubViewport") as SubViewport
    if not source or not source.is_ancestor_of(card):
      return false
    # Keep the native progress curve, RNG, audio and lifetime. Only the
    # container's own display is replaced. Its viewport still draws the card.
    _native = source.get_parent()
    _native_tint = _native.modulate
    _native.modulate.a = 0.0
    _mute(vfx.get_node_or_null("vfx_container"))
  sheet = Sprite2D.new()
  sheet.texture = source.get_texture()
  sheet.scale = Vector2.ONE * float(SHEET_SIZE) / Vector2(source.size)
  sheet.material = _material(Paper, noise, seed_value)
  add_child(sheet)
  var batch := MultiMesh.new()
  batch.transform_format = MultiMesh.TRANSFORM_2D
  batch.mesh = QuadMesh.new()
  batch.mesh.size = Vector2(2,2)
  batch.instance_count = 132
  batch.custom_aabb = AABB(Vector3(-242,-401,-1),Vector3(484,700,2))
  for i in batch.instance_count:
    batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
  embers = MultiMeshInstance2D.new()
  embers.multimesh = batch
  embers.material = _material(Sparks, noise, seed_value)
  add_child(embers)
  vfx.add_child(self)
  if quick:
    global_transform = card.get_global_transform()
    # Only route draw commands. Keep every node, input target, transform
    # and script in its original tree. The screen behind never enters it.
    RenderingServer.canvas_item_set_parent(_body.get_canvas_item(), capture.get_child(0).get_canvas_item())
  return true

func _material(shader: Shader, noise: Texture2D, seed_value: float) -> ShaderMaterial:
  var result := ShaderMaterial.new()
  result.shader = shader
  result.set_shader_parameter("cloud", noise)
  result.set_shader_parameter("variant", seed_value)
  return result

func _mute(item: CanvasItem) -> void:
  if item and item.visible:
    item.hide()
    _muted.append(item)

func _restore_body() -> void:
  if is_instance_valid(_body) and _body.get_parent() is CanvasItem and _body.is_inside_tree():
    RenderingServer.canvas_item_set_parent(_body.get_canvas_item(), _body.get_parent().get_canvas_item())
  _body = null

# QuickVfx moves from the card to the combat UI before recycling the
# card. Hold the last GPU frame through that move, with no CPU readback.
func _exit_tree() -> void:
  if capture and not released:
    capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _restore_body()
    released = true

func cancel() -> void:
  if released or is_queued_for_deletion():
    return
  if capture:
    _restore_body()
  if is_instance_valid(_native):
    _native.modulate = _native_tint
  for item in _muted:
    if is_instance_valid(item):
      item.show()
  hide()
  queue_free()

func _process(delta: float) -> void:
  advance(delta)

func advance(delta: float) -> void:
  if capture:
    global_transform = get_parent().get_global_transform()
  elapsed += delta * speed
  sheet.material.set_shader_parameter("elapsed", elapsed)
  embers.material.set_shader_parameter("elapsed", elapsed)
  if elapsed >= DURATION:
    hide()
    queue_free()
