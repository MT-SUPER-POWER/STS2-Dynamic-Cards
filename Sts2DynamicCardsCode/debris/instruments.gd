extends RefCounted

# Assemble once. The gauge, exposed copper and torn tape share one batch,
# including all the independent pivots and the shadow under the ribbon.
const Surface := preload("res://Sts2DynamicCards/debris/instruments.gdshader")
const BLACK := Color("1a1418")
const SMUT := Color("32272a")
const STEEL := Color("655953")
const BRASS := Color("ad7141")
const GLINT := Color("ffe0a0")
const BONE := Color("d8c9a5")
const RED := Color("c93216")
const GOLD := Color("ecac22")

static var assembly: ArrayMesh
var part := 0
var positions := PackedVector2Array()
var colors := PackedColorArray()
var tags := PackedVector2Array()
var indices := PackedInt32Array()
var transform := Transform2D.IDENTITY

static func make() -> MeshInstance2D:
  if not assembly:
    assembly = new()._bake()
  var node := MeshInstance2D.new()
  node.mesh = assembly
  node.material = ShaderMaterial.new()
  node.material.shader = Surface
  return node

func _bake() -> ArrayMesh:
  _vents()
  _vial()
  _gauge()
  _wires()
  _tape()
  _screw(Vector2(139,71),3.5,.29)
  _screw(Vector2(-139,-18),3.9,2.38)
  _screw(Vector2(-36,196),3.5,-.6)
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = positions
  arrays[Mesh.ARRAY_COLOR] = colors
  arrays[Mesh.ARRAY_TEX_UV] = tags
  arrays[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  mesh.custom_aabb = AABB(Vector3(-184,-230,-1),Vector3(368,482,2))
  return mesh

func _fill(points: PackedVector2Array, tint: Color) -> void:
  var first := positions.size()
  for p in points:
    positions.append(transform*p)
    colors.append(tint)
    tags.append(Vector2(part,0.))
  for index in Geometry2D.triangulate_polygon(points):
    indices.append(first+index)

func _rect(box: Rect2, color: Color) -> void:
  var p := box.position
  var q := box.end
  _fill([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)],color)

func _line(a: Vector2,b: Vector2,color: Color,width: float) -> void:
  var outer := (b-a).normalized().orthogonal()*width*.5
  _fill([a+outer,b+outer,b-outer,a-outer],color)

func _stroke(points: PackedVector2Array,color: Color,width: float) -> void:
  for i in range(1,points.size()):
    _line(points[i-1],points[i],color,width)

func _circle(p: Vector2,r: float,color: Color) -> void:
  var shape := PackedVector2Array()
  var count := 24 if r>8. else 12
  for i in count:
    shape.append(p+Vector2.from_angle(TAU*i/count)*r)
  _fill(shape,color)

func _arc(p: Vector2,r: float,start: float,end: float,count: int,color: Color,width: float) -> void:
  var line := PackedVector2Array()
  for i in count+1:
    line.append(p+Vector2.from_angle(lerpf(start,end,float(i)/count))*r)
  _stroke(line,color,width)

func _screw(p: Vector2,r: float,angle: float) -> void:
  _circle(p+Vector2(1,2),r+1.,Color("110d12aa"))
  _circle(p,r,BLACK)
  _circle(p,r*.78,STEEL)
  _arc(p,r*.69,2.96,5.93,10,BONE,1.1)
  var v := Vector2.from_angle(angle)*r*.54
  _line(p-v,p+v,BLACK,1.4)

