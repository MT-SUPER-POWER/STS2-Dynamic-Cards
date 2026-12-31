extends RefCounted

# Work in the original portrait's pixel coordinates. Its entire surface is
# retained beneath the moving parts. The same contours define the sockets
# in that surface and the faces lifted out of them, at exactly 1:4 scale.
const SCREW := 7
const CHIP := 8
const GOLD := 9
const COUNT := 18
const CENTERS := [
  Vector2(618,586), Vector2(922,354), Vector2(682,389), Vector2(547,464),
  Vector2(807,631), Vector2(739,445), Vector2(433,546), Vector2(193,480),
  Vector2(856,432), Vector2(563,575), Vector2(586,433), Vector2(234,194),
  Vector2(382,303), Vector2(184,393), Vector2(240,419), Vector2(689,572),
  Vector2(575,335), Vector2(90,598)
]
const CUTS := [
  [572,573, 589,559, 619,553, 634,554, 638,561, 654,564, 664,575,
    660,585, 664,600, 657,617, 613,605, 604,610],
  [856,393, 859,379, 884,375, 892,367, 903,367, 916,353, 929,331,
    950,314, 982,311, 993,321, 985,340, 970,339, 971,350, 980,357,
    977,375, 964,383, 949,378, 942,355, 921,377, 921,395, 905,391,
    887,402, 865,404],
  [658,384, 662,378, 681,370, 702,377, 710,390, 700,405, 682,408, 662,403],
  [524,441, 529,434, 539,435, 546,443, 556,430, 567,435, 570,448,
    560,458, 559,483, 550,497, 534,489, 539,466],
  [777,601, 777,574, 788,565, 810,570, 853,606, 867,646, 862,691,
    852,701, 844,691, 819,697, 824,663, 832,647, 826,637, 811,649,
    779,652, 750,644, 751,624, 768,611, 791,624, 819,621, 807,605, 787,600],
  [643,444, 653,413, 671,410, 713,418, 754,398, 790,408, 813,419,
    828,439, 835,441, 833,473, 793,473, 818,484, 757,493, 714,476,
    681,479, 660,470],
  [312,489, 322,446, 358,435, 409,463, 480,505, 512,546, 553,651,
    536,662, 541,652, 524,637, 507,639, 487,653, 481,650, 493,632,
    475,583, 464,570, 439,544, 404,527, 390,534, 378,525, 389,509,
    356,493, 337,502],
  [89,399, 112,407, 120,406, 137,417, 142,423, 171,426, 167,435,
    186,445, 189,451, 202,452, 203,458, 225,457, 234,450, 252,454,
    277,463, 294,481, 291,521, 283,534, 244,568, 206,563, 193,535,
    186,513, 174,508, 167,494, 153,488, 151,477, 139,471, 135,460,
    122,456, 117,440, 112,429, 92,408],
  [839,431, 846,421, 861,418, 876,425, 876,437, 865,448, 856,451, 845,444],
  [552,564, 571,563, 573,588, 552,585],
  [576,433, 591,423, 597,430, 585,444],
  [224,194, 242,183, 243,201, 230,203],
  [375,310, 379,294, 389,296, 386,312],
  [175,388, 189,382, 195,402, 183,402],
  [231,413, 247,410, 250,427, 232,428],
  [677,568, 697,563, 701,577, 684,581],
  [563,330, 582,325, 585,344, 565,342],
  [72,590, 99,581, 96,608, 71,617]
]
# The eight outer fragments are cut from the same print, with uniform
# scaling about their original pivots. Each group has room for independent
# drift on the outside of the card. Fields are x, y, radius and contour.
const RIM := [
  Vector4(-174, -73, 12.5, 0), Vector4(-196, -99, 5, 10),
  Vector4(-192, -41, 6.3, 2), Vector4(-164, -34, 3.7, 14),
  Vector4(111, -231, 8.6, 8), Vector4(80, -237, 5, 13),
  Vector4(173, 112, 12, 5), Vector4(194, 82, 5.7, 11)
]
# Break across existing facets for the four chips. Coordinates are still
# original pixel positions. The full silhouettes stay in the illustration.
const RIM_CHIPS := {
  0: [0,2,3,6,9,10,11],
  2: [0,2,4,6,7],
  5: [0,1,3,4,8,12,13,15],
  8: [0,1,3,5,6]
}
const IMAGE := Vector2(1000,760)
const CORNER := Vector2(-125,-168)
static var field: ArrayMesh
static var border: ArrayMesh
static var backing: ArrayMesh
static var rest := PackedVector3Array()

