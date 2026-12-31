extends RefCounted

# Position along the perimeter, half-length and half-width in card units.
# Small splinters trail a few larger, uneven pieces. Leave gaps between groups.
# Built once into a shared static ArrayMesh for all BadLuck cards.
const PIECES := [
  Vector3(19, 16, 8), Vector3(47, 5.4, 3.2),
  Vector3(188, 8, 4.), Vector3(295, 14.5, 7.8),
  Vector3(426, 19, 10.), Vector3(393, 6.7, 4.6),
  Vector3(601, 9.1, 4.7), Vector3(692, 15, 8.8),
  Vector3(828, 6.9, 3.9), Vector3(976, 16.5, 8.3),
  Vector3(1007, 5.9, 3.3), Vector3(1142, 11, 6.4),
  Vector3(1282, 18.3, 10.2), Vector3(1317, 7, 3.9),
  Vector3(1442, 9.9, 4.8),
  # Shorter companions occupy the long gaps without changing the spin
  # or the starting points of the existing pieces.
  Vector3(109, 9.6, 4.7), Vector3(159, 4.8, 2.3),
  Vector3(260, 6., 3.1), Vector3(509, 10.4, 6.1),
  Vector3(577, 4.7, 3.1), Vector3(886, 10., 4.8),
  Vector3(1112, 6.2, 3.6), Vector3(1210, 8.1, 4.4),
  Vector3(1407, 5.8, 2.8)
]
const PROFILES := [
  [Vector2(-1,-.3),Vector2(.13,-1),Vector2(1,-.48),Vector2(-.36,.95)],
  [Vector2(-1,.64),Vector2(-.05,-1),Vector2(.96,.23)],
  [Vector2(-.94,-.82),Vector2(.5,-.63),Vector2(1,.22),Vector2(-.25,.9),Vector2(-.72,.21)],
  [Vector2(-1,.25),Vector2(.23,-1),Vector2(1,.79),Vector2(-.44,.55)]
]
const FACE := 0
const BEVEL := 1
const WALL := 2
const BACK := 3
const REFLECTION := 4
const GLINT := 5

static var _shared_mesh: ArrayMesh

var points := PackedVector2Array()
var data := PackedVector2Array()
var normals := PackedColorArray()
var triangles := PackedInt32Array()
var distance := .0
var phase := .0
var weight := .0

static func mesh() -> ArrayMesh:
  if _shared_mesh == null:
    _shared_mesh = new().build()
  return _shared_mesh

func build() -> ArrayMesh:
  for i in PIECES.size():
    var spec: Vector3 = PIECES[i]
    distance = spec.x
    phase = fmod(.61803399*(i+1),1.)
    weight = smoothstep(4.,19.,spec.y)
    _reflection()
    var shape := PackedVector2Array()
    for point: Vector2 in PROFILES[i%PROFILES.size()]:
      shape.append(point * Vector2(spec.y,spec.z))
    _chip(shape)
    if spec.y >= 10.:
      _glint(shape[0])
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = points
  arrays[Mesh.ARRAY_TEX_UV] = data
  arrays[Mesh.ARRAY_COLOR] = normals
  arrays[Mesh.ARRAY_INDEX] = triangles
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
  result.custom_aabb = AABB(Vector3(-320,-340,-1), Vector3(640,760,2))
  return result

# A narrow strip under each moving fragment catches its reflected light.
# The segments follow the rounded corners instead of cutting across them.
func _reflection() -> void:
  for i in 9:
    var j := points.size()
    _put(Vector2(i*.25-1.,-1.),REFLECTION)
    _put(Vector2(i*.25-1., 1.),REFLECTION)
    if i > 0:
      triangles.append_array(PackedInt32Array([j-2,j-1,j, j-1,j,j+1]))

# The tip's local offset follows the same rotation as the glass. The
# small screen-facing quad can then catch a light even when edge-on.
func _glint(tip: Vector2) -> void:
  var j := points.size()
  for p in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
    _put(p,GLINT,tip/24.)
  triangles.append_array(PackedInt32Array([j,j+1,j+2, j,j+2,j+3]))

func _put(p: Vector2, kind: int, n := Vector2.ZERO) -> void:
  points.append(p)
  data.append(Vector2(distance,kind))
  normals.append(Color(.5+.5*n.x,.5+.5*n.y,phase,weight))

func _chip(shape: PackedVector2Array) -> void:
  var base := points.size()
  for p in shape:
    _put(p*.84,FACE)
  for k in Geometry2D.triangulate_polygon(shape):
    triangles.append(base+k)
  for i in shape.size():
    var a := shape[i-1]
    var b := shape[i]
    var n := (b-a).normalized().orthogonal()
    var j := points.size()
    _put(a*.84,BEVEL,n)
    _put(b*.84,BEVEL,n)
    _put(b,WALL,n)
    _put(a,WALL,n)
    _put(b,BACK,n)
    _put(a,BACK,n)
    triangles.append_array(PackedInt32Array([j,j+1,j+2, j,j+2,j+3,
      j+3,j+2,j+4, j+3,j+4,j+5]))
