extends RefCounted

const Shapes := preload("res://Sts2DynamicCardsCode/debris/rock_shapes.gd")
const Current := preload("res://Sts2DynamicCards/frantic_escape/orbit.gdshader")
# Uneven clusters. Distance along the bevel, radius, drift, radial offset.
const BODIES := [
  Vector4(38,5,82,1), Vector4(106,13,80,3), Vector4(141,4,80,-6),
  Vector4(272,7,85,-7), Vector4(315,4,85,9), Vector4(447,10,73,3),
  Vector4(562,4,94,-3), Vector4(602,7,94,7), Vector4(693,12,77,5),
  Vector4(811,5,96,6), Vector4(911,7,96,-4), Vector4(934,3,96,7),
  Vector4(1066,12,84,3), Vector4(1101,4,84,-5), Vector4(1244,7,75,1),
  Vector4(1327,4,89,3)
]
const STRANDS := 9
const STEPS := 26
const JOINT_STEPS := 10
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
  result.custom_aabb = AABB(Vector3(-224,-286,-1), Vector3(448,572,2))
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

func build() -> ArrayMesh:
  # Sand wakes use the same depth and orbit as the tumbling rocks.
  for i in STRANDS:
    for j in STEPS+1:
      var k := verts.size()
      for side in [-1.,1.]:
        verts.append(Vector2(float(j)/STEPS,side))
        uv.append(Vector2(float(i),-1.))
        normals.append(Color.WHITE)
      if j:
        indices.append_array([k-2,k-1,k, k,k-1,k+1])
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
  # Negative row numbers distinguish the wakes (-1) from the forearm
  # (-2), contact shadow (-3) and hooked tip (-4) in the same two passes.
  for side in [-1.,1.]:
    for part in 3:
      # Sample along the bone so its tip can curl inwards over the bevel.
      for j in JOINT_STEPS+1:
        var k := verts.size()
        var u := float(j)/JOINT_STEPS
        for v in [0.,1.]:
          verts.append(Vector2(v,u) if part == 0 else Vector2(u,v))
          uv.append(Vector2(side,-2.-part))
          normals.append(Color.WHITE)
        if j:
          indices.append_array([k-2,k-1,k, k,k-1,k+1])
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
