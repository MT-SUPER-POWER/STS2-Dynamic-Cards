extends MeshInstance2D

# Six orbiting strokes and a last remnant at dawn. A separate continuous
# strip follows the two sides and the foot, clear of the rules and title.
const TAILS := 7
const STEPS := 52
static var _strips: ArrayMesh

func _init() -> void:
  if not _strips:
    var vertices := PackedVector2Array()
    var uv := PackedVector2Array()
    var indices := PackedInt32Array()
    # Draw the thin mist first, then the moving edges over it.
    for i in [TAILS,2,5,1,4,0,3,6]:
      var steps := STEPS if i < TAILS else 104
      for j in range(steps+1):
        var t := float(j)/steps
        var k := vertices.size()
        for side in [-1.,1.]:
          vertices.append(Vector2(t,side))
          uv.append(Vector2(i*2.+t,side))
        if j < steps:
          indices.append_array([k,k+1,k+2,k+2,k+1,k+3])
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_TEX_UV] = uv
    arrays[Mesh.ARRAY_INDEX] = indices
    _strips = ArrayMesh.new()
    _strips.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    _strips.custom_aabb = AABB(Vector3(-238,-296,-1),Vector3(476,592,2))
  mesh = _strips
