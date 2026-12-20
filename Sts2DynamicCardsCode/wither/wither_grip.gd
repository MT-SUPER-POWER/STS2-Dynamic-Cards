extends Node2D

# Landmarks in the 1000 x 760 Wither illustrations in the mounted game pack.
# Rows run from the wrist to the three knuckles. The thumb stays behind the card.
const JOINTS := [
  [Vector2(486, 391), Vector2(437, 260), Vector2(401, 195), Vector2(381, 145)],
  [Vector2(457, 421), Vector2(356, 289), Vector2(308, 237), Vector2(242, 177)],
  [Vector2(444, 449), Vector2(327, 338), Vector2(277, 294), Vector2(215, 233)],
  [Vector2(435, 467), Vector2(308, 391), Vector2(242, 367), Vector2(199, 348)],
]
const NAILS := [Vector2(344, 69), Vector2(201, 120), Vector2(183, 198), Vector2(169, 313)]
const TALONS := [Vector2(332, 60), Vector2(179, 116), Vector2(175, 197), Vector2(165, 322)]
const PROFILE := [0.0, 0.53, 0.86, 1.0, 1.29, 1.74, 2.0, 2.30, 2.78, 3.0, 3.27, 3.70, 4.0]
const DARK_SIDE := [20, 17, 19, 26, 21, 20, 25, 18, 20, 26, 17, 10, 1]
const LIT_SIDE := [22, 19, 21, 30, 26, 25, 30, 24, 25, 28, 22, 13, 1]
# Half-widths along the same bones as the portrait loses skin. Keep the
# knuckles broad even where the shafts narrow and the palm opens up.
const RADII := [
  [6.5, 7.2, 8.1, 9.0, 7.6, 7.1, 8.1, 6.8, 6.6, 7.4, 6.8, 5.9, 3.1],
  [5.1, 4.1, 5.3, 8.8, 5.2, 4.7, 7.8, 4.5, 4.4, 6.9, 5.8, 5.0, 2.3],
  [4.9, 3.5, 4.4, 8.1, 4.2, 3.9, 7.3, 3.9, 3.7, 6.6, 4.5, 2.0, 0.15],
]
const SPACING := [17.5, 20.5, 22.0]
const TIP_LENGTH := [14.5, 16.0, 25.0]
const ROWS := 13
const SHADE := Color("100c1b")
const RIM := Color("b40e53")
const SIZES := [0.95, 1.04, 0.96, 0.77]
const DIGIT_COUNT := 4
const ART_SIZE := Vector2(1000, 760)
const GRIP_SHADER := preload("res://Sts2DynamicCards/wither/wither_grip.gdshader")

var portraits: Array[Texture2D] = []
var uv_sets: Array[PackedVector2Array] = []
var triangles := PackedInt32Array()
var clock := 0.0
var stage := 0
var surge := 0.0

func _ready() -> void:
  for n in RADII.size():
    portraits.append(load("res://images/packed/card_portraits/status/wither%d.png" % (n + 1)))
    uv_sets.append(_uvs(n))
  # Ribbon rows meet exactly at each joint, including when the finger is foreshortened.
  for finger in DIGIT_COUNT:
    for row in ROWS - 1:
      var k := (finger * ROWS + row) * 2
      triangles.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
  texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
  var ink := ShaderMaterial.new()
  ink.shader = GRIP_SHADER
  material = ink

func _uvs(variant: int) -> PackedVector2Array:
  var result := PackedVector2Array()
  for i in DIGIT_COUNT:
    var joints: Array = JOINTS[i].duplicate()
    if variant == 2 and i == 3:
      # The last claw points across the knuckle instead of up at the nail.
      joints[3] = Vector2(204, 341)
    joints.append(TALONS[i] if variant == 2 else NAILS[i])
    for row in ROWS:
      var j := mini(3, floori(PROFILE[row]))
      var p: Vector2 = joints[j].lerp(joints[j + 1], PROFILE[row] - j)
      var tangent: Vector2 = (joints[j + 1] - joints[j]).normalized()
      var normal := Vector2(-tangent.y, tangent.x)
      var scale_uv := 0.88 if i >= 2 else 1.0
      # Stay inside the painted edges, especially beside the exposed bones.
      var extra := 0.0
      if PROFILE[row] <= 3.0:
        scale_uv *= RADII[variant][row] / RADII[0][row]
      elif variant == 2:
        scale_uv *= 0.66 if i < 2 else 0.48
      else:
        extra = 6.0
      result.append((p - normal * (DARK_SIDE[row] + extra) * scale_uv) / ART_SIZE)
      result.append((p + normal * (LIT_SIDE[row] + extra) * scale_uv) / ART_SIZE)
  return result