var points := PackedVector2Array()
var uv := PackedVector2Array()
var indices := PackedInt32Array()

static func _contour(id: int) -> PackedVector2Array:
  var shape := PackedVector2Array()
  var data: Array = CUTS[id]
  for j in range(0,data.size(),2):
    shape.append(Vector2(data[j],data[j+1]))
  return shape

static func positions() -> PackedVector3Array:
  if rest.is_empty():
    assert(CENTERS.size()==COUNT and CUTS.size()==COUNT)
    for i in COUNT:
      var pivot: Vector2 = CENTERS[i]
      var radius := 0.
      for p in _contour(i):
        radius = maxf(radius,p.distance_to(pivot))
      var home := CORNER+pivot*.25
      rest.append(Vector3(home.x,home.y,radius*.25))
  return rest

static func backdrop() -> ArrayMesh:
  if not backing:
    backing = new()._backdrop()
  return backing

static func mesh(rim: bool) -> ArrayMesh:
  if rim:
    if not border:
      border = new()._build(true)
    return border
  if not field:
    field = new()._build(false)
  return field

func _backdrop() -> ArrayMesh:
  # One full, uncut print plus small patches just under the moving pieces.
  for v in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
    points.append(CORNER+v*IMAGE*.25)
    uv.append(v)
  indices.append_array([0,1,2,0,2,3])
  for i in COUNT:
    var contour := _contour(i)
    var first := points.size()
    for p in contour:
      var q: Vector2 = p + (p-CENTERS[i]).normalized()*1.1
      points.append(CORNER + q*.25)
      uv.append(Vector2((i+1)*2,0)+q/IMAGE)
    for k in Geometry2D.triangulate_polygon(contour):
      indices.append(first+k)
  return _finish()

func _build(rim: bool) -> ArrayMesh:
  var homes := positions()
  for i in (RIM.size() if rim else COUNT):
    var id := int(RIM[i].w) if rim else i
    var outline := _contour(id)
    if rim and id < GOLD:
      var chip := PackedVector2Array()
      for index in RIM_CHIPS[id]:
        chip.append(outline[index])
      outline = chip
    var shape := PackedVector2Array()
    for p in outline:
      shape.append((p-CENTERS[id])/(homes[id].z*4.))
    var offset := Vector2(2*i,0)
    if not rim and i==SCREW:
      _quad(offset+Vector2(0,8))
    _quad(offset+Vector2(0,2))
    var first := points.size()
    for j in outline.size():
      points.append(shape[j])
      uv.append(offset+outline[j]/IMAGE)
    var triangles := Geometry2D.triangulate_polygon(outline)
    assert(not triangles.is_empty(), "Debris polygon %s" % id)
    for j in triangles:
      indices.append(first + j)
    # Only rock and metal silhouettes need a thin, sun-facing lip.
    if id < GOLD:
      for j in outline.size():
        var k := (j + 1) % outline.size()
        var normal := (shape[k]-shape[j]).orthogonal().normalized()
        var base := points.size()
        for v in [j,k]:
          for d in [0,1]:
            points.append(shape[v])
            uv.append(offset + Vector2(.5,4.5 + 2*d) + normal * .45)
        indices.append_array([base,base+1,base+2, base+2,base+1,base+3])
  return _finish()

func _finish() -> ArrayMesh:
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = points
  arrays[Mesh.ARRAY_TEX_UV] = uv
  arrays[Mesh.ARRAY_INDEX] = indices
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
  result.custom_aabb = AABB(Vector3(-410,-530,-1),Vector3(820,950,2))
  return result

func _quad(offset: Vector2) -> void:
  var start := points.size()
  for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
    points.append(corner)
    uv.append(offset + corner)
  indices.append_array([start,start+1,start+2, start,start+2,start+3])
