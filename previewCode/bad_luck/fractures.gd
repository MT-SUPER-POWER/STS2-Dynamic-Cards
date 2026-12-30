extends Node2D

# Each new fracture runs between two existing edges. Both pieces inherit
# precisely the same polyline, including its little changes in direction.
# There is no rosette of triangles around the fingertip.
const EYE := Vector2(-23, -92)
const LEFT_EXIT := Vector2(-124, -72)
const RIGHT_EXIT := Vector2(119, -77)
const CHIN := Vector2(5, -32.5)
const TOP_EXIT := Vector2(17, -162)
const TRAVEL := .00070
var pieces: Array[PackedVector2Array] = []
var cuts: Array[PackedVector2Array] = []
var arrival: Dictionary[Vector2,float] = {}
var corner_cut: int
var age := -1.
var gleam := .0

func prepare() -> void:
  pieces.append(_points([-168,-214, 168,-214, 168,214, -168,214]))
  # Register the long white seam and the fork under the chin to the print
  # (source pixels / 4, offset by the top left of the portrait).
  _cut([168,-54, 139,-67, 132,-66, 119,-77, 105,-94, 100,-113, 85,-108,
    70,-107, 46,-109, 18,-111.5, 5,-110.5, -17,-105, -55,-94, -89,-86,
    -104,-78, -124,-72, -144,-65, -168,-67])
  _cut([-55,-94, -61,-112, -74,-132, -105,-147, -120,-147, -140,-159, -168,-162])
  _cut([-74,-132, -65,-162, -61,-178, -78,-214])
  _cut([70,-107, 62,-122, 55,-139, 40,-158, 87,-177, 113,-214])
  # Cross the title between 霉 and 运. The lower branch threads the 13.
  _cut([18,-111.5, 9,-127, 12,-144, 17,-162, 5,-165, 1,-172, 0,-181, -4,-191, -19,-214])
  _cut([-65,-162, -84,-175, -119,-184, -141,-214])
  _cut([87,-177, 111,-175, 131,-180, 168,-201])
  _cut([139,-67, 122,-110, 126,-139, 111,-175])
  _cut([122,-110, 149,-93, 168,-91])
  _cut([-74,-132, -47,-138, -30,-129, -22,-117, -8,-116, 5,-110.5])
  _cut([-105,-147, -98,-129, -82,-106, -89,-86])

  # A single large pane holds the eye. Long, narrow pieces peel away
  # from the sides; several take a section of both portrait and edge.
  _cut([-168,18, -135,1, -103,-7, -72,-30, -41,-55, -19,-37, 5,-32.5,
    13.5,-38, 19,-53, 38,-52, 64,-51, 79,-33, 112,-22, 144,-29, 168,-27])
  _cut([-89,-86, -94,-55, -92,-41, -103,-7])
  _cut([-55,-94, -51,-87, -45,-72, -41,-55])
  _cut([5,-110.5, 9,-104, 11,-86, 19,-53])
  _cut([-41,-55, -23,-76, -9,-92, 5,-110.5])
  _cut([-94,-55, -111,-48, -122,-51, -168,-37])
  _cut([-122,-51, -128,-28, -135,1])
  _cut([-61,-112, -76,-109, -82,-106])
  _cut([105,-94, 87,-72, 86,-52, 79,-33])
  _cut([87,-72, 77,-74, 50,-64, 38,-52])
  _cut([132,-66, 117,-47, 112,-22])

  _cut([-168,69, -134,76, -108,73, -72,96, -40,99, -23,114, 19,117,
    46,101, 64,102, 88,86, 116,89, 138,80, 168,77])
  _cut([-72,-30, -86,9, -80,20, -96,51, -108,73])
  _cut([-80,20, -59,32, -40,60, -40,99])
  _cut([5,-32.5, 9,-22, 27,-6, 32,3, 21,22, -5,43, -2,70, 19,117])
  _cut([79,-33, 70,-6, 80,32, 64,68, 64,102])
  _cut([80,32, 103,45, 111,58, 138,80])
  _cut([103,45, 140,7, 168,-1])
  _cut([21,22, 32,35, 45,36, 64,68])
  _cut([-40,60, -19,55, -5,43])
  _cut([-96,51, -125,32, -168,48])

  _cut([-108,73, -105,114, -81,153, -88,184, -115,214])
  _cut([19,117, 2,131, -10,143, -10,152, -10,161, -10,168, -26,181, -63,214])
  _cut([88,86, 75,145, 64,161, 69,187, 50,214])
  _cut([75,145, 101,159, 128,162, 168,188])
  _cut([-81,153, -53,151, -28,156, -10,143])
  _cut([-26,181, 7,198, 15,214])
  corner_cut = cuts.size()
  _cut([-105,114, -128,137, -140,166, -168,181])
  _cut([-128,137, -139,132, -168,142])
  _cut([116,89, 139,113, 168,118])
  _route_cracks()

