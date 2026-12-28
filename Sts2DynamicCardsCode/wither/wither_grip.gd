extends Node2D

# Landmarks in the 1000 x 760 Wither illustrations in the mounted game pack.
# Rows run from the wrist to the three knuckles. The thumb stays behind the card.
const JOINTS := [
  [Vector2(486, 391), Vector2(437, 260), Vector2(401, 195), Vector2(381, 145)],
  [Vector2(457, 421), Vector2(356, 289), Vector2(308, 237), Vector2(242, 177)],
  [Vector2(444, 449), Vector2(327, 338), Vector2(277, 294), Vector2(215, 233)],
  [Vector2(435, 467), Vector2(308, 391), Vector2(242, 367), Vector2(199, 348)],
]
const NAILS := [Vector2(344, 69), Vector2(201, 120), Vector2(183, 198), Vector2(169, 313)]
const TALONS := [Vector2(332, 60), Vector2(179, 116), Vector2(175, 197), Vector2(165, 322)]
const PROFILE := [0.0, 0.53, 0.86, 1.0, 1.29, 1.74, 2.0, 2.30, 2.78, 3.0, 3.27, 3.70, 4.0]
const DARK_SIDE := [20, 17, 19, 26, 21, 20, 25, 18, 20, 26, 17, 10, 1]
const LIT_SIDE := [22, 19, 21, 30, 26, 25, 30, 24, 25, 28, 22, 13, 1]
const RADII := [
  [6.5, 7.2, 8.1, 9.0, 7.6, 7.1, 8.1, 6.8, 6.6, 7.4, 6.8, 5.9, 3.1],
  [5.1, 4.1, 5.3, 8.8, 5.2, 4.7, 7.8, 4.5, 4.4, 6.9, 5.8, 5.0, 2.3],
  [4.9, 3.5, 4.4, 8.1, 4.2, 3.9, 7.3, 3.9, 3.7, 6.6, 4.5, 2.0, 0.15],
]
const ROWS := 13
const DIGIT_COUNT := 4
const ART_SIZE := Vector2(1000, 760)
const BOUNDS := AABB(Vector3(-210.0, -260.0, -1.0), Vector3(420.0, 520.0, 2.0))
const GRIP_SHADER := preload("res://Sts2DynamicCards/wither/wither_grip.gdshader")
const UNDER_SHADER := preload("res://Sts2DynamicCards/wither/wither_grip_under.gdshader")

static var _shared_portraits: Array[Texture2D] = []
static var _shared_uv_sets: Array[PackedVector2Array] = []
static var _under_mesh: ArrayMesh
static var _wrist_mesh: ArrayMesh
static var _outline_mesh: ArrayMesh
static var _finger_meshes: Array[ArrayMesh] = []

var portraits: Array[Texture2D] = []
var uv_sets: Array[PackedVector2Array] = []
var clock := 0.0
var stage := 0
var surge := 0.0
var _applied_stage := -1

var _under_fx := ShaderMaterial.new()
var _skin_fx := ShaderMaterial.new()
var _wrist_node: MeshInstance2D
var _fingers_node: MeshInstance2D

static func _make_mesh(
  verts: PackedVector2Array, uvs: PackedVector2Array,
  custom: PackedFloat32Array, indices: PackedInt32Array
) -> ArrayMesh:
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

static func _compute_uvs(variant: int) -> PackedVector2Array:
  var result := PackedVector2Array()
  for i in DIGIT_COUNT:
    var joints: Array = JOINTS[i].duplicate()
    if variant == 2 and i == 3:
      joints[3] = Vector2(204, 341)
    joints.append(TALONS[i] if variant == 2 else NAILS[i])
    for row in ROWS:
      var j := mini(3, floori(PROFILE[row]))
      var p: Vector2 = joints[j].lerp(joints[j + 1], PROFILE[row] - j)
      var tangent: Vector2 = (joints[j + 1] - joints[j]).normalized()
      var normal := Vector2(-tangent.y, tangent.x)
      var scale_uv := 0.88 if i >= 2 else 1.0
      var extra := 0.0
      if PROFILE[row] <= 3.0:
        scale_uv *= RADII[variant][row] / RADII[0][row]
      elif variant == 2:
        scale_uv *= 0.66 if i < 2 else 0.48
      else:
        extra = 6.0
      result.append((p - normal * (DARK_SIDE[row] + extra) * scale_uv) / ART_SIZE)
      result.append((p + normal * (LIT_SIDE[row] + extra) * scale_uv) / ART_SIZE)
  return result

static func _build_under_mesh() -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()

  for side: int in [-1, 1]:
    var fs := float(side)
    # Cast shadows for all 4 fingers (kind 0).
    for digit in DIGIT_COUNT:
      var base := verts.size()
      for row in ROWS:
        for edge_sign: float in [-1.0, 1.0]:
          verts.append(Vector2.ZERO)
          uvs.append(Vector2(edge_sign, 0.0))
          custom.append_array(PackedFloat32Array([0.0, fs, float(digit), float(row)]))
        if row > 0:
          var k := base + (row - 1) * 2
          indices.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))

    # Stage-0 palm back fill (kind 1, 6 verts, 4 fan tris).
    var back_base := verts.size()
    for slot in 6:
      verts.append(Vector2.ZERO)
      uvs.append(Vector2.ZERO)
      custom.append_array(PackedFloat32Array([1.0, fs, float(slot), 0.0]))
    for j in range(1, 5):
      indices.append_array(PackedInt32Array([back_base, back_base + j, back_base + j + 1]))

    # Wrist outer rim ribbon (kind 2, 6 steps * 2 verts).
    var rim_base := verts.size()
    for k in 6:
      for rib_sign: float in [-1.0, 1.0]:
        verts.append(Vector2.ZERO)
        uvs.append(Vector2(rib_sign, 0.0))
        custom.append_array(PackedFloat32Array([2.0, fs, 0.0, float(k)]))
      if k > 0:
        var m := rim_base + (k - 1) * 2
        indices.append_array(PackedInt32Array([m, m + 1, m + 2, m + 1, m + 3, m + 2]))

  return _make_mesh(verts, uvs, custom, indices)

