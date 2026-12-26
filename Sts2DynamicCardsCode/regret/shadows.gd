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
  data[Mesh.ARRAY_CUSTOM1] = PackedFloat32Array()
  data[Mesh.ARRAY_INDEX] = PackedInt32Array()

  # The current passes behind and in front of the bevel. The narrow
  # filaments peel off the same paths at different points in the orbit.
  for stream in 3:
    _current(data, stream, false)
    _current(data, stream, true)

  # The left arc disappears behind the shoulder, clear of the face.
  _band(data, [], [
    Vector3(-149,2,0), Vector3(-158,-31,7), Vector3(-141,-64,12),
    Vector3(-99,-91,9), Vector3(-59,-97,5), Vector3(-15,-79,0)
  ], [
    Vector3(-147,2,0), Vector3(-167,-56,6), Vector3(-145,-106,14),
    Vector3(-112,-122,18), Vector3(-68,-113,13), Vector3(-30,-99,7)
  ], Vector2(-16,-6))
  # The far strand rides up over the chest.
  _band(data, [], [
    Vector3(9,-43,0), Vector3(36,-66,5), Vector3(64,-73,8),
    Vector3(105,-76,13), Vector3(141,-92,12), Vector3(142,-129,0)
  ], [
    Vector3(-5,-75,0), Vector3(10,-83,8), Vector3(35,-88,14),
    Vector3(82,-106,20), Vector3(124,-124,16), Vector3(149,-150,0)
  ], Vector2(16,-3))
  _band(data, [], [], [
    Vector3(4,-42,0), Vector3(61,-45,9), Vector3(128,-41,17),
    Vector3(156,-70,11), Vector3(147,-114,0)
  ], Vector2(13,5))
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
  ], Vector2(-12,5))
  # Tapered fingers close around the two shoulder plates and the hip.
  for i in 3:
    var d := i * 5.6
    var hook := 4.5 if i == 1 else 0.0
    _band(data, [], [], [
      Vector3(-65,-114,0), Vector3(-39,-108 + d,4),
      Vector3(-29 + d,-109 + d,3.7), Vector3(-25 + d,-103 + d,2.6),
      Vector3(-26 + d,-95 + d + hook,0)
    ], Vector2(-16,-6), true)
    _band(data, [], [], [
      Vector3(50,-97,0), Vector3(24,-94 + d,4.8), Vector3(10 - d,-97 + d,3.9),
      Vector3(3 - d,-93 + d,2.8), Vector3(1 - d,-85 + d + hook,0)
    ], Vector2(16,-3), true)
    _band(data, [], [], [
      Vector3(-72,-24,0), Vector3(-34,-47 + d,4.3), Vector3(-19,-52 + d,3.4),
      Vector3(-11 + hook,-52 + d,2.8), Vector3(-6 + hook,-46 + d,0)
    ], Vector2(-12,5), true)
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
  return result

static func _edges(knots: Array, folded: bool) -> PackedVector2Array:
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
    vertices.append(center - normal)
    vertices.append(center + normal)
  return vertices

static func _band(data: Array, loose: Array, wrapped: Array, taut: Array, tug: Vector2, finger := false) -> void:
  var middle := wrapped if not wrapped.is_empty() else taut
  var rest := _edges(loose if not loose.is_empty() else middle, loose.is_empty())
  var waist := _edges(middle, wrapped.is_empty())
  var chest := _edges(taut, false)
  _strip(data, waist.size())
  data[Mesh.ARRAY_VERTEX].append_array(waist)
  for i in waist.size():
    data[Mesh.ARRAY_CUSTOM0].append_array(PackedFloat32Array([rest[i].x,rest[i].y,chest[i].x,chest[i].y]))
    data[Mesh.ARRAY_CUSTOM1].append_array(PackedFloat32Array([tug.x,tug.y,0,float(finger)]))

static func _current(data: Array, stream: int, filament: bool) -> void:
  var size := 2 * (65 if filament else 97)
  _strip(data, size)
  for i in size:
    # The shader sweeps these strips around all four edges. Bound the mesh
    # generously so culling also covers the outermost arc.
    data[Mesh.ARRAY_VERTEX].append(Vector2(-188,-246) if i % 2 == 0 else Vector2(188,246))
    data[Mesh.ARRAY_CUSTOM0].append_array(PackedFloat32Array([0,0,0,0]))
    data[Mesh.ARRAY_CUSTOM1].append_array(PackedFloat32Array([0,0,stream+1,float(filament)]))

static func _strip(data: Array, size: int) -> void:
  var start: int = data[Mesh.ARRAY_VERTEX].size()
  for i in size:
    var t := float(i / 2) / (size / 2 - 1)
    data[Mesh.ARRAY_TEX_UV].append(Vector2(t, -1 if i % 2 == 0 else 1))
    if i >= 2 and i % 2 == 0:
      var j := start + i
      data[Mesh.ARRAY_INDEX].append_array(PackedInt32Array([j-2,j-1,j,j,j-1,j+1]))
