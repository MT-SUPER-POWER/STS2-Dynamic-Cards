extends RefCounted

const Shape := preload("worm_shapes.gd")
const Worm := preload("sandworm.gd")
const Mouth := preload("res://Sts2DynamicCards/frantic_escape/maw.gdshader")
const Limbs := preload("res://Sts2DynamicCards/frantic_escape/limbs.gdshader")
static var bowl: ArrayMesh
static var pair: ArrayMesh

# The painted rim rides above the sunken throat. Only the geometry is
# exported from Blender. Every visible surface uses the installed atlas.
static func make_bowl() -> ArrayMesh:
  var verts := PackedVector2Array()
  var data := PackedVector2Array()
  for i in range(0,Shape.POINTS.size(),4):
    verts.append(Vector2(Shape.POINTS[i],Shape.POINTS[i+1])*.001)
    data.append(Vector2(Shape.POINTS[i+2],Shape.POINTS[i+3])*.001)
  return mesh(verts,data,PackedInt32Array(Shape.FACES))

static func make_pair() -> ArrayMesh:
  var verts := PackedVector2Array()
  var data := PackedVector2Array()
  var indices := PackedInt32Array()
  for side in [-1.,1.]:
    for segment in [0.,1.]:
      var base := verts.size()
      for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
        verts.append(uv)
        data.append(Vector2(side,segment))
      indices.append_array([base,base+1,base+2,base,base+2,base+3])
  return mesh(verts,data,indices)

static func mesh(verts: PackedVector2Array, data: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = verts
  arrays[Mesh.ARRAY_TEX_UV] = data
  arrays[Mesh.ARRAY_INDEX] = indices
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
  result.custom_aabb = AABB(Vector3(-245,-225,-1),Vector3(490,420,2))
  return result

static func mount(parent: Node2D, geometry: ArrayMesh, shader: Shader) -> ShaderMaterial:
  var instance := MeshInstance2D.new()
  instance.mesh = geometry
  var material := ShaderMaterial.new()
  material.shader = shader
  instance.material = material
  parent.add_child(instance)
  return material

static func open(parent: Node2D, worm: Worm) -> ShaderMaterial:
  if not bowl:
    bowl = make_bowl()
  var face := mount(parent, bowl, Mouth)
  face.set_shader_parameter("body_art", worm.body)
  face.set_shader_parameter("rim", worm.lip)
  face.set_shader_parameter("fold", worm.fold)
  face.set_shader_parameter("throat", worm.throat)
  face.set_shader_parameter("teeth", worm.teeth)
  face.set_shader_parameter("shut", worm.shut)
  return face

static func arms(parent: Node2D, worm: Worm, near: bool) -> ShaderMaterial:
  if not pair:
    pair = make_pair()
  var skin := mount(parent, pair, Limbs)
  skin.set_shader_parameter("forearm", worm.forearm)
  skin.set_shader_parameter("finger", worm.finger)
  skin.set_shader_parameter("near_side", near)
  return skin
