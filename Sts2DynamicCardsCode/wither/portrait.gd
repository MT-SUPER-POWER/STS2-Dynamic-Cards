extends MeshInstance2D

# All three illustrations share this pose. Each row follows a cross section
# of a limb in the 1000 × 760 source, in pairs of (left x,y / right x,y).
# Fingers overlap the palm at the knuckles so a bent finger never opens a seam.
const ART := Vector2(1000, 760)
const INK := preload("res://Sts2DynamicCards/wither/portrait.gdshader")
const FRONT := [
  # Forearm, wrist and metacarpals.
  [615,760, 741,760, 559,709, 753,693, 505,618, 696,598, 456,551, 626,552,
    445,519, 594,480, 395,498, 552,427, 312,437, 566,380, 290,392, 571,350,
    324,321, 521,278, 366,259, 456,254],
  # Index, middle, ring, little finger and thumb.
  [410,321, 485,291, 390,241, 464,217, 368,192, 436,178, 343,157, 417,124,
    321, 85, 369, 64, 327, 51, 351, 59],
  [352,339, 400,270, 298,283, 351,225, 263,239, 308,194, 225,204, 280,144,
    179,146, 228,102, 170,108, 206,105],
  [307,399, 370,330, 267,325, 316,282, 219,289, 257,239, 185,245, 228,209,
    166,211, 198,181, 165,185, 186,182],
  [304,427, 342,363, 254,403, 290,345, 219,383, 247,329,
    180,363, 211,309, 154,332, 179,297, 154,313, 169,302],
  [469,366, 574,400, 509,282, 590,350, 522,211, 608,271,
    555,162, 618,205, 592,135, 617,166],
]
const REAR := [
  [567,487, 635,595, 630,437, 699,543, 706,384, 773,476, 725,350, 793,464,
    703,278, 850,384, 737,232, 862,303, 766,235, 823,219],
  [762,298, 837,331, 789,230, 857,255, 817,175, 885,206,
    843,106, 897,146, 861, 75, 890, 92],
  [800,327, 854,360, 841,258, 886,293, 878,210, 936,242,
    891,158, 949,208, 889,147, 919,152],
  [802,350, 840,382, 851,285, 904,325, 888,254, 921,284, 899,252, 920,260],
  [791,369, 808,408, 841,330, 866,373, 881,295, 905,342, 896,301, 905,318],
  [716,361, 773,322, 694,279, 777,266, 695,220, 770,212,
    703,166, 751,165, 716,148, 739,153],
]
# Behind the arms, continue the shoulder planes and the sky all the way
# to their edges. Cutting out only the fingers would leave their silhouettes.
const SHOULDER := [
  312,34, 362,34, 274,54, 379,54, 212,86, 405,86, 159,122, 440,122,
  152,175, 463,175, 137,245, 502,245, 148,349, 577,349, 220,403, 569,403,
  307,439, 562,439, 418,513, 607,499, 450,555, 634,553, 497,627, 707,598,
  555,721, 749,694, 614,760, 738,760,
]
const CHEST := [
  570,128, 616,128, 525,190, 633,190, 491,248, 617,280, 483,385, 590,368,
]
const THROAT := [
  912,0, 1000,0, 894,34, 1000,34, 850,77, 1000,77, 827,116, 1000,116,
  795,155, 1000,155, 694,151, 1000,195, 681,267, 1000,260, 713,356, 1000,345,
  702,379, 1000,372, 565,491, 851,393, 625,595, 797,477,
]
const SKY := [
  860,340, 1000,340, 856,425, 1000,425, 853,575, 1000,575,
]
const THREADS := [
  [888,215, 889,215, 939,266, 949,261, 948,306, 963,296, 948,323, 961,326,
    922,380, 937,386, 880,433, 890,438, 873,474, 877,470, 884,480, 884,480],
  [950,309, 957,304, 953,380, 964,383, 933,454, 943,460, 880,527, 887,527,
    874,539, 879,539, 884,554, 884,554],
]

