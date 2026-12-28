extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Helmet := preload("res://Sts2DynamicCards/dazed/helmet.gdshader")
const Silk := preload("res://Sts2DynamicCards/dazed/silk.gdshader")
const FlockShader := preload("res://Sts2DynamicCards/dazed/flock.gdshader")
const GlowsShader := preload("res://Sts2DynamicCards/dazed/glows.gdshader")
const DURATION := 1.47
const FLOCK := 5
const TRAIL_STEPS := 13
const BOUNDS := AABB(Vector3(-240.0, -280.0, -1.0), Vector3(480.0, 560.0, 2.0))
const WING := [
  Vector2(0,0), Vector2(3,-6), Vector2(10,-11), Vector2(17,-13),
  Vector2(15,-5), Vector2(10,-1), Vector2(5,0)
]
const WING_TIP := [false, false, true, true, false, false, false]
const WING_TRIS := [
  0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6
]
const TAIL := [
  Vector2(0,0), Vector2(6,-1), Vector2(12,1), Vector2(9,6),
  Vector2(5,9), Vector2(2,6)
]
const TAIL_TIP := [false, false, false, true, false, false]
const TAIL_TRIS := [
  0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5
]
const CORE_HEX := [
  Vector2(1.0, 0.0), Vector2(0.5, 0.8660254), Vector2(-0.5, 0.8660254),
  Vector2(-1.0, 0.0), Vector2(-0.5, -0.8660254), Vector2(0.5, -0.8660254)
]
const CORE_TRIS := [0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5]

static var _mesh_full: ArrayMesh
static var _mesh_frame: ArrayMesh
static var _glows_full: MultiMesh
static var _glows_frame: MultiMesh

var turn := 0.0
var flow := 0.0
var glows_fx: ShaderMaterial
var flock_fx: ShaderMaterial

static func _append_butterfly(
  verts: PackedVector2Array, uvs: PackedVector2Array,
  custom: PackedFloat32Array, indices: PackedInt32Array,
  kind: float, id_or_side: float
) -> void:
  for side: int in [-1, 1]:
    var wing_base := verts.size()
    for k in WING.size():
      verts.append(WING[k])
      uvs.append(Vector2(float(side), 1.0 if WING_TIP[k] else 0.0))
      custom.append_array(PackedFloat32Array([kind, id_or_side, 0.0, 0.0]))
    for idx: int in WING_TRIS:
      indices.append(wing_base + idx)
    var tail_base := verts.size()
    for k in TAIL.size():
      verts.append(TAIL[k])
      uvs.append(Vector2(float(side), 1.0 if TAIL_TIP[k] else 0.0))
      custom.append_array(PackedFloat32Array([kind, id_or_side, 0.0, 0.0]))
    for idx: int in TAIL_TRIS:
      indices.append(tail_base + idx)
  var core_base := verts.size()
  for v: Vector2 in CORE_HEX:
    verts.append(v)
    uvs.append(Vector2(0.0, 1.0))
    custom.append_array(PackedFloat32Array([kind, id_or_side, 1.0, 0.0]))
  for idx: int in CORE_TRIS:
    indices.append(core_base + idx)

static func _build_flock_mesh(with_orbit: bool) -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()

  if with_orbit:
    for i in FLOCK:
      var base := verts.size()
      for j in TRAIL_STEPS:
        for edge_sign: float in [-1.0, 0.0, 1.0]:
          verts.append(Vector2.ZERO)
          uvs.append(Vector2(float(j), edge_sign))
          custom.append_array(PackedFloat32Array([0.0, float(i), 0.0, 0.0]))
        if j > 0:
          var k := base + (j - 1) * 3
          indices.append_array(PackedInt32Array([
            k, k + 1, k + 4, k, k + 4, k + 3,
            k + 1, k + 2, k + 5, k + 1, k + 5, k + 4
          ]))
      _append_butterfly(verts, uvs, custom, indices, 1.0, float(i))

  for side: int in [-1, 1]:
    _append_butterfly(verts, uvs, custom, indices, 2.0, float(side))

  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = verts
  data[Mesh.ARRAY_TEX_UV] = uvs
  data[Mesh.ARRAY_CUSTOM0] = custom
  data[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  mesh.custom_aabb = BOUNDS
  return mesh

static func _build_glows_mesh(with_orbit: bool) -> MultiMesh:
  var items: Array[Color] = []
  if with_orbit:
    for i in FLOCK:
      for j in TRAIL_STEPS:
        if j % 2:
          items.append(Color(0.0, float(i), float(j), 0.0))
      items.append(Color(1.0, float(i), 0.0, 0.0))
  for side: int in [-1, 1]:
    items.append(Color(2.0, float(side), 0.0, 0.0))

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
    mesh.set_instance_custom_data(idx, items[idx])
  return mesh

func bind(target: TextureRect) -> void:
  setup(target, "dazed", Helmet, Silk)
  if not show_frame:
    return
  var with_orbit := surface != null
  if with_orbit:
    if _mesh_full == null:
      _mesh_full = _build_flock_mesh(true)
      _glows_full = _build_glows_mesh(true)
  else:
    if _mesh_frame == null:
      _mesh_frame = _build_flock_mesh(false)
      _glows_frame = _build_glows_mesh(false)

  # Pass 1: glows and dust motes share one additive MultiMesh draw call.
  glows_fx = ShaderMaterial.new()
  glows_fx.shader = GlowsShader
  var glows := MultiMeshInstance2D.new()
  glows.multimesh = _glows_full if with_orbit else _glows_frame
  glows.texture = light
  glows.material = glows_fx
  add_child(glows)

  # Pass 2: all trails and butterflies share one additive ArrayMesh draw call.
  flock_fx = ShaderMaterial.new()
  flock_fx.shader = FlockShader
  var flock := MeshInstance2D.new()
  flock.mesh = _mesh_full if with_orbit else _mesh_frame
  flock.material = flock_fx
  add_child(flock)

func pose(clock: float, age: float, enabled: bool) -> void:
  var progress := smoothstep(0.0, DURATION, age)
  turn = TAU * progress
  update_layers(clock, 4.0 * progress * (1.0 - progress), enabled)
  if not enabled:
    return
  # Both ends of the painted streamers travel with the helmet. Pass their
  # motion to the outer arcs in card coordinates (four portrait pixels per unit).
  flow = clock * 1.12 + turn
  var tilt := .061 * sin(clock * 2.65) + .027 * sin(clock * 4.1) + .13 * surge * sin(turn * 1.5)
  var bob := 1.75 * sin(clock * 3.7) + 3.25 * surge
  if surface:
    portrait_fx.set_shader_parameter("flow", flow)
    portrait_fx.set_shader_parameter("tilt", tilt)
    portrait_fx.set_shader_parameter("bob", bob)
  if show_frame:
    rim.set_shader_parameter("flow", flow)
    rim.set_shader_parameter("tilt", tilt)
    rim.set_shader_parameter("bob", bob)
    glows_fx.set_shader_parameter("phase", time)
    glows_fx.set_shader_parameter("flow", flow)
    glows_fx.set_shader_parameter("surge", surge)
    flock_fx.set_shader_parameter("phase", time)
    flock_fx.set_shader_parameter("flow", flow)
    flock_fx.set_shader_parameter("surge", surge)
