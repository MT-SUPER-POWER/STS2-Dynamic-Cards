extends RefCounted

const Drift := preload("res://Sts2DynamicCards/frantic_escape/crosswind.gdshader")
const WOOD := "res://images/rooms/hive/the_insatiable/stump4.png"
const CLOUD := "res://images/vfx/monsters/the_insatiable/sand_cloud.png"
const SAND := "res://images/vfx/monsters/the_insatiable/sand_vfx.png"
const EXTENT := Vector2(224,286)
static var formation: ArrayMesh
static var sand_band: ArrayMesh

var verts := PackedVector2Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()

func finish() -> ArrayMesh:
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = verts
  arrays[Mesh.ARRAY_TEX_UV] = uv
  arrays[Mesh.ARRAY_INDEX] = indices
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
  result.custom_aabb = AABB(Vector3(-258,-308,-1), Vector3(516,616,2))
  return result

# Only the bevel receives deposits. Keep the entire rules block hollow.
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

func quad(lane: int, part: int) -> void:
  var i := verts.size()
  for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
    verts.append(corner)
    uv.append(Vector2(lane,part))
  indices.append_array([i,i+1,i+2,i,i+2,i+3])

func build() -> ArrayMesh:
  # One rooted fork, three irregular banks of blown sand, then the
  # smaller puffs picked up under the branch and by the planted boot.
  quad(-1,0)
  for lane in 3:
    for part in 5:
      quad(lane,part)
  quad(3,0)
  quad(4,0)
  quad(5,0) # Thin sheets slip through the branch between larger gusts
  quad(5,1)
  return finish()

static func sheet(parent: CanvasItem, back: bool) -> MeshInstance2D:
  if not formation:
    formation = new().build()
  var sheet_mesh := MeshInstance2D.new()
  sheet_mesh.mesh = formation
  var mat := ShaderMaterial.new()
  mat.shader = Drift
  mat.set_shader_parameter("back",back)
  if not back and ResourceLoader.exists(WOOD):
    mat.set_shader_parameter("wood",load(WOOD))
    mat.set_shader_parameter("has_wood",true)
  if ResourceLoader.exists(CLOUD) and ResourceLoader.exists(SAND):
    mat.set_shader_parameter("clouds",load(CLOUD))
    mat.set_shader_parameter("sand",load(SAND))
    mat.set_shader_parameter("has_sand",true)
  sheet_mesh.material = mat
  sheet_mesh.show_behind_parent = back
  parent.add_child(sheet_mesh)
  return sheet_mesh

static func dunes(parent: Node2D, material: ShaderMaterial) -> void:
  if not sand_band:
    sand_band = new().band()
  var edge := MeshInstance2D.new()
  edge.mesh = sand_band
  edge.show_behind_parent = true
  edge.material = material
  parent.add_child(edge)