func _plate(p: Vector2,w: float,h: float,rot: float) -> void:
  transform = Transform2D(rot,p)
  var pts := PackedVector2Array([Vector2(0,4),Vector2(3,0),Vector2(w-5,0),Vector2(w,5),Vector2(w,h-3),Vector2(w-4,h),Vector2(0,h-5)])
  _fill(pts,SMUT)
  _stroke(pts,BLACK,2.2)
  pts = PackedVector2Array([Vector2(1,4),Vector2(3,1),Vector2(w-6,1),Vector2(w-1,5),Vector2(w-2,h-5),Vector2(w-6,h-3),Vector2(9,h-8),Vector2(2,h-8)])
  _fill(pts,Color("8a7967"))
  _fill([Vector2(2,4),Vector2(w-5,2),Vector2(w-3,h*.36),Vector2(w-9,h-11),Vector2(3,h-9)],BONE)
  _stroke([Vector2(1,h-6),Vector2(1,4),Vector2(4,1),Vector2(w-5,1)],Color("fff1cf"),1.32)

func _vents() -> void:
  # A short buckled, cream-coloured exhaust grille set into the left rail.
  _plate(Vector2(-149,-113),19.,66.,-.026)
  _screw(Vector2(8,8),3.55,.73)
  for j in 4:
    var y := 16.+j*6.2
    _line(Vector2(4,y+1),Vector2(15,y-1),Color("fff0cd"),3.1)
    _line(Vector2(4,y),Vector2(15,y-2),SMUT,2.6)
  _line(Vector2(2,42),Vector2(16,40),Color("8d2716"),4.)
  _line(Vector2(3,42),Vector2(11,41),Color("cf4820"),1.5)
  _rect(Rect2(4,49,9,6),BLACK)
  part = 1
  _rect(Rect2(5,50,7,4),Color("ff5113"))
  part = 2
  _rect(Rect2(-6,38,28,28),Color("ff2e06"))
  part = 0
  transform = Transform2D.IDENTITY
  # An uneven enamel break at the lower foot.
  _stroke([Vector2(-147,-58),Vector2(-141,-63),Vector2(-141,-69),Vector2(-137,-70)],SMUT,1.23)

func _vial() -> void:
  # A narrow observation tube above the caution strap. Its level bobs.
  transform = Transform2D(.037,Vector2(140,7))
  _rect(Rect2(-8,-26,17,55),Color("211b1a"))
  _rect(Rect2(-6,-24,12,50),Color("594137"))
  _rect(Rect2(-3.5,-23,7,47),Color("21171a"))
  part = 3
  _rect(Rect2(-4,-23,8,46),Color("ed7515"))
  part = 0
  _line(Vector2(-4,-21),Vector2(-4,18),Color("fff6dabc"),1.26)
  _line(Vector2(3,-21),Vector2(3,-12),Color("fff6dabc"),1.6)
  for k in 5:_line(Vector2(8,-14+k*6),Vector2(5,-14+k*6),BONE,.92)
  for sign_y in [-1,1]:
    var v := float(sign_y)*24.
    _rect(Rect2(-10,v-4,20,8),BLACK)
    _rect(Rect2(-9,v-3,18,5),BRASS)
    _line(Vector2(-8,v-2),Vector2(8,v-2),GLINT,1.3)
    _rect(Rect2(3,v-2,3,4),STEEL)
  transform = Transform2D.IDENTITY

