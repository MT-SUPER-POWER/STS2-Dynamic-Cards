extends RefCounted

const Shapes := preload("res://Sts2DynamicCardsCode/debris/rock_shapes.gd")
const Current := preload("res://Sts2DynamicCards/frantic_escape/orbit.gdshader")
# Phase (fraction of a revolution), size, angular speed and wind lane.
# The boot, high pass, low pass and wake have distinct orbital planes.
const BODIES := [
  Vector4(.00,8,1.,0), Vector4(.042,4,1.,0), Vector4(.34,9,.87,0),
  Vector4(.68,6,1.07,0), Vector4(.69,3,1.07,0), Vector4(.81,5,.93,1),
  Vector4(.12,8,1.14,1), Vector4(.42,5,1.05,1), Vector4(.51,3,1.05,1),
  Vector4(.07,5,.89,2), Vector4(.40,8,.75,2), Vector4(.70,4,.95,2),
  Vector4(.27,6,.84,3), Vector4(.51,4,1.07,3), Vector4(.91,9,.94,3),
  Vector4(.96,4,.94,3)
]
const STRANDS := 18
const STEPS := 34
const SNAGS := 7
const WOOD := "res://images/rooms/hive/the_insatiable/stump%d.png"
const EXTENT := Vector2(224, 286)
static var formation: ArrayMesh
static var sand_band: ArrayMesh

var verts := PackedVector2Array()
var uv := PackedVector2Array()
var normals := PackedColorArray()
var indices := PackedInt32Array()

func finish() -> ArrayMesh:
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = verts
  arrays[Mesh.ARRAY_TEX_UV] = uv
  arrays[Mesh.ARRAY_INDEX] = indices
  if not normals.is_empty():
    arrays[Mesh.ARRAY_COLOR] = normals
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
  result.custom_aabb = AABB(Vector3(-256,-314,-1), Vector3(512,628,2))
  return result

# A hollow apron around the rounded card. No fragments inside the text
# block or the painting. UVs preserve the original sand field coordinates.
func band() -> ArrayMesh:
  for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
    var a := verts.size()
    for size in [Vector2(124,185),EXTENT]:
      var p: Vector2 = corner*size
      verts.append(p)
      uv.append(p/Vector2(448,608)+Vector2(.5,.5))
    var b := (a+2)%8
    indices.append_array([a,a+1,b,b,a+1,b+1])
  return finish()

func strips(count: int, steps: int, code: float) -> void:
  for i in count:
    for j in steps+1:
      var k := verts.size()
      for side in [-1.,1.]:
        verts.append(Vector2(float(j)/steps,side))
        uv.append(Vector2(float(i),code))
        normals.append(Color.WHITE)
      if j:
        indices.append_array([k-2,k-1,k, k,k-1,k+1])

func build() -> ArrayMesh:
  # The same mesh is drawn behind and in front. The first rows are
  # forked wood, followed by the wind strips and the tumbling rocks.
  for i in SNAGS:
    for j in 9:
      var k := verts.size()
      for u in [0.,1.]:
        verts.append(Vector2(u,j/8.))
        uv.append(Vector2(float(i),-2.))
        normals.append(Color.WHITE)
      if j:
        indices.append_array([k-2,k-1,k, k,k-1,k+1])
  strips(7,14,-4.) # Crosswind blowing off the trunks
  strips(STRANDS,STEPS,-1.)
  strips(BODIES.size(),8,-3.) # One short wake per rock
  for i in BODIES.size():
    var shape := i%Shapes.POINTS.size()
    var data: Array = Shapes.POINTS[shape]
    var vertices := PackedVector3Array()
    for j in range(0,data.size(),3):
      vertices.append(Vector3(data[j],data[j+1],data[j+2])*.0001)
    for outline in [true,false]:
      var faces: Array = Shapes.FACES[shape]
      for j in range(0, faces.size(), 3):
        var a := vertices[faces[j]]
        var b := vertices[faces[j+1]]
        var c := vertices[faces[j+2]]
        var n := (b-a).cross(c-a).normalized()*.5 + Vector3.ONE*.5
        for p: Vector3 in [a,b,c]:
          indices.append(verts.size())
          verts.append(Vector2(p.x,p.y))
          uv.append(Vector2(p.z,float(i + (BODIES.size() if outline else 0))))
          normals.append(Color(n.x,n.y,n.z))
  return finish()

static func ring(parent: CanvasItem, back: bool) -> MeshInstance2D:
  if not formation:
    formation = new().build()
  var ring_mesh := MeshInstance2D.new()
  ring_mesh.mesh = formation
  ring_mesh.material = ShaderMaterial.new()
  ring_mesh.material.shader = Current
  ring_mesh.material.set_shader_parameter("back", back)
  ring_mesh.material.set_shader_parameter("bodies", PackedVector4Array(BODIES))
  # Bind the installed background artwork without instantiating the room.
  var trees := true
  for i in [1,2,4]:
    var path := WOOD % i
    if ResourceLoader.exists(path):
      ring_mesh.material.set_shader_parameter("stump%d" % i,load(path))
    else:
      trees = false
  ring_mesh.material.set_shader_parameter("trees",trees)
  ring_mesh.show_behind_parent = back
  parent.add_child(ring_mesh)
  return ring_mesh

static func dunes(parent: Node2D, material: ShaderMaterial) -> void:
  if not sand_band:
    sand_band = new().band()
  var edge := MeshInstance2D.new()
  edge.mesh = sand_band
  edge.show_behind_parent = true
  edge.material = material
  parent.add_child(edge)
