extends RefCounted

# v0.115.0 the_insatiable.atlas, packed bounds in the installed PCK. The
# two horizontal mouth layers and the open teeth are stored quarter-turned.
# Crop before mipmapping to avoid dragging a neighbour into a small icon.
const SHEET := "res://animations/monsters/the_insatiable/the_insatiable.png"
var lip: Texture2D
var fold: Texture2D
var throat: Texture2D
var teeth: Texture2D
var forearm: Texture2D
var finger: Texture2D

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
  forearm = piece(image, Rect2i(1553, 453, 76, 267)) # arm b 1
  finger = piece(image, Rect2i(1801, 354, 192, 106)) # arm eating d

static func piece(sheet: Image, bounds: Rect2i) -> Texture2D:
  var region := sheet.get_region(bounds)
  region.generate_mipmaps()
  return ImageTexture.create_from_image(region)

# The same painted anatomy is seen head-on in the icon and edge-on in
# the ground. Keep the original energy label above all mouth layers.
func draw(target: Node2D, radius: Vector2, phase: float, opening: float, exposed: float, alpha: float, buried := false) -> void:
  if not lip or alpha < 0.001:
    return
  var rect := Rect2(-radius, 2 * radius)
  var shade := Color(Color("b47452") if buried else Color.WHITE, alpha * opening)
  if shade.a > 0.001:
    target.draw_set_transform(Vector2.ZERO, 0, radius)
    target.draw_circle(Vector2.ZERO, 0.92, Color("140715", shade.a))
    target.draw_texture_rect(fold, Rect2(-0.93, -0.93, 1.86, 1.86), false, shade)
    target.draw_set_transform(Vector2.ZERO, 0, radius * (0.64 + 0.035*sin(phase*3.0)))
    target.draw_texture_rect(throat, Rect2(-1,-1,2,2), false, Color("641c2b", shade.a))
    if exposed > 0:
      target.draw_set_transform(Vector2.ZERO, 0, radius)
      var inset := 0.94 - exposed * 0.13
      var ivory := Color("ffbd77") if buried else Color.WHITE
      target.draw_texture_rect(teeth, Rect2(-inset*Vector2.ONE, 2*inset*Vector2.ONE), false, Color(ivory, shade.a*exposed))
    target.draw_set_transform_matrix(Transform2D.IDENTITY)
  target.draw_texture_rect(lip, rect, false, Color(Color("deb069") if buried else Color.WHITE, alpha))

func limb(target: Node2D, part: Texture2D, start: Vector2, end: Vector2, a: Vector2, b: Vector2, alpha: float, side: float) -> void:
  var axis := end - start
  var flip := Vector2(side, 1)
  var scale := axis.length() / a.distance_to(b)
  var x := Vector2.from_angle(axis.angle() - ((b-a)*flip).angle()) * scale
  target.draw_set_transform_matrix(Transform2D(x * side, -x.orthogonal(), start))
  target.draw_texture(part, -a, Color(Color.WHITE, alpha))
  target.draw_set_transform_matrix(Transform2D.IDENTITY)
