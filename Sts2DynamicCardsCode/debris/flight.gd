extends Node2D

# Animate only the actual, paid copy after it reaches the Exhaust pile.
# The game continues to own the source viewport, card, audio and cleanup.
const Ablation := preload("res://Sts2DynamicCards/debris/ablation.gdshader")
const Exhaust := preload("res://Sts2DynamicCards/debris/exhaust.gdshader")
const DURATION := 1.35
var sheet: Sprite2D
var fire: ColorRect
var hero: MeshInstance2D
var field: MeshInstance2D
var sparks: MultiMeshInstance2D
var _sheet_mat: ShaderMaterial
var _fire_mat: ShaderMaterial
var _hero_mat: ShaderMaterial
var _field_mat: ShaderMaterial
var _sparks_mat: ShaderMaterial
var heading := Vector2.UP
var origin := Vector2.ZERO
var start := Vector2.ZERO
var phase := 0.
var elapsed := 0.
var speed := 1.
var _native: CanvasItem
var _particles: CanvasItem
var _tint := Color.WHITE

func mount(fx, vfx: Control, quick: bool) -> bool:
  var source := vfx.get_node_or_null("SubViewportContainer/SubViewport") as SubViewport
  if not source or not source.is_ancestor_of(fx.view):
    return false
  var size: Vector2 = fx.view.scale.abs()
  if minf(size.x,size.y)<.01:
    return false
  # v0.115.0 PlayAnimation writes SelfModulate while advancing its own
  # erosion mask. Only mute that output if both layers are ours.
  var texture: Texture2D
  if fx.show_art and fx.show_frame:
    _native = source.get_parent()
    _tint = _native.modulate
    _native.modulate.a = 0.
    var dust := vfx.get_node_or_null("vfx_container") as CanvasItem
    if dust and dust.visible:
      _particles = dust
      dust.hide()
    texture = source.get_texture()
  scale = size
  vfx.add_child(self)
  if quick:
    var length = vfx.get("_exhaustDuration")
    speed = DURATION / (float(length) if length is float and length>.0 else .4)
  setup(fx,texture,Vector2(512.,512.)/size)
  return true

func _copy(node: MeshInstance2D) -> MeshInstance2D:
  var copy := MeshInstance2D.new()
  copy.mesh = node.mesh
  copy.material = node.material.duplicate()
  add_child(copy)
  return copy

func setup(fx, texture: Texture2D, dimensions: Vector2) -> void:
  fx.motion.sync_idle()
  heading = fx.heading
  phase = fx.motion.clock
  var bolt: Vector4 = fx.motion.bodies[fx.motion.SCREW]
  origin = Vector2(bolt.x,bolt.y)
  start = position
  if texture:
    fire = ColorRect.new()
    fire.position = Vector2(-440,-420)
    fire.size = Vector2(860,1040)
    fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _fire_mat = ShaderMaterial.new()
    _fire_mat.shader = Exhaust
    _fire_mat.set_shader_parameter("heading",heading)
    _fire_mat.set_shader_parameter("load_jet",1.)
    fire.material = _fire_mat
    add_child(fire)
    sheet = Sprite2D.new()
    sheet.texture = texture
    sheet.scale = dimensions/texture.get_size()
    _sheet_mat = ShaderMaterial.new()
    _sheet_mat.shader = Ablation
    _sheet_mat.set_shader_parameter("heading",heading)
    _sheet_mat.set_shader_parameter("dimensions",dimensions)
    _sheet_mat.set_shader_parameter("load_jet",1.)
    sheet.material = _sheet_mat
    add_child(sheet)
  if fx.show_frame:
    field = _copy(fx.edge)
    _field_mat = field.material
    _field_mat.set_shader_parameter("gpu_idle",false)
    _field_mat.set_shader_parameter("bodies",fx.motion._rim)
    _field_mat.set_shader_parameter("axes",fx.motion._axes)
    _field_mat.set_shader_parameter("heading",heading)
  if fx.show_art:
    hero = _copy(fx.art)
    _hero_mat = hero.material
    _hero_mat.set_shader_parameter(&"gpu_idle",false)
    _hero_mat.set_shader_parameter(&"pose",fx.motion._bodies)
    _hero_mat.set_shader_parameter(&"heading",heading)
    _hero_mat.set_shader_parameter(&"state",Vector2(phase,1.36))
  sparks = MultiMeshInstance2D.new()
  sparks.multimesh = fx.sparks.multimesh
  _sparks_mat = fx.sparks.material.duplicate()
  _sparks_mat.set_shader_parameter(&"gpu_idle",false)
  _sparks_mat.set_shader_parameter(&"heading",heading)
  sparks.material = _sparks_mat
  add_child(sparks)
  fx.depart()
  advance(0.)

func _process(delta: float) -> void:
  advance(delta*speed)
  if elapsed>=DURATION:
    queue_free()

func advance(delta: float) -> void:
  elapsed += delta
  var t := elapsed
  if sheet:
    sheet.visible = t<.64
    if sheet.visible:
      _sheet_mat.set_shader_parameter("age",t)
    fire.visible = t<.98
    if fire.visible:
      var core := origin.lerp(Vector2(-8.,21.),smoothstep(.0,.42,t))
      core += heading*(8.*t+734.*pow(maxf(0.,t-.293),2.))
      _fire_mat.set_shader_parameter("age",t)
      _fire_mat.set_shader_parameter("clock",phase+t)
      _fire_mat.set_shader_parameter("screw",core)
    position = start+heading*scale*(34.*smoothstep(.0,.48,t)+38.*t)
  if hero:
    hero.visible = t<.91
    if hero.visible:
      _hero_mat.set_shader_parameter(&"flight",t)
      _hero_mat.set_shader_parameter(&"state",Vector2(phase+t,1.36))
  if field:
    field.visible = t<.73
    if field.visible:
      _field_mat.set_shader_parameter(&"flight",t)
  _sparks_mat.set_shader_parameter(&"flight",t)
  _sparks_mat.set_shader_parameter(&"spark_state",Vector3(phase+t,1.36,0.))

func cancel() -> void:
  if is_instance_valid(_native):
    _native.modulate = _tint
  if is_instance_valid(_particles):
    _particles.show()
  hide()
  queue_free()
