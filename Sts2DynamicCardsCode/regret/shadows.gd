extends MeshInstance2D

const Ink := preload("res://Sts2DynamicCards/regret/shadow.gdshader")
const STEPS := 9
static var _shared: ArrayMesh
var ink := ShaderMaterial.new()

func _init() -> void:
  if not _shared:
    _shared = _build()
  mesh = _shared
  ink.shader = Ink
  material = ink

# One mesh, three silhouettes. Each knot is (x, y, half width) in card
# units. An empty pose folds the band down to its centreline.
static func _build() -> ArrayMesh:
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = PackedVector2Array()
  data[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
  data[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array()
  data[Mesh.ARRAY_INDEX] = PackedInt32Array()

  # The left arc disappears behind the shoulder, clear of the face.
  _band(data, [], [
    Vector3(-149,2,0), Vector3(-158,-31,7), Vector3(-141,-64,12),
    Vector3(-99,-91,9), Vector3(-59,-97,5), Vector3(-15,-79,0)
  ], [
    Vector3(-147,2,0), Vector3(-160,-44,5), Vector3(-133,-91,10),
    Vector3(-111,-128,20), Vector3(-72,-101,24), Vector3(-17,-74,12)
  ])
  # The far strand rides up over the chest.
  _band(data, [], [
    Vector3(9,-43,0), Vector3(36,-66,5), Vector3(64,-73,8),
    Vector3(105,-76,13), Vector3(141,-92,12), Vector3(142,-129,0)
  ], [
    Vector3(-35,-62,0), Vector3(-19,-79,10), Vector3(31,-90,15),
    Vector3(79,-109,22), Vector3(115,-129,21), Vector3(145,-155,0)
  ])
  _band(data, [], [], [
    Vector3(5,-44,0), Vector3(61,-45,13), Vector3(128,-41,20),
    Vector3(156,-70,11), Vector3(147,-114,0)
  ])
  # The last shadow, always attached at the heel. It sweeps up over
  # the hip and slips back under the sword arm at full stretch.
  _band(data, [
    Vector3(-145,119,0), Vector3(-153,76,5), Vector3(-153,40,8),
    Vector3(-128,13,8), Vector3(-99,4,6), Vector3(-76,4,4),
    Vector3(-50,8,2.4), Vector3(-31,9,1.9), Vector3(-12,4,0)
  ], [
    Vector3(-152,98,0), Vector3(-149,36,5), Vector3(-122,4,11),
    Vector3(-81,-10,10), Vector3(-59,-39,8), Vector3(-32,-51,8),
    Vector3(9,-49,7), Vector3(32,-53,5), Vector3(33,-66,0)
  ], [
    Vector3(-152,98,0), Vector3(-150,35,8), Vector3(-124,2,19),
    Vector3(-87,-25,21), Vector3(-53,-39,11), Vector3(-34,-46,7),
    Vector3(-15,-44,7), Vector3(-3,-40,5), Vector3(6,-39,0)
  ])
  # Folds around the bevel and the two lower corners.
  _band(data, [], [], [
    Vector3(-147,-100,0), Vector3(-167,-63,7), Vector3(-151,-35,13),
    Vector3(-121,-12,10), Vector3(-124,21,0)
  ])
  _band(data, [], [], [
    Vector3(135,-14,0), Vector3(144,-46,11), Vector3(158,-80,5), Vector3(146,-113,0)
  ])
  _band(data, [], [], [
    Vector3(133,125,0), Vector3(149,67,9), Vector3(159,24,6), Vector3(149,-5,0)
  ])
  for side: int in [-1,1]:
    _band(data, [], [
      Vector3(81,219,0), Vector3(106,202,9), Vector3(146,188,10),
      Vector3(158,163,4), Vector3(149,135,0)
    ], [
      Vector3(74,220,0), Vector3(108,204,12), Vector3(142,192,15),
      Vector3(159,157,7), Vector3(153,115,0)
    ], side)
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  return result

static func _edges(knots: Array, folded: bool, side: int) -> PackedVector2Array:
  var curve := PackedVector3Array()
  for k in knots.size() - 1:
    var p: Vector3 = knots[k]
    for i in STEPS:
      curve.append(p.cubic_interpolate(knots[k+1], knots[maxi(0,k-1)],
        knots[mini(k+2,knots.size()-1)], float(i) / STEPS))
  curve.append(knots.back())
  var vertices := PackedVector2Array()
  for i in curve.size():
    var p := curve[i]
    var dir := curve[mini(i+1,curve.size()-1)] - curve[maxi(0,i-1)]
    var normal := Vector2.ZERO if folded else Vector2(-dir.y,dir.x).normalized() * maxf(0.0,p.z)
    var center := Vector2(p.x,p.y)
    vertices.append((center - normal) * Vector2(side,1))
    vertices.append((center + normal) * Vector2(side,1))
  return vertices

static func _band(data: Array, loose: Array, wrapped: Array, taut: Array, side := 1) -> void:
  var middle := wrapped if not wrapped.is_empty() else taut
  var rest := _edges(loose if not loose.is_empty() else middle, loose.is_empty(), side)
  var waist := _edges(middle, wrapped.is_empty(), side)
  var chest := _edges(taut, false, side)
  var start: int = data[Mesh.ARRAY_VERTEX].size()
  data[Mesh.ARRAY_VERTEX].append_array(waist)
  for i in waist.size():
    var t := float(i / 2) / (waist.size() / 2 - 1)
    data[Mesh.ARRAY_TEX_UV].append(Vector2(t, -1 if i % 2 == 0 else 1))
    data[Mesh.ARRAY_CUSTOM0].append_array(PackedFloat32Array([rest[i].x,rest[i].y,chest[i].x,chest[i].y]))
    if i >= 2 and i % 2 == 0:
      var j := start + i
      data[Mesh.ARRAY_INDEX].append_array(PackedInt32Array([j-2,j-1,j,j,j-1,j+1]))
