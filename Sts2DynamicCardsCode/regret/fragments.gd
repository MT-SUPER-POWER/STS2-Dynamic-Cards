extends MeshInstance2D

const Burst := preload("res://Sts2DynamicCards/regret/fragments.gdshader")
const DURATION := .48
const SHAPE := [Vector2(-1,-.1), Vector2(.2,-.65), Vector2(1.5,.28), Vector2(-.18,.62)]
static var _shared: ArrayMesh
var spray := ShaderMaterial.new()

func _init() -> void:
  if not _shared:
    _shared = _build()
  mesh = _shared
  spray.shader = Burst
  material = spray
  hide()

# A single shared mesh. Small facets scatter at the cut, while the fastest
# pieces come forward through the frame. No game RNG or per-frame allocation.
static func _build() -> ArrayMesh:
  var origins := PackedVector2Array()
  var corners := PackedVector2Array()
  var velocity := PackedFloat32Array()
  var spin := PackedFloat32Array()
  var indices := PackedInt32Array()
  for i in 64:
    var near := i % 4 == 0
    var mist := i % 2 == 1
    var side := 1.0 if (i / 4) % 2 == 0 else -1.0
    var height := -97 + (i * 31) % 64
    var origin := Vector2(-10 - (height + 75) * .2, height)
    var angle := i * 2.4
    var direction := Vector2.from_angle(angle)
    if near:
      direction = Vector2(side, .84 * sin(angle * .82)).normalized()
    var speed := 104.0 + (i * 43) % 54 if near else 40.0 + (i * 17) % 60
    var depth := .83 if near else (.38 if mist else .59)
    var size := 6.6 + 2.6 * cos(angle) if near else (1.6 if mist else 3.9)
    var delay := .018 + (i * 7 % 19) * .004
    var lifetime := .28 + (i * 11 % 17) * .006
    var v := direction * speed
    var start := origins.size()
    for k in SHAPE.size():
      var corner: Vector2 = SHAPE[k]
      if k == 1:
        corner.x += .54 * sin(angle)
      if k == 3:
        corner.y *= .64 + .52 * sin(angle * 1.13)
      origins.append(origin)
      corners.append(corner)
      velocity.append_array(PackedFloat32Array([v.x,v.y,depth,delay]))
      spin.append_array(PackedFloat32Array([size,angle,lifetime,side]))
    indices.append_array(PackedInt32Array([start,start+1,start+2,start,start+2,start+3]))
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = origins
  data[Mesh.ARRAY_TEX_UV] = corners
  data[Mesh.ARRAY_CUSTOM0] = velocity
  data[Mesh.ARRAY_CUSTOM1] = spin
  data[Mesh.ARRAY_INDEX] = indices
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
  return result
