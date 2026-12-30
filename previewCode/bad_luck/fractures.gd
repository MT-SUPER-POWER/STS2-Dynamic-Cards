extends Node2D

# Each new fracture runs between two existing edges. Both pieces inherit
# precisely the same polyline, including its little changes in direction.
# There is no rosette of triangles around the fingertip.
const TOUCH := Vector2(8, -108)
const EYE := Vector2(-23, -92)
var pieces: Array[PackedVector2Array] = []
var cuts: Array[PackedVector2Array] = []
var corner_cut: int
var age := -1.
var gleam := .0

func prepare() -> void:
  pieces.append(_points([-168,-214, 168,-214, 168,214, -168,214]))
  # The first split connects two old nicks across the top of the reflection.
  _cut([168,-54, 139,-67, 132,-66, 119,-77, 100,-83, 76,-96, 55,-93,
    31,-104, 8,-108, -11,-118, -19,-118, -52,-134, -74,-132, -105,-147,
    -120,-147, -140,-159, -168,-162])
  _cut([-52,-134, -65,-162, -61,-178, -78,-214])
  _cut([76,-96, 95,-141, 88,-156, 90,-161, 79,-178, 113,-214])
  _cut([31,-104, 13,-133, 11,-147, -14,-174, -23,-214])
  _cut([-65,-162, -84,-175, -119,-184, -141,-214])
  _cut([88,-156, 111,-175, 131,-180, 168,-201])
  _cut([139,-67, 122,-110, 126,-139, 111,-175])
  _cut([122,-110, 149,-93, 168,-91])
  _cut([90,-161, 50,-183, 41,-214])

  # A single large pane holds the eye. Long, narrow pieces peel away
  # from the sides; several take a section of both portrait and edge.
  _cut([-168,18, -135,1, -103,-7, -72,-30, -36,-34, -19,-53, 13,-55,
    38,-43, 79,-33, 112,-22, 144,-29, 168,-27])
  _cut([-105,-147, -98,-129, -82,-106, -94,-75, -92,-61, -103,-7])
  _cut([-74,-132, -50,-111, -48,-91, -58,-72, -72,-30])
  _cut([31,-104, 26,-80, 13,-55])
  _cut([-58,-72, -30,-70, -19,-53])
  _cut([-94,-75, -111,-80, -122,-76, -168,-90])
  _cut([-122,-76, -128,-38, -135,1])
  _cut([-82,-106, -71,-101, -48,-91])
  _cut([100,-83, 87,-62, 86,-52, 79,-33])
  _cut([87,-62, 77,-64, 50,-56, 38,-43])
  _cut([132,-66, 117,-47, 112,-22])

  _cut([-168,69, -134,76, -108,73, -72,96, -40,99, -23,114, 19,117,
    46,101, 64,102, 88,86, 116,89, 138,80, 168,77])
  _cut([-72,-30, -86,9, -80,20, -96,51, -108,73])
  _cut([-80,20, -59,32, -40,60, -40,99])
  _cut([13,-55, -2,-11, 4,22, -5,43, -2,70, 19,117])
  _cut([79,-33, 70,-6, 80,32, 64,68, 64,102])
  _cut([80,32, 103,45, 111,58, 138,80])
  _cut([103,45, 140,7, 168,-1])
  _cut([4,22, 23,35, 45,36, 64,68])
  _cut([-40,60, -19,55, -5,43])
  _cut([-96,51, -125,32, -168,48])

  _cut([-108,73, -105,114, -81,153, -88,184, -115,214])
  _cut([19,117, -14,148, -26,181, -63,214])
  _cut([88,86, 75,145, 64,161, 69,187, 50,214])
  _cut([75,145, 101,159, 128,162, 168,188])
  _cut([-81,153, -53,151, -28,156, -14,148])
  _cut([-26,181, 7,198, 15,214])
  corner_cut = cuts.size()
  _cut([-105,114, -128,137, -140,166, -168,181])
  _cut([-128,137, -139,132, -168,142])
  _cut([116,89, 139,113, 168,118])