static var _skin: ArrayMesh
var ink := ShaderMaterial.new()
var stage := -1

class PortraitMesh:
  var verts := PackedVector2Array()
  var uv := PackedVector2Array()
  var parts := PackedFloat32Array()
  var indices := PackedInt32Array()

  func point(p: Vector2, layer: int, front: int, finger: int, seed := 0.0) -> void:
    verts.append(p)
    uv.append(p / ART)
    parts.append_array(PackedFloat32Array([layer, front, finger, seed]))

  func quad(i: int, stride: int) -> void:
    indices.append_array(PackedInt32Array([i, i+1, i+stride, i+1, i+stride+1, i+stride]))

  func strips(rig: Array, layer: int, front: int) -> void:
    for finger in rig.size():
      var strip: Array = rig[finger]
      for j in range(0, strip.size(), 4):
        var a := Vector2(strip[j], strip[j+1])
        var b := Vector2(strip[j+2], strip[j+3])
        var steps := 3 if layer in [2, 3] and j > 0 else 1
        for k in range(1, steps + 1):
          var start := a
          var end := b
          if steps > 1:
            start = Vector2(strip[j-4], strip[j-3]).lerp(a, float(k)/steps)
            end = Vector2(strip[j-2], strip[j-1]).lerp(b, float(k)/steps)
          for column in 5:
            point(start.lerp(end, column * .25), layer, front, finger, column * .25)
            if j > 0 and column > 0:
              quad(verts.size() - 7, 5)

  func accents() -> void:
    # Four short trails follow the projected claw tips at +2.
    for digit in range(1, 5):
      for row in 13:
        for side in 2:
          point(Vector2(side * 2 - 1, row / 12.0), 5, 1, digit)
        if row:
          quad(verts.size()-4, 2)

  func flakes() -> void:
    # The shader scatters these slivers deterministically from the erosion edge.
    for i in 48:
      var start := verts.size()
      for p: Vector2 in [Vector2(-.54,-.34), Vector2(.1,-1.), Vector2(.43,.12), Vector2(.0,1.)]:
        point(p, 6, 0, i)
      indices.append_array(PackedInt32Array([start, start+1, start+2, start, start+2, start+3]))

  func build() -> ArrayMesh:
    for y in 39:
      for x in 51:
        point(Vector2(x, y) * 20.0, 0, 0, 0)
        if x and y:
          quad(verts.size() - 53, 51)
    # Fill the occluded torso, then paint each moving hand over its own shadow.
    strips([THROAT, SKY], 1, 0)
    strips([SHOULDER, CHEST], 1, 1)
    for side in 2:
      var rig := REAR if side == 0 else FRONT
      if side == 1:
        accents()
      strips(rig, 2, side)
      strips(rig, 3, side)
    strips(THREADS, 4, 0)
    flakes()
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_TEX_UV] = uv
    arrays[Mesh.ARRAY_CUSTOM0] = parts
    arrays[Mesh.ARRAY_INDEX] = indices
    var result := ArrayMesh.new()
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
      Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    return result

func _init() -> void:
  if not _skin:
    _skin = PortraitMesh.new().build()
  mesh = _skin
  ink.shader = INK
  material = ink

func fit() -> void:
  var portrait := get_parent() as TextureRect
  if portrait:
    scale = portrait.size / ART

func set_stage(portraits: Array[Texture2D], level: int, morph: bool) -> void:
  var next := mini(level, 2)
  var previous := stage if morph and stage >= 0 else next
  stage = next
  ink.set_shader_parameter("artwork", portraits[stage])
  ink.set_shader_parameter("before", portraits[previous])
  ink.set_shader_parameter("stage", stage)
  ink.set_shader_parameter("changing", stage != previous)

func pose(time: float, age: float, strike: float, focus: float, enabled: bool) -> void:
  ink.set_shader_parameter("phase", time)
  ink.set_shader_parameter("upgrade", minf(age, 2.0))
  ink.set_shader_parameter("strike", strike)
  ink.set_shader_parameter("focus", focus)
  ink.set_shader_parameter("animated", enabled)
