extends RefCounted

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
const RADII := [
  [6.5, 7.2, 8.1, 9.0, 7.6, 7.1, 8.1, 6.8, 6.6, 7.4, 6.8, 5.9, 3.1],
  [5.1, 4.1, 5.3, 8.8, 5.2, 4.7, 7.8, 4.5, 4.4, 6.9, 5.8, 5.0, 2.3],
  [4.9, 3.5, 4.4, 8.1, 4.2, 3.9, 7.3, 3.9, 3.7, 6.6, 4.5, 2.0, 0.15],
]
const ROWS := 13
const DIGIT_COUNT := 4
const ART_SIZE := Vector2(1000, 760)
const BOUNDS := AABB(Vector3(-210.0, -260.0, -1.0), Vector3(420.0, 520.0, 2.0))

static var _shared_portraits: Array[Texture2D] = []
static var _shared_uv_sets: Array[PackedVector2Array] = []

static func portraits() -> Array[Texture2D]:
  if _shared_portraits.is_empty():
    for n in RADII.size():
      _shared_portraits.append(load("res://images/packed/card_portraits/status/wither%d.png" % (n + 1)))
  return _shared_portraits

static func finger_uvs() -> Array[PackedVector2Array]:
  if _shared_uv_sets.is_empty():
    for n in RADII.size():
      _shared_uv_sets.append(_compute_uvs(n))
  return _shared_uv_sets

static func _compute_uvs(variant: int) -> PackedVector2Array:
  var result := PackedVector2Array()
  for i in DIGIT_COUNT:
    var joints: Array = JOINTS[i].duplicate()
    if variant == 2 and i == 3:
      joints[3] = Vector2(204, 341)
    joints.append(TALONS[i] if variant == 2 else NAILS[i])
    for row in ROWS:
      var j := mini(3, floori(PROFILE[row]))
      var p: Vector2 = joints[j].lerp(joints[j + 1], PROFILE[row] - j)
      var tangent: Vector2 = (joints[j + 1] - joints[j]).normalized()
      var normal := Vector2(-tangent.y, tangent.x)
      var scale_uv := 0.88 if i >= 2 else 1.0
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
