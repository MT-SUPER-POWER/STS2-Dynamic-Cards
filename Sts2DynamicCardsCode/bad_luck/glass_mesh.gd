extends RefCounted

# 3D rigid-body shard + fleck geometry extruded from the shared fracture network.
# Built once and shared across all BadLuck cards.
const Faults := preload("res://Sts2DynamicCardsCode/bad_luck/fractures.gd")
const THICKNESS := 1.7
const FACE := 0
const BACK := 1
const SIDE := 2
const FLECK := 3
const ONE := Vector2(-14,157)
const THREE := Vector2(-5,157)

static var _shared_mesh: ArrayMesh

var positions := PackedVector3Array()
var normals := PackedVector3Array()
var facets := PackedVector2Array()
var pivots := PackedVector2Array()
var indices := PackedInt32Array()
var pivot := Vector2.ZERO
var seed := .0
var ready_at := .0

static func mesh() -> ArrayMesh:
  if _shared_mesh == null:
    _shared_mesh = new().build(Faults.network())
  return _shared_mesh

func build(network: Faults) -> ArrayMesh:
  for i in network.pieces.size():
    var shape := network.pieces[i]
    var carries_eye := Geometry2D.is_point_in_polygon(Faults.EYE, shape)
    seed = 1. if carries_eye else fmod((i+1)*.61803399, .992)
    # Keep the two halves of the inscription visible through the first turn.
    if Geometry2D.is_point_in_polygon(ONE, shape):
      seed += 2.
    elif Geometry2D.is_point_in_polygon(THREE, shape):
      seed += 4.
    ready_at = .0
    for corner in shape:
      ready_at = maxf(ready_at, network.arrival.get(corner,.0))
    _solid(shape)
  _flecks(network)
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = positions
  data[Mesh.ARRAY_NORMAL] = normals
  data[Mesh.ARRAY_TEX_UV] = facets
  data[Mesh.ARRAY_TEX_UV2] = pivots
  data[Mesh.ARRAY_INDEX] = indices
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
  result.custom_aabb = AABB(Vector3(-600,-680,-450), Vector3(1200,1400,1060))
  return result

func _vertex(point: Vector2, z: float, kind: int, n := Vector3.BACK) -> void:
  positions.append(Vector3(point.x, point.y, z))
  normals.append(n)
  # UV.x packs the material index and the last seam arrival in seconds.
  assert(ready_at < 1.)
  facets.append(Vector2(kind + ready_at, seed))
  pivots.append(pivot)

func _solid(shape: PackedVector2Array) -> void:
  var area := .0
  pivot = Vector2.ZERO
  for i in shape.size():
    var cross := shape[i-1].cross(shape[i])
    area += cross
    pivot += (shape[i-1]+shape[i])*cross
  pivot /= 3.*area

  var triangles := Geometry2D.triangulate_polygon(shape)
  assert(not triangles.is_empty(), "Self-intersecting crack")
  for face in [FACE, BACK]:
    var first := positions.size()
    for p in shape:
      _vertex(p, .0 if face == FACE else -THICKNESS, face)
    for j in triangles:
      indices.append(first+j)
  for i in shape.size():
    var a := shape[i-1]
    var b := shape[i]
    var direction := (b-a).normalized()
    var normal := Vector3(direction.y, -direction.x, 0.)*signf(area)
    var j := positions.size()
    _vertex(a, .0, SIDE, normal)
    _vertex(b, .0, SIDE, normal)
    _vertex(b, -THICKNESS, SIDE, normal)
    _vertex(a, -THICKNESS, SIDE, normal)
    indices.append_array(PackedInt32Array([j,j+1,j+2, j+2,j+3,j]))

func _flecks(network: Faults) -> void:
  # Slivers detach from the cuts, not from an emitter at the contact point.
  var lines := network.cuts
  for i in 106:
    var path := lines[(i*23)%lines.size()]
    seed = fmod((i+1)*.75487766, .99)
    var k := 1 + floori(seed*(path.size()-1))
    ready_at = maxf(network.arrival[path[k-1]],network.arrival[path[k]])
    var tangent := (path[k]-path[k-1]).normalized()
    pivot = path[k-1].lerp(path[k], .42)
    var reach := 1.1+6.4*pow(fmod(seed*8.4,1.),3.)
    var j := positions.size()
    _vertex(pivot+tangent*reach, 0., FLECK)
    _vertex(pivot-tangent.orthogonal()*.16*reach, 0., FLECK)
    _vertex(pivot+(.21*tangent.orthogonal()-.35*tangent)*reach, .4, FLECK)
    indices.append_array(PackedInt32Array([j,j+1,j+2]))
