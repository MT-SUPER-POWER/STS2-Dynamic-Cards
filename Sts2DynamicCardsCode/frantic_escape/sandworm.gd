extends RefCounted

# v0.115.0 the_insatiable.atlas, packed bounds in the installed PCK. The
# two horizontal mouth layers and the open teeth are stored quarter-turned.
# Crop before mipmapping to avoid dragging a neighbour into a small icon.
const SHEET := "res://animations/monsters/the_insatiable/the_insatiable.png"
var lip: Texture2D
var fold: Texture2D
var throat: Texture2D
var teeth: Texture2D
var shut: Texture2D
var forearm: Texture2D
var finger: Texture2D
var body: Texture2D

func _init() -> void:
  var sheet := load(SHEET) as Texture2D
  if not sheet or sheet.get_size() != Vector2(2013, 885):
    push_warning("Frantic Escape: verify the installed sandworm atlas")
    return
  var image := sheet.get_image()
  lip = piece(image, Rect2i(1483, 20, 316, 419)) # mouth 1
  fold = piece(image, Rect2i(1631, 462, 358, 258)) # mouth 3
  throat = piece(image, Rect2i(251, 5, 219, 147)) # mouth 4
  teeth = piece(image, Rect2i(472, 6, 219, 146)) # teeth retractin
  shut = piece(image, Rect2i(1553, 722, 235, 161)) # teeths
  forearm = piece(image, Rect2i(1553, 453, 76, 267)) # arm b 1
  finger = piece(image, Rect2i(1801, 354, 192, 106)) # arm eating d
  body = piece(image, Rect2i(1163, 441, 388, 442)) # bod

static func piece(sheet: Image, bounds: Rect2i) -> Texture2D:
  var region := sheet.get_region(bounds)
  region.generate_mipmaps()
  return ImageTexture.create_from_image(region)

# Keep the number above the entire mouth and leave the original
# energy icon untouched.
func mount(icon: TextureRect) -> MeshInstance2D:
  var socket := MeshInstance2D.new()
  socket.position = icon.size * .5
  icon.add_child(socket)
  icon.move_child(socket, 0)
  if not lip:
    return socket
  var quad := QuadMesh.new()
  quad.size = Vector2(2., 2.)
  socket.mesh = quad
  var material := ShaderMaterial.new()
  material.shader = preload("res://Sts2DynamicCards/frantic_escape/socket.gdshader")
  material.set_shader_parameter("rim", lip)
  material.set_shader_parameter("fold", fold)
  material.set_shader_parameter("throat", throat)
  material.set_shader_parameter("teeth", teeth)
  socket.material = material
  return socket