func pose(time: float, level: int, age: float) -> void:
  clock = time
  stage = clampi(level, 0, RADII.size() - 1)
  surge = age
  queue_redraw()

func _draw() -> void:
  for side in [-1, 1]:
    var stride := clock * 0.239 + (0.22 if side < 0 else 0.72)
    var cycle := fposmod(stride, 1.0)
    var hold := smoothstep(0.00, 0.17, cycle) * (1.0 - smoothstep(0.74, 0.99, cycle))
    if hold < 0.01:
      continue
    var plant := 18 + 82 * sin(floorf(stride) * 2.31 + side * 1.7)
    var y := plant + 46 * (1.0 - smoothstep(0.0, 0.28, cycle)) + 24 * smoothstep(0.64, 1.0, cycle)
    var pulse := 1.0 - smoothstep(0, 0.22, abs((198 - y) / 420 - 1.27 * surge))
    draw_set_transform(Vector2(side * 145, y), 0, Vector2(-side, 1))
    _hand(y, cycle, hold, pulse)
  draw_set_transform(Vector2.ZERO)

func _hand(y: float, cycle: float, hold: float, pulse: float) -> void:
  var points := PackedVector2Array()
  var colors := PackedColorArray()
  var contact := PackedVector2Array()
  var shadows := PackedColorArray()
  var wrist := Vector2(-29 + 4 * (1 - hold), 1.5)
  var back := PackedVector2Array([wrist])
  for i in DIGIT_COUNT:
    # The fingertips contact the lip in sequence. Knuckles lift before the nails
    # slip off, changing the outline and the width of the shadow independently.
    var t := cycle - (0.023 + 0.008 * stage) * i
    var press := smoothstep(0.02, 0.30 - 0.05 * stage, t) * (1.0 - smoothstep(0.60, 0.88, t))
    var flex := 0.5 + 0.5 * sin(clock * 4.1 - 1.23 * i + y * 0.014)
    var contact_y: float = (i - 1.5) * SPACING[stage]
    var room := 1.0 - smoothstep(-46.0, 21.0, y + contact_y)
    var grip := press * (0.78 + 0.22 * flex)
    var size_ratio: float = SIZES[i]
    var fan := (i - 1.4) * (0.17 + 0.05 * stage - grip * 0.11) - 0.28 - 0.06 * flex
    var root := wrist + Vector2(0.9, 7) * i
    var joint := Vector2(-14.5 + 6.3 * room - 1.9 * absf(i - 1.0) - 3 * (1 - grip), contact_y + 4 * flex)
    var pose_points := PackedVector2Array([root, joint])
    var turn := 0.74 + 0.38 * (1 - grip) - 0.46 * room
    var dip := 0.68 + 0.29 * (1 - grip) - 0.59 * grip * room
    var curl := 0.91 + 0.27 * (1 - flex) - 0.53 * grip * room
    joint += Vector2.from_angle(fan) * 18 * size_ratio * cos(turn)
    pose_points.append(joint)
    joint += Vector2.from_angle(fan + 0.32 + 0.14 * flex) * 15 * size_ratio * cos(dip)
    pose_points.append(joint)
    var hook := 0.73 - 0.22 * grip
    if stage == 2:
      hook += 0.38 * grip
    joint += Vector2.from_angle(fan + hook) * TIP_LENGTH[stage] * size_ratio * cos(curl)
    pose_points.append(joint)
    # Roll the wrist further around the edge next to the description.
    var overlap := maxf(0.0, joint.x - (17 + 30 * room))
    for j in range(1, pose_points.size()):
      pose_points[j].x -= overlap * (0.48 + 0.13 * j)
    if stage == 0:
      back.append(pose_points[1])
      if i == DIGIT_COUNT - 1:
        back.append(root)
    _strip(pose_points, size_ratio, grip, pulse, points, colors, contact, shadows)
  var alpha := Color(1, 1, 1, hold)
  for j in colors.size():
    colors[j] *= alpha
    shadows[j] *= alpha
  # A single continuous cast shadow ties all four fingers to the card surface.
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, contact, shadows)
  if stage == 0:
    draw_colored_polygon(back, Color("254958", hold))
  _wrist(hold, pulse, wrist)
  for digit in DIGIT_COUNT:
    var underside := PackedVector2Array()
    var top := PackedVector2Array()
    for row in ROWS:
      var k := (digit * ROWS + row) * 2
      underside.append(points[k])
      top.append(points[k + 1])
    draw_polyline(underside, Color(SHADE, hold), 2.4, true)
    draw_polyline(top, Color(RIM, hold), 2.55, true)
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, points, colors,
    uv_sets[stage], PackedInt32Array(), PackedFloat32Array(), portraits[stage].get_rid())