func _points(xy: Array) -> PackedVector2Array:
  var line := PackedVector2Array()
  for i in range(0, xy.size(), 2):
    line.append(Vector2(xy[i], xy[i+1]))
  return line

func _cut(xy: Array) -> void:
  var waypoints := _points(xy)
  var line := PackedVector2Array([waypoints[0]])
  for k in range(1, waypoints.size()):
    var a := waypoints[k-1]
    var b := waypoints[k]
    var side := (b-a).normalized().orthogonal()
    var segments := ceili(a.distance_to(b)/10.)
    for step in range(1, segments):
      var bias := sin(a.x*13.+b.y*31.+step*41.53)*.68
      line.append(a.lerp(b, float(step)/segments) + side*bias)
    line.append(b)
  for index in pieces.size():
    var shape := pieces[index]
    for point in [line[0], line[-1]]:
      if shape.has(point) or (absf(point.x) != 168. and absf(point.y) != 214.):
        continue
      for i in shape.size():
        if Geometry2D.get_closest_point_to_segment(point, shape[i-1], shape[i]).is_equal_approx(point):
          shape.insert(i, point)
          break
    var start := shape.find(line[0])
    var finish := shape.find(line[-1])
    if start < 0 or finish < 0:
      continue
    if start > finish:
      line.reverse()
      var temp := start
      start = finish
      finish = temp
    var first := shape.slice(0, start) + line + shape.slice(finish+1)
    var second := shape.slice(start, finish+1)
    var interior := line.slice(1, line.size()-1)
    interior.reverse()
    second.append_array(interior)
    pieces[index] = first
    pieces.append(second)
    cuts.append(line)
    return
  assert(false, "Disconnected fracture: %s" % [xy])

func present(since_touch: float, look: Vector2) -> void:
  age = since_touch
  gleam = .5+.5*look.x
  queue_redraw()

func _draw() -> void:
  # Only three short edge flaws are open at rest. The wave front follows
  # the cuts before the glass releases, including across the inscription.
  for i in cuts.size():
    var line := cuts[i]
    if i > 0 and age < .0 and i != corner_cut:
      continue
    var stroke := PackedVector2Array()
    for p in line:
      var old := (i == 0 and (p.x < -114. or p.x > 117.)) or (i == corner_cut and p.x < -124.)
      var arrival := p.distance_to(TOUCH)*.00021 + (.0 if i == 0 else .009)
      if not old and age < arrival:
        if stroke.size() > 1:
          _line(stroke, i)
        stroke.clear()
      else:
        # Clip the scratch to the silvered edge, not the sheet's padding.
        var arc := (p.abs()-Vector2(125,186)).max(Vector2.ZERO)
        var q := p - p.sign()*(arc-arc.limit_length(23.6))
        if stroke.is_empty() or q != stroke[-1]:
          stroke.append(q)
    if stroke.size() > 1:
      _line(stroke, i)
  if age < .06:
    _line(_points([-140,-159, -136,-166, -136,-172, -132,-180]), 1, true)
    _line(_points([132,-66, 137,-72, 146,-76]), 2, true)
    _line(_points([-140,166, -134,168, -119,166]), 3, true)

func _line(path: PackedVector2Array, id: int, spur := false) -> void:
  var flash := smoothstep(.0,.05,age) * (1.-smoothstep(.085,.18,age))
  for i in range(1, path.size()):
    var a := path[i-1]
    var b := path[i]
    var normal := (b-a).normalized().orthogonal()
    var reflected := absf(normal.dot(Vector2.from_angle(gleam*1.8+id*.19)))
    var brightness := .27+.68*reflected*reflected+.38*flash
    var width := .7+.24*sin(i*3.8+id*1.41)
    if spur:
      width *= 1.-.75*i/path.size()
    # Dark undercut and a thin highlight on just the illuminated lip.
    draw_line(a,b,Color(.009,.045,.067,.87),width)
    var offset := normal*width*.48
    draw_line(a+offset,b+offset,Color(.83,1.,1.,brightness),.28+.18*reflected)
