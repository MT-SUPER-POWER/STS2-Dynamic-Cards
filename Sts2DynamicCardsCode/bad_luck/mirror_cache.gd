extends Node

# Shared static asset cache and one-shot baker for BadLuck's static mask
# (PrintGuides) and cleaned portrait (CleanPrint + Silvering).
# Eliminates 2 redundant 1000x760 SubViewports per card: bakes once into
# shared static textures on the SceneTree root, converts them to pure
# ImageTextures on GPU backends, and frees the temporary baker SubViewports.
const Guides := preload("res://Sts2DynamicCardsCode/bad_luck/print_guides.gd")
const Silvering := preload("res://Sts2DynamicCardsCode/bad_luck/silvering.gd")
const CleanPrint := preload("res://Sts2DynamicCards/bad_luck/reflection.gdshader")
const ART_PATH := "res://images/packed/card_portraits/curse/bad_luck.png"
const ROOM_PATH := "res://images/rooms/glory/glory_00.png"

static var _art: Texture2D
static var _room: Texture2D
static var _mask: Texture2D
static var _background: Texture2D
static var _baked := false
static var _baker: Node
static var _listeners: Array[WeakRef] = []

var _mask_vp: SubViewport
var _bg_vp: SubViewport
var _ticks := 0

static func art() -> Texture2D:
  if _art == null:
    _art = load(ART_PATH) as Texture2D
  return _art

static func room() -> Texture2D:
  if _room == null:
    _room = load(ROOM_PATH) as Texture2D
  return _room

static func ensure(listener: Object = null) -> void:
  var paint := art()
  if _baked and _mask != null and _background != null:
    return
  if listener != null:
    _listeners.append(weakref(listener))
  if is_instance_valid(_baker) and not _baker.is_queued_for_deletion():
    return
  var baker := new()
  baker.name = "Sts2BadLuckSharedCache"
  _baker = baker
  baker._setup(paint)
  var tree := Engine.get_main_loop() as SceneTree
  if tree and tree.root:
    if tree.root.is_node_ready():
      tree.root.add_child(baker)
    else:
      tree.root.add_child.call_deferred(baker)

static func mask() -> Texture2D:
  ensure()
  return _mask

static func background() -> Texture2D:
  ensure()
  return _background

func _setup(paint: Texture2D) -> void:
  var dimensions := Vector2i(paint.get_size()) if paint else Vector2i(1000, 760)
  _bg_vp = SubViewport.new()
  _bg_vp.size = dimensions
  _bg_vp.disable_3d = true
  _bg_vp.transparent_bg = true
  _bg_vp.gui_disable_input = true
  _bg_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
  add_child(_bg_vp)

  _mask_vp = SubViewport.new()
  _mask_vp.size = dimensions
  _mask_vp.disable_3d = true
  _mask_vp.transparent_bg = true
  _mask_vp.gui_disable_input = true
  _mask_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
  _bg_vp.add_child(_mask_vp)
  _mask_vp.add_child(Guides.new())

  var restore := ShaderMaterial.new()
  restore.shader = CleanPrint
  restore.set_shader_parameter("painting", paint)
  restore.set_shader_parameter("guides", _mask_vp.get_texture())
  var rect := ColorRect.new()
  rect.size = Vector2(dimensions)
  rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rect.material = restore
  _bg_vp.add_child(rect)
  _bg_vp.add_child(Silvering.new())

  _mask = _mask_vp.get_texture()
  _background = _bg_vp.get_texture()

func _process(_delta: float) -> void:
  _ticks += 1
  if _ticks == 1:
    # Ensure background samples the finished mask on every graphics backend.
    _bg_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    return
  if _ticks < 3:
    return
  if DisplayServer.get_name() == "headless":
    _mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    _bg_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    set_process(false)
    return
  var mask_img := _mask_vp.get_texture().get_image()
  var bg_img := _bg_vp.get_texture().get_image()
  if mask_img == null or mask_img.is_empty() or bg_img == null or bg_img.is_empty():
    set_process(false)
    return
  _mask = ImageTexture.create_from_image(mask_img)
  _background = ImageTexture.create_from_image(bg_img)
  _baked = true
  var remaining := _listeners.duplicate()
  _listeners.clear()
  for ref in remaining:
    var target: Object = ref.get_ref()
    if target != null and is_instance_valid(target) and target.has_method("_on_shared_cache_baked"):
      target.call("_on_shared_cache_baked", _mask, _background)
  _mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
  _bg_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
  _baker = null
  queue_free()