func _gauge() -> void:
  # Broken steam line under the gauge housing.
  _rect(Rect2(-144,74,12,16),BLACK)
  _rect(Rect2(-143,75,10,14),STEEL)
  var pipe := [Vector2(-138,78),Vector2(-138,116),Vector2(-142,131),Vector2(-151,142)]
  _stroke(pipe,BLACK,7.)
  _stroke(pipe,BRASS,4.4)
  _stroke(pipe,GLINT,1.45)
  for y in [79,84,128]:
    _line(Vector2(-145,y),Vector2(-133,y),BLACK,4.)
    _line(Vector2(-145,y),Vector2(-133,y),BONE,2.3)
  var foot := [Vector2(-140,176),Vector2(-140,163),Vector2(-145,156)]
  _stroke(foot,BLACK,6.)
  _stroke(foot,BRASS,3.7)
  _line(Vector2(-145,171),Vector2(-135,171),BLACK,6.)
  _line(Vector2(-145,170),Vector2(-135,170),BONE,2.)
  part = 6
  _line(Vector2(-145,156),Vector2(-151,142),BRASS,3.7)
  part = 4
  transform = Transform2D(-.51,Vector2(-140,109))
  _circle(Vector2(2,3),17.7,Color("160f14b0"))
  _circle(Vector2.ZERO,17.2,BLACK)
  _circle(Vector2.ZERO,15.6,BRASS)
  _arc(Vector2.ZERO,15.35,2.55,5.69,25,GLINT,1.53)
  _circle(Vector2.ZERO,13.52,SMUT)
  _circle(Vector2.ZERO,11.8,BONE)
  _arc(Vector2.ZERO,8.6,-1.04,.23,12,RED,2.95)
  for i in 11:
    var dir := Vector2.from_angle(lerpf(-3.66,.41,float(i)/10.))
    _line(dir*10.,dir*(6.7 if i%2==0 else 8.7),SMUT,1.)
  part = 5
  _line(Vector2(-3.7,0),Vector2(11,0),RED,1.75)
  part = 4
  _circle(Vector2.ZERO,2.1,BLACK)
  part = 7
  _stroke([Vector2(-11,3),Vector2(-6,2),Vector2(-3,6),Vector2(2,8),Vector2(4,11)],SMUT,1.)
  _stroke([Vector2(-6,2),Vector2(-4,0),Vector2(-7,-7)],STEEL,1.)
  part = 4
  _arc(Vector2.ZERO,10.3,3.52,4.88,8,Color("fff9dcbb"),1.)
  transform = Transform2D.IDENTITY
  part = 0

func _wires() -> void:
  part = 8
  _fill([Vector2(133,-109),Vector2(139,-105),Vector2(136,-98),Vector2(141,-95),Vector2(134,-91),Vector2(132,-98)],Color("161923"))
  _fill([Vector2(133,-109),Vector2(139,-105),Vector2(135,-104),Vector2(133,-99)],Color("efce84"))
  _fill([Vector2(133,-80),Vector2(143,-87),Vector2(140,-76)],Color("85412a"))
  _line(Vector2(133,-80),Vector2(143,-87),Color("e38e43"),1.45)
  for j in 2:
    part = 8+j
    var root_p := Vector2(137,-116) if j==0 else Vector2(139,-77)
    var side := 1. if j==0 else -1.
    var wire_color := Color("b69053") if j==0 else Color("b34e31")
    var elbow := root_p+Vector2(16.,side*2.)
    var bend := root_p+Vector2(6.,side*16.)
    var end := root_p+Vector2(19.-11.*j,side*(15.-6.*j))
    var points_wire := PackedVector2Array()
    for i in 10:
      points_wire.append(root_p.bezier_interpolate(elbow,bend,end,float(i)/9.))
    _stroke(points_wire,Color("170f1c"),3.3)
    _stroke(points_wire,wire_color,1.69)
    for k in 4:
      _line(points_wire[k]-Vector2(.13,.6),points_wire[k+1]-Vector2(.13,.6),Color("fff0b4",.47),.56)
    var axis := (end-bend).normalized()
    for k in range(-1,2):
      var tip := end+axis.rotated(k*.47)*(3.3+k*.87)
      _line(end,tip,Color("f5ae58"),.81)
  part = 0

func _tape() -> void:
  for layer in 2:
    part = 10+layer
    for k in 25:
      var u := k/24.
      for j in 7:
        var v := j/3.-1.
        var last := positions.size()
        positions.append(Vector2(u,v))
        tags.append(Vector2(part,0.))
        colors.append(Color.WHITE)
        if j>0 and k>0:
          indices.append_array([last-8,last-7,last, last,last-1,last-8])
  part = 0
  _screw(Vector2(140,151),5.4,1.68)
  part = 12
  _screw(Vector2(100,197),4.6,.24)
  part = 0
