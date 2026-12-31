extends RefCounted

# Both meshes live in card coordinates. The rows of each ribbon share their
# transverse UVs so the woven edge stays attached as the fabric twists.
static var _thread: ArrayMesh
static var _cloth: ArrayMesh
var vertices := PackedVector2Array()
var tags := PackedFloat32Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()

func _pair(a: Vector2, b: Vector2, t: float, tag: Vector4) -> void:
  var k := vertices.size()
  if t > .0:
    indices.append_array(PackedInt32Array([k-2,k-1,k, k,k-1,k+1]))
  vertices.append(a)
  vertices.append(b)
  uv.append(Vector2(t,-1.25))
  uv.append(Vector2(t,1.25))
  for j in 2:
    tags.append_array(PackedFloat32Array([tag.x,tag.y,tag.z,tag.w]))

func _finish() -> ArrayMesh:
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = vertices
  data[Mesh.ARRAY_TEX_UV] = uv
  data[Mesh.ARRAY_CUSTOM0] = tags
  data[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  mesh.custom_aabb = AABB(Vector3(-225,-242,-1),Vector3(450,486,2))
  return mesh

static func thread_mesh() -> ArrayMesh:
  if not _thread:
    var m = new()
    # Each crossing consists of two runs, severable at the apex. Draw
    # shadows, the two cords, then the short split fibres at the ends.
    for layer in 4:
      for i in 3:
        for arm in [-1.,1.]:
          if (layer == 1 and arm > 0.) or (layer == 2 and arm < 0.):
            continue
          for lip in [-1.,1.]:
            var tag := Vector4(i,lip,arm,layer)
            for j in 19:
              m._pair(Vector2.ZERO, Vector2.ZERO, j/18., tag)
    _thread = m._finish()
  return _thread

# A cubic centreline and varying half-width for each turn of cloth.
# The first and last few points bend around the sides of the bevel.
func _tail(a: Vector2, b: Vector2, c: Vector2, d: Vector2, w: Vector2) -> void:
  var seed_value := vertices.size()/148.
  for shadow in [1.,0.]:
    for j in 37:
      var t := j/36.
      var p := a.bezier_interpolate(b,c,d,t)
      var tangent := a.bezier_derivative(b,c,d,t).normalized()
      var width := lerpf(w.x,w.y,t)
      var across := Vector2(-tangent.y,tangent.x)*width*1.25
      _pair(p-across,p+across,t,Vector4(seed_value,width,1.,shadow))

# Wrap a strip around the whole rail. Both edges roll away from the
# viewer without cutting through the front face at steep angles.
func _turn(side: float, inner: float, outer: float, curl: float, half: float) -> void:
  var seed_value := vertices.size()/148.
  for shadow in [1.,0.]:
    for j in 37:
      var t := j/36.
      var s := .5-.5*cos(PI*t)
      var x := lerpf(117.,157.,s)
      var y := lerpf(inner,outer,s)+curl*sin(PI*t)
      var slope := clampf((outer-inner)*.023,-.35,.35)
      var w := half*(.83+.17*sin(PI*t))*(1.+.12*sin(5.2*t+seed_value))
      var edge := Vector2(-side*slope*sin(PI*t),1.)*w*1.25
      var p := Vector2(side*x,y)
      _pair(p-edge,p+edge,t,Vector4(seed_value,w,0.,shadow))

static func cloth_mesh() -> ArrayMesh:
  if not _cloth:
    var m = new()
    # Leave the ends visible beyond the rail and tuck the roots of
    # both curved ribbons under the overlapping turns.
    m._tail(Vector2(-150,-55),Vector2(-183,-65),Vector2(-159,-11),Vector2(-202,-14),Vector2(11,7))
    m._tail(Vector2(-154,-56),Vector2(-187,-26),Vector2(-146,-1),Vector2(-174,31),Vector2(11,9))
    m._tail(Vector2(148,24),Vector2(201,44),Vector2(149,87),Vector2(181,119),Vector2(10,8))
    m._tail(Vector2(148,23),Vector2(171,26),Vector2(178,42),Vector2(170,68),Vector2(10,6))
    m._turn(-1.,-97.,-109.,-2.7,13.)
    m._turn(-1.,-84.,-88.,3.4,15.)
    m._turn(-1.,-72.,-65.,.5,16.)
    m._turn(-1.,-44.,-57.,3.1,14.)
    m._turn(-1.,-58.,-42.,-.8,12.)
    m._turn(-1.,-89.,-62.,-1.6,11.)
    m._turn(1.,-7.,-26.,-2.5,13.)
    m._turn(1.,10.,-8.,-1.9,15.)
    m._turn(1.,26.,18.,2.8,17.)
    m._turn(1.,32.,49.,2.2,13.)
    m._turn(1.,48.,55.,4.5,11.)
    m._turn(1.,20.,-6.,2.6,10.)
    m._turn(1.,35.,12.,1.4,13.)
    _cloth = m._finish()
  return _cloth
