extends Node2D

# Project the posed knuckles onto a single opaque ink layer. The compositing
# pass fades the whole silhouette once, including overlaps at finger webs.
const CUFF := Color("3b2159")
const PALM := Color("956bc1")
const SHADE := Color("694291")
const FACE := Color("c3a0ef")
const TIP := Color("e0c4ff")
const LIGHT := Color("f5dbff")
const WIDTH := [1.,1.04,.94,.83,1.12]
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, front: Color, back: Color) -> void:
  var k := _points.size()
  _points.append(a)
  _points.append(b)
  _points.append(c)
  _points.append(d)
  _colors.append(front)
  _colors.append(front)
  _colors.append(back)
  _colors.append(back)
  _indices.append_array([k,k+1,k+2,k,k+2,k+3])

func _accent(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
  var k := _points.size()
  _points.append(a)
  _points.append(b)
  _points.append(c)
  _colors.append(color)
  _colors.append(color)
  _colors.append(color)
  _indices.append_array([k,k+1,k+2])

static func _project(v: Vector3) -> Vector2:
  return Vector2(v.x,-v.y)*100.

# The two sides of each joint meet at a drawn corner. Carry the light
# across the bend, leaving a narrow triangular cut on its underside.
func _finger(palm: Transform3D, f, digit: int, side: float, scale_factor: float, heel: Vector2) -> void:
  var a := _project(palm*f.base)
  var b := _project(palm*(f.base+f.proximal))
  var c := _project(palm*(f.base+f.proximal+f.middle))
  var d := _project(palm*f.tip())
  var width: float = WIDTH[digit]*scale_factor
  var u := (b-a).normalized()
  var v := (c-b).normalized()
  var w := (d-c).normalized()
  var s := u.orthogonal()*side*3.28*width
  var m := (u+v).normalized().orthogonal()*side*2.95*width
  var n := (v+w).normalized().orthogonal()*side*2.36*width
  var t := w.orthogonal()*side*1.66*width
  var cap := d-w*minf(1.32*width,.31*c.distance_to(d))
  var web := a.lerp(heel,.52)
  var bend := b.lerp(c,.30)
  var nail := c.lerp(d,.16)
  _quad(a+s,a-s,b-m,b+m,PALM,FACE)
  _quad(b+m,b-m,c-n,c+n,FACE,FACE)
  _quad(c+n,c-n,cap-t,cap+t,FACE,TIP)
  _accent(cap+t,cap-t,d,TIP)
  _accent(web,a+s,b+m,FACE)
  _accent(web,a-s,a-s*.37,SHADE)
  _quad(a-s,a-s*.42,b-m*.40,b-m,SHADE,PALM)
  _quad(b-m,b-m*.4,c-n*.51,c-n,PALM,SHADE)
  _accent(c-n,c-n*.4,d,SHADE)
  _accent(a+s,b+m,b+m*.52,TIP)
  _accent(b+m,b+m*.55,c+n,LIGHT)
  _accent(c+n,nail,d,LIGHT)
  _accent(b-m,bend,bend-m*.62,PALM)

func _hand(h, i: int) -> void:
  var palm: Transform3D = h.skeleton.transform
  var side := 1. if i%2 == 0 else -1.
  var width := palm.basis.x.length()/.62
  var wrist := _project(palm.origin)
  var first := _project(palm*h.fingers[0].base)
  var last := _project(palm*h.fingers[3].base)
  var span := (first-last).normalized()
  var center := (first+last)*.5
  var forward := (center-wrist).normalized()
  var across := forward.orthogonal()*side
  var edge := wrist+across*7.2*width
  var inside := wrist-across*7.3*width
  var tail := wrist+Vector2(-3.*side,30.) if i<2 else wrist-forward*20.
  var outer := first+span*3.3*width
  var inner := last-span*3.1*width
  var heel := wrist.lerp(center,.27)
  var thumb := edge.lerp(outer,.55)+across*1.2*width
  var fold := inside.lerp(inner,.51)-across*2.2*width
  _quad(tail-across*.6,tail+across*.6,edge,inside,CUFF,SHADE)
  _quad(edge,inside,fold,thumb,SHADE,PALM)
  _quad(thumb,fold,inner,outer,PALM,FACE)
  _accent(inside,fold,center,SHADE)
  _accent(fold,inner,center,PALM)
  _accent(edge,thumb,outer,TIP)
  _accent(thumb,outer,heel,FACE)
  # Only the open hand shows its opposing thumb in front of the rail.
  for k in range(4 if i==2 else 3,-1,-1):
    _finger(palm,h.fingers[k],k,side,width,heel)

func draw_pose(hands: Array) -> void:
  _indices.clear()
  _points.clear()
  _colors.clear()
  for i in hands.size():
    if hands[i].skeleton.visible: _hand(hands[i],i)
  queue_redraw()

func _draw() -> void:
  if not _indices.is_empty():
    RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_indices,_points,_colors)
