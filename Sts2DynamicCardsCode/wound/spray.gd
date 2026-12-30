extends MultiMeshInstance2D

const Ink := preload("res://Sts2DynamicCards/wound/spray.gdshader")
static var _batch: MultiMesh
static var _ink: ShaderMaterial

func _init(art_only: bool, frame_only: bool) -> void:
  if not _batch:
    _ink = ShaderMaterial.new()
    _ink.shader = Ink
    _batch = MultiMesh.new()
    _batch.transform_format = MultiMesh.TRANSFORM_2D
    _batch.mesh = QuadMesh.new()
    _batch.mesh.size = Vector2(2.,2.)
    _batch.instance_count = 64
    _batch.custom_aabb = AABB(Vector3(-235,-270,-1),Vector3(470,546,2))
    for i in _batch.instance_count:
      _batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
  multimesh = _batch
  material = _ink
  set_instance_shader_parameter("art_only",art_only)
  set_instance_shader_parameter("frame_only",frame_only)
  if art_only:
    position = Vector2(125,168)
