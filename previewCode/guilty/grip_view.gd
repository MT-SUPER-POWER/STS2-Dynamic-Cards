@abstract
extends SubViewport

# The two hand sets share a card-space projection and the same contract
# for the silhouette, fingertip shadows and portrait response.
const FIELD := Rect2(-220, -156, 440, 440)
const LOOP := 10.
var actors: Array[Skeleton3D] = []
var cuffs := Vector2.ZERO
var pressure := Vector4.ZERO
var immersion := Vector4.ZERO
# Original pad position and signed slide in card space, independent of
# the fingertips once they have left the edge.
var scratches := PackedVector4Array()
var scratch_strength := Vector4.ZERO
var roots := PackedVector4Array()
var wakes := PackedVector2Array()
var pads := PackedVector4Array()
var wandering := true
var painted := true:
  set(value):
    painted = value
    _set_painted(value)

@abstract func _set_painted(value: bool) -> void
@abstract func _mount(source: Node) -> void
@abstract func pose(clock: float, freedom: float, nestled: float, release := 0.) -> Vector4

func setup(path: String) -> void:
  size = Vector2i(FIELD.size)*2
  transparent_bg = true
  gui_disable_input = true
  own_world_3d = true
  msaa_3d = Viewport.MSAA_4X
  render_target_update_mode = UPDATE_DISABLED
  var cam := Camera3D.new()
  cam.projection = Camera3D.PROJECTION_ORTHOGONAL
  cam.size = FIELD.size.y*.01
  cam.position = Vector3(0.,-FIELD.get_center().y*.01,12.)
  add_child(cam)
  var doc := GLTFDocument.new()
  var state := GLTFState.new()
  if doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state) != OK:
    push_error("Cannot load Guilty grips: "+path)
    return
  roots.resize(4)
  scratches.resize(16)
  wakes.resize(4)
  pads.resize(16)
  _mount(doc.generate_scene(state))
