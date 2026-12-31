extends RefCounted

# The intact reflection stays live. This texture only records where and
# when stresses arrive in the glass, in the print's 1000 by 760 coordinates.
# Baked once and shared across all BadLuck cards.
const TIP := Vector2(520,230)
const DURATION := .34
const KNOTS := [Vector2(392,163), Vector2(280,295), Vector2(576,460),
  Vector2(520,542), Vector2(780,244)]

static var _shared_texture: ImageTexture

var arrival: Dictionary[Vector2, float] = {TIP: 0.0}
var field := Image.create(1000, 760, false, Image.FORMAT_RGBA8)

static func texture() -> ImageTexture:
  if _shared_texture == null:
    _shared_texture = new().build()
  return _shared_texture

func build() -> ImageTexture:
  # Each branch starts at a joint of an earlier one. Stagger the two long
  # seams, then turn below the eye and close the fracture under the chin.
  _trace(.242, 7., 2., [520,230, 500,236, 430,251, 280,295, 144,329, 81,351, 0,385])
  _trace(.188, 5., 2.5, [520,230, 524,211, 535,172, 552,76, 568,29, 564,0], .014)
  _trace(.204, 6., 2.6, [520,230, 541,246, 562,241, 573,226, 682,237, 780,244, 844,241, 900,218], .024)
  _trace(.224, 6.5, 3., [520,230, 499,227, 465,208, 411,205, 392,163, 310,121, 259,86, 125,0], .030)
  _trace(.194, 5.5, 4., [520,230, 532,252, 544,329, 576,460], .049)
  _trace(.205, 5., 3.6, [520,230, 502,254, 467,297, 409,373, 336,452], .064)
  _trace(.19, 2.7, 1.3, [392,163, 370,95, 357,0])
  _trace(.218, 2., 1.1, [535,172, 470,145, 397,146, 335,107])
  _trace(.235, 2.7, 1.5, [780,244, 746,193, 723,129, 659,38])
  _trace(.237, 2., .9, [280,295, 258,166, 133,79])
  _trace(.246, 3.1, 2.7, [280,295, 319,371, 336,452], .012)
  _trace(.25, 3., 1., [900,218, 927,295, 899,345, 976,404])
  _trace(.278, 2.5, 1.1, [573,226, 559,251, 608,272, 724,269], .052)
  _trace(.276, 3., 1.3, [144,329, 80,226, 0,181])
  _trace(.288, 3.5, 1.7, [336,452, 277,510, 179,593, 132,669])
  _trace(.272, 3.1, 3.8, [336,452, 420,514, 520,542])
  _trace(.264, 3.8, 1.8, [576,460, 644,467, 721,476])
  _trace(.272, 3.2, 2.4, [576,460, 555,517, 520,542])
  _trace(.297, 1.9, 1.2, [555,517, 612,503, 682,480])
  _trace(.31, 3., 1., [520,542, 536,584, 609,646, 628,685, 647,760])
  _trace(.3, 1.8, .8, [336,452, 321,424, 259,405, 200,354, 184,322])
  _trace(.314, 1.5, .9, [659,38, 781,63, 845,103, 882,0])
  _trace(.32, 1.5, .7, [659,38, 568,29, 457,6, 399,17, 358,7])
  return ImageTexture.create_from_image(field)

func _trace(finish: float, width: float, tail: float, points: Array, lag := .0) -> void:
  var a := Vector2(points[0], points[1])
  var start := arrival[a]+lag
  var path := PackedVector2Array([a])
  var length := .0
  for i in range(2, points.size(), 2):
    var b := Vector2(points[i], points[i+1])
    length += path[-1].distance_to(b)
    path.append(b)
  var distance := .0
  for i in range(1, path.size()):
    var b := path[i]
    var before := distance/length
    distance += a.distance_to(b)
    var after := distance/length
    var at := lerpf(start,finish,after)
    arrival[b] = minf(arrival.get(b, INF), at)
    _segment(a,b,lerpf(start,finish,before),at,lerpf(width,tail,before),lerpf(width,tail,after))
    a = b

func _segment(a: Vector2, b: Vector2, start: float, finish: float, head: float, tail: float) -> void:
  var v := b-a
  var n := v.normalized().orthogonal()
  var at_start := a in KNOTS
  var at_end := b in KNOTS
  var pad := Vector2.ONE * (maxf(head,tail)*2.+(9. if at_start or at_end else 1.))
  var lo := Vector2i((a.min(b)-pad).max(Vector2.ZERO))
  var hi := Vector2i((a.max(b)+pad).ceil().min(Vector2(field.get_size())))
  var span := v.length()
  for y in range(lo.y,hi.y):
    for x in range(lo.x,hi.x):
      var delta := Vector2(x+.5,y+.5)-a
      var along := clampf(delta.dot(v)/v.length_squared(),.0,1.)
      var width := lerpf(head,tail,along)
      if at_start:
        width += 4.*maxf(.0,1.-along*span/23.)
      if at_end:
        width += 4.*maxf(.0,1.-(1.-along)*span/18.)
      var d := (delta-v*along).length()/width
      if d > 2.:
        continue
      var old := field.get_pixel(x,y)
      # R is time along the polyline, G is signed lateral distance,
      # B is the local thickness. The colour and shine are animated later.
      var t := lerpf(start,finish,along)/DURATION
      var side := -1. if delta.dot(n)<.0 else 1.
      var mark := Color(t,.5+side*d*.25,minf(1.,width/8.),1.)
      if old.a > .0:
        # The closest lip controls the shading, the first arrival opens it.
        if absf(old.g-.5)*4. <= d:
          mark = old
        mark.r = minf(old.r,t)
      field.set_pixel(x,y,mark)