static func _build_outline_mesh() -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()

  for side: int in [-1, 1]:
    var fs := float(side)
    for digit in DIGIT_COUNT:
      for is_lit in [0.0, 1.0]:
        var base := verts.size()
        for row in ROWS:
          for rib_sign: float in [-1.0, 1.0]:
            verts.append(Vector2.ZERO)
            uvs.append(Vector2(rib_sign, is_lit))
            custom.append_array(PackedFloat32Array([3.0, fs, float(digit), float(row)]))
          if row > 0:
            var m := base + (row - 1) * 2
            indices.append_array(PackedInt32Array([m, m + 1, m + 2, m + 1, m + 3, m + 2]))

  return _make_mesh(verts, uvs, custom, indices)

static func _build_wrist_mesh() -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()
  var raw_uv := [
    Vector2(512, 373), Vector2(412, 394),
    Vector2(532, 411), Vector2(425, 457),
    Vector2(545, 449), Vector2(455, 500),
    Vector2(568, 489), Vector2(473, 540),
    Vector2(588, 546), Vector2(487, 590),
    Vector2(622, 590), Vector2(533, 643)
  ]

  for side: int in [-1, 1]:
    var fs := float(side)
    var base := verts.size()
    for j in 12:
      verts.append(Vector2.ZERO)
      uvs.append(raw_uv[j] / ART_SIZE)
      custom.append_array(PackedFloat32Array([0.0, fs, float(j), 0.0]))
    for row in 5:
      var k := base + row * 2
      indices.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))

  return _make_mesh(verts, uvs, custom, indices)

static func _build_fingers_mesh(uv_set: PackedVector2Array) -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()

  for side: int in [-1, 1]:
    var fs := float(side)
    for digit in DIGIT_COUNT:
      var base := verts.size()
      for row in ROWS:
        for e in 2:
          var uv_idx := (digit * ROWS + row) * 2 + e
          verts.append(Vector2.ZERO)
          uvs.append(uv_set[uv_idx])
          custom.append_array(PackedFloat32Array([1.0, fs, float(digit), float(row * 2 + e)]))
        if row > 0:
          var k := base + (row - 1) * 2
          indices.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))

  return _make_mesh(verts, uvs, custom, indices)

static func _ensure_shared() -> void:
  if not _shared_portraits.is_empty():
    return
  for n in RADII.size():
    _shared_portraits.append(load("res://images/packed/card_portraits/status/wither%d.png" % (n + 1)))
    var uv_set := _compute_uvs(n)
    _shared_uv_sets.append(uv_set)
    _finger_meshes.append(_build_fingers_mesh(uv_set))
  _under_mesh = _build_under_mesh()
  _wrist_mesh = _build_wrist_mesh()
  _outline_mesh = _build_outline_mesh()

func _ready() -> void:
  _ensure_shared()
  portraits = _shared_portraits
  uv_sets = _shared_uv_sets
  texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

  _under_fx.shader = UNDER_SHADER
  _skin_fx.shader = GRIP_SHADER

  # Pass 1: cast shadows, stage-0 palm fill and wrist edge ribbons.
  var under_node := MeshInstance2D.new()
  under_node.mesh = _under_mesh
  under_node.material = _under_fx
  add_child(under_node)

  # Pass 2: both wrists (textured).
  _wrist_node = MeshInstance2D.new()
  _wrist_node.mesh = _wrist_mesh
  _wrist_node.material = _skin_fx
  add_child(_wrist_node)

  # Pass 3: finger outline ribbons.
  var outlines_node := MeshInstance2D.new()
  outlines_node.mesh = _outline_mesh
  outlines_node.material = _under_fx
  add_child(outlines_node)

  # Pass 4: all fingers across both hands (textured).
  _fingers_node = MeshInstance2D.new()
  _fingers_node.material = _skin_fx
  add_child(_fingers_node)

  _apply_stage(0)

func _apply_stage(next_stage: int) -> void:
  _applied_stage = next_stage
  _under_fx.set_shader_parameter("stage", next_stage)
  _skin_fx.set_shader_parameter("stage", next_stage)
  var tex := portraits[next_stage]
  _wrist_node.texture = tex
  _fingers_node.texture = tex
  _fingers_node.mesh = _finger_meshes[next_stage]

func pose(time: float, level: int, age: float) -> void:
  clock = time
  stage = clampi(level, 0, RADII.size() - 1)
  surge = age
  if stage != _applied_stage:
    _apply_stage(stage)
  _under_fx.set_shader_parameter("phase", clock)
  _under_fx.set_shader_parameter("surge", surge)
  _skin_fx.set_shader_parameter("phase", clock)
  _skin_fx.set_shader_parameter("surge", surge)