# Travel follows the actual length of each fault. A secondary crack has to
# wait for the main one to reach their intersection.
func _route_cracks() -> void:
  var links: Dictionary[Vector2,Array] = {}
  for line in cuts:
    for i in range(1,line.size()):
      var a := line[i-1]
      var b := line[i]
      links.get_or_add(a,[]).append(b)
      links.get_or_add(b,[]).append(a)
  arrival = {LEFT_EXIT: .0, RIGHT_EXIT: .025, TOP_EXIT: .013, CHIN: .008}
  var queue := arrival.keys()
  var cursor := 0
  while cursor < queue.size():
    var a: Vector2 = queue[cursor]
    cursor += 1
    for b: Vector2 in links[a]:
      var time := arrival[a]+a.distance_to(b)*TRAVEL
      if time < arrival.get(b,INF):
        arrival[b] = time
        queue.append(b)
  assert(arrival.size() == links.size())

func _rim(p: Vector2) -> Vector2:
  var arc := (p.abs()-Vector2(125,186)).max(Vector2.ZERO)
  return p - p.sign()*(arc-arc.limit_length(23.6))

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
  # Two panes can share both endpoints along an existing fault. Only split
  # the pane containing the new path, otherwise the cut folds over its neighbour.
  var middle := floori(line.size() * .5)
  var inside := line[middle-1].lerp(line[middle], .5)
  for index in pieces.size():
    var shape := pieces[index]
    if not Geometry2D.is_point_in_polygon(inside, shape):
      continue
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

func present(since_spread: float, look: Vector2) -> void:
  age = since_spread
  gleam = .5+.5*look.x
  queue_redraw()

func _draw() -> void:
  # These three short edge flaws stay unchanged throughout the portrait beat.
  # Then continue from the painted exits, without re-striking the centre.
  for i in cuts.size():
    var line := cuts[i]
    if i > 1 and age < .0 and i != corner_cut:
      continue
    for k in range(1,line.size()):
      var a := line[k-1]
      var b := line[k]
      var old := (i == 0 and minf(a.x,b.x) > 117.) or (i == 1 and maxf(a.x,b.x) < -114.)
      old = old or (i == corner_cut and maxf(a.x,b.x) < -124.)
      var local := 1. if old else age-minf(arrival[a],arrival[b])
      if local <= .0:
        continue
      var ratio := minf(1.,local/(a.distance_to(b)*TRAVEL))
      if arrival[b] < arrival[a]:
        a = b.lerp(a,ratio)
      else:
        b = a.lerp(b,ratio)
      var near_exit := .0 if old else 1.-smoothstep(.0,.073,age-local)
      _stroke(_rim(a),_rim(b),i,.70+.24*sin(k*3.8+i*1.41),local,near_exit)
  _spur(_points([-140,-159, -136,-166, -136,-172, -132,-180]),1)
  _spur(_points([132,-66, 137,-72, 146,-76]),2)
  _spur(_points([-140,166, -134,168, -119,166]),3)

func _spur(path: PackedVector2Array, id: int) -> void:
  for i in range(1,path.size()):
    _stroke(path[i-1],path[i],id,.72*(1.-.75*i/path.size()),1.)

func _stroke(a: Vector2, b: Vector2, id: int, width: float, local: float, near_exit := .0) -> void:
  if a.is_equal_approx(b):
    return
  var normal := (b-a).normalized().orthogonal()
  var reflected := absf(normal.dot(Vector2.from_angle(gleam*1.8+id*.19)))
  var flash := 1.-smoothstep(.008,.068,local)
  var brightness := .27+.68*reflected*reflected+.38*flash
  var open := smoothstep(.0,.025,local)
  var lip := width*(.42+.58*open)*(1.+.87*near_exit)
  var core := Color(.009,.045,.067).lerp(Color(.40,.018,.074),near_exit)
  core.a = .9*open
  draw_line(a,b,core,lip)
  var offset := normal*lip*.48
  draw_line(a+offset,b+offset,Color(.83,1.,1.,brightness),.28+.18*reflected)
