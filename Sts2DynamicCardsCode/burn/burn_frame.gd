extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Boil := preload("res://Sts2DynamicCards/burn/boil.gdshader")
const Flames := preload("res://Sts2DynamicCards/burn/flames.gdshader")
const GlowsShader := preload("res://Sts2DynamicCards/burn/burn_glows.gdshader")
const DiamondsShader := preload("res://Sts2DynamicCards/burn/burn_diamonds.gdshader")
const PEAK := 0.085
const DURATION := 0.94
const BOUNDS := AABB(Vector3(-220.0, -280.0, -1.0), Vector3(440.0, 560.0, 2.0))

static var _smoke_texture: Texture2D
static var _glows_full: MultiMesh
static var _glows_frame: MultiMesh
static var _diamonds_full: ArrayMesh
static var _diamonds_frame: ArrayMesh

var elapsed := DURATION
var beats := Vector2.ZERO
var glows_fx: ShaderMaterial
var diamonds_fx: ShaderMaterial

static func _spark_items(with_art: bool) -> Array[Vector2]:
  var items: Array[Vector2] = []
  for i in 36:
    items.append(Vector2(0.0, float(i)))
  if with_art:
    for i in 8:
      items.append(Vector2(1.0, float(i)))
    for i in 21:
      items.append(Vector2(2.0, float(i)))
  return items

static func _build_glows(with_art: bool) -> MultiMesh:
  var items := _spark_items(with_art)
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_custom_data = true
  var quad := QuadMesh.new()
  quad.size = Vector2(2.0, 2.0)
  mesh.mesh = quad
  mesh.instance_count = items.size()
  mesh.custom_aabb = BOUNDS
  for idx in items.size():
    mesh.set_instance_transform_2d(idx, Transform2D.IDENTITY)
    mesh.set_instance_custom_data(idx, Color(items[idx].x, items[idx].y, 0.0, 0.0))
  return mesh

static func _build_diamonds(with_art: bool) -> ArrayMesh:
  var items := _spark_items(with_art)
  var verts := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()
  for it in items:
    var base := verts.size()
    for c in 4:
      verts.append(Vector2.ZERO)
      custom.append_array(PackedFloat32Array([it.x, it.y, float(c), 0.0]))
    indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = verts
  data[Mesh.ARRAY_CUSTOM0] = custom
  data[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  mesh.custom_aabb = BOUNDS
  return mesh

func bind(target: TextureRect) -> void:
  setup(target, "burn", Boil, Flames)
  if not show_frame:
    return
  if _smoke_texture == null:
    _smoke_texture = load("res://images/vfx/noise_cloud_seamless.png")
  rim.set_shader_parameter("smoke", _smoke_texture)

  var with_art := surface != null
  if with_art:
    if _glows_full == null:
      _glows_full = _build_glows(true)
      _diamonds_full = _build_diamonds(true)
  else:
    if _glows_frame == null:
      _glows_frame = _build_glows(false)
      _diamonds_frame = _build_diamonds(false)

  # Pass 1: spark glows share one additive MultiMesh draw call.
  glows_fx = ShaderMaterial.new()
  glows_fx.shader = GlowsShader
  var glows := MultiMeshInstance2D.new()
  glows.multimesh = _glows_full if with_art else _glows_frame
  glows.texture = light
  glows.material = glows_fx
  add_child(glows)

  # Pass 2: spark diamonds share one additive ArrayMesh draw call.
  diamonds_fx = ShaderMaterial.new()
  diamonds_fx.shader = DiamondsShader
  var diamonds := MeshInstance2D.new()
  diamonds.mesh = _diamonds_full if with_art else _diamonds_frame
  diamonds.material = diamonds_fx
  add_child(diamonds)

func pose(clock: float, age: float, enabled: bool) -> void:
  elapsed = minf(age, DURATION)
  var flash := smoothstep(0.0, PEAK, elapsed) * (1.0 - smoothstep(PEAK, DURATION, elapsed))
  update_layers(clock, flash, enabled)
  if not enabled:
    return
  beats = Vector2(clock * .51, clock * .56 + .49)
  if surface:
    portrait_fx.set_shader_parameter("beats", beats)
    portrait_fx.set_shader_parameter("wave", smoothstep(0.0, 0.59, elapsed))
  if show_frame:
    glows_fx.set_shader_parameter("phase", time)
    glows_fx.set_shader_parameter("surge", surge)
    glows_fx.set_shader_parameter("elapsed", elapsed)
    glows_fx.set_shader_parameter("beats", beats)
    diamonds_fx.set_shader_parameter("phase", time)
    diamonds_fx.set_shader_parameter("surge", surge)
    diamonds_fx.set_shader_parameter("elapsed", elapsed)
    diamonds_fx.set_shader_parameter("beats", beats)