func _wrist(hold: float, pulse: float, root: Vector2) -> void:
  # The carpal bones fold back behind the rim. Fade into the same smoke as
  # the card, leaving no hard vertical cut where the fingers join the wrist.
  var seam := PackedVector2Array([root + Vector2(-1,-6), root + Vector2(9,4),
    Vector2(-40,7), Vector2(-17,22),
    Vector2(-44,22), Vector2(-20,32),
    Vector2(-37,39), Vector2(-16,37),
    Vector2(-18,53), Vector2(-7,39),
    Vector2(0,56), Vector2(0,42)])
  var uv := PackedVector2Array([Vector2(512,373), Vector2(412,394),
    Vector2(532,411), Vector2(425,457),
    Vector2(545,449), Vector2(455,500),
    Vector2(568,489), Vector2(473,540),
    Vector2(588,546), Vector2(487,590),
    Vector2(622,590), Vector2(533,643)])
  var tints := PackedColorArray()
  for j in uv.size():
    uv[j] /= ART_SIZE
    var a := (1.0 - smoothstep(5,11,j)) * hold
    tints.append(Color(0.9 + 0.25 * pulse, 0.96, 1.0, a))
  var edge := PackedVector2Array([seam[0],seam[2],seam[4],seam[6],seam[8],seam[10]])
  draw_polyline_colors(edge,[Color(RIM,hold),Color(RIM,hold),Color(RIM,hold),Color(RIM,hold*0.8),Color(RIM,hold*0.31),Color(RIM,0)],3.5,true)
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles.slice(0,30), seam, tints, uv,
    PackedInt32Array(), PackedFloat32Array(), portraits[stage].get_rid())

func _strip(bones: PackedVector2Array, size_ratio: float, grip: float, pulse: float,
    points: PackedVector2Array, colors: PackedColorArray, contact: PackedVector2Array, shadows: PackedColorArray) -> void:
  var centers := PackedVector2Array()
  for u in PROFILE:
    var j := mini(3, floori(u))
    centers.append(bones[j].lerp(bones[j + 1], u - j))
  for row in ROWS:
    var p := centers[row]
    var tangent := (centers[mini(ROWS - 1, row + 1)] - centers[maxi(0, row - 1)]).normalized()
    var radius: float = RADII[stage][row] * size_ratio
    var v := Vector2(tangent.y, -tangent.x) * radius
    var lift := 1.0 - smoothstep(1.0, 4.0, PROFILE[row]) * grip
    var cast := Vector2(2.1 + lift * 3.2, 2.4 + lift * 3.1)
    var light := 0.80 + 0.28 * smoothstep(0.0, 1.5, PROFILE[row]) + pulse * 0.24
    points.append(p - v)
    points.append(p + v)
    colors.append(Color(0.88, 0.96, 1.0) * Color(light, light, light))
    colors.append(Color(light, light, light))
    contact.append(p - v * 1.07 + cast)
    contact.append(p + v * 1.07 + cast)
    var shade := Color(SHADE, (0.65 - 0.32 * lift) * smoothstep(-10, 3, p.x))
    shadows.append(shade)
    shadows.append(shade)
