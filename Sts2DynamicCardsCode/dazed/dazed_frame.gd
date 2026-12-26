extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Helmet := preload("res://Sts2DynamicCards/dazed/helmet.gdshader")
const Silk := preload("res://Sts2DynamicCards/dazed/silk.gdshader")
const DURATION := 1.47
const FLOCK := 5
const TRAIL_STEPS := 13
const AQUA := Color("24cbee")
const LILAC := Color("9874ee")
const WING := [
  Vector2(0,0), Vector2(3,-6), Vector2(10,-11), Vector2(17,-13),
  Vector2(15,-5), Vector2(10,-1), Vector2(5,0)
]
const WING_TIP := [false, false, true, true, false, false, false]
const WING_TRIS := [
  0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5, 0, 5, 6
]
const TAIL := [
  Vector2(0,0), Vector2(6,-1), Vector2(12,1), Vector2(9,6),
  Vector2(5,9), Vector2(2,6)
]
const TAIL_TIP := [false, false, false, true, false, false]
const TAIL_TRIS := [
  0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5
]
const CORE_HEX := [
  Vector2(1.0, 0.0), Vector2(0.5, 0.8660254), Vector2(-0.5, 0.8660254),
  Vector2(-1.0, 0.0), Vector2(-0.5, -0.8660254), Vector2(0.5, -0.8660254)
]

var turn := 0.0
var flow := 0.0
var _tri_verts := PackedVector2Array()
var _tri_colors := PackedColorArray()
var _tri_indices := PackedInt32Array()
var _glow_pos := PackedVector2Array()
var _glow_rad := PackedFloat32Array()
var _glow_col := PackedColorArray()
var _trail_pts := PackedVector2Array()
var _trail_col := PackedColorArray()

func bind(target: TextureRect) -> void:
  setup(target, "dazed", Helmet, Silk)

func pose(clock: float, age: float, enabled: bool) -> void:
  var progress := smoothstep(0.0, DURATION, age)
  turn = TAU * progress
  update_layers(clock, 4.0 * progress * (1.0 - progress), enabled)
  if not enabled:
    return
  # Both ends of the painted streamers travel with the helmet. Pass their
  # motion to the outer arcs in card coordinates (four portrait pixels per unit).
  flow = clock * 1.12 + turn
  var tilt := .061 * sin(clock * 2.65) + .027 * sin(clock * 4.1) + .13 * surge * sin(turn * 1.5)
  var bob := 1.75 * sin(clock * 3.7) + 3.25 * surge
  portrait_fx.set_shader_parameter("flow", flow)
  portrait_fx.set_shader_parameter("tilt", tilt)
  portrait_fx.set_shader_parameter("bob", bob)
  rim.set_shader_parameter("flow", flow)
  rim.set_shader_parameter("tilt", tilt)
  rim.set_shader_parameter("bob", bob)

# Tilt the orbits in opposite directions. At the back the butterflies pass
# behind the horns, at the front they skim the lower edge of the visor.
func orbit(i: int, angle: float) -> Vector2:
  var x := cos(angle) * (158.0 + 12.0 * sin(i * 2.4) + 12.0 * surge)
  var y := -80.0 + sin(angle) * 44.0 + x * (0.14 if i % 2 else -0.13)
  y += sin(angle * 3.0 + i + time * 3.7) * 6.0
  return Vector2(x, y)

func _draw() -> void:
  _tri_verts.clear()
  _tri_colors.clear()
  _tri_indices.clear()
  _glow_pos.clear()
  _glow_rad.clear()
  _glow_col.clear()

  for i in (FLOCK if surface else 0):
    var angle := TAU * i / FLOCK + flow
    var color := AQUA if i % 2 == 0 else LILAC
    var pos := orbit(i, angle)
    var depth := sin(angle)
    var alpha := _visibility(pos, depth)
    _trail(i, angle, color)
    if alpha > .01:
      var roll := cos(angle) * .52 + sin(time * 3.6 + i) * .23
      _butterfly(pos, i, .85 + depth * .23, roll, Color(color, alpha))
  for side: int in [-1, 1]:
    # The two lower butterflies ride the same folds as the silk.
    var beat := time * 1.66 + side
    var y := 144.0 + 36.0 * cos(beat) - surge * 74.0
    var arc := atan2(y * .71, side * 152.0)
    var x := 152.0 + sin(arc * 4.0 - flow) * (7.0 + 4.0 * surge) + 3.0 * cos(arc * 7.0 + time)
    var pos := Vector2(side * (x + 5.0 * sin(beat)), y)
    _butterfly(pos, side + 7, .83, -side * (.54 + .21 * sin(beat)), LILAC if side < 0 else AQUA)

  # Pass 1: all glows and dust motes share one light.png texture batch.
  for g in _glow_pos.size():
    glow(_glow_pos[g], _glow_rad[g], _glow_col[g])
  # Pass 2: all trails, wings, tails and cores in a single untextured draw call.
  if not _tri_indices.is_empty():
    RenderingServer.canvas_item_add_triangle_array(
      get_canvas_item(), _tri_indices, _tri_verts, _tri_colors
    )

func _visibility(pos: Vector2, depth: float) -> float:
  var behind := smoothstep(-.65,.05,depth)
  return maxf(behind, smoothstep(67.0,117.0,absf(pos.x))) * (.78 + .22 * depth)

func _queue_glow(pos: Vector2, radius: float, color: Color) -> void:
  _glow_pos.append(pos)
  _glow_rad.append(radius)
  _glow_col.append(color)

func _trail(i: int, angle: float, color: Color) -> void:
  _trail_pts.clear()
  _trail_col.clear()
  for j in TRAIL_STEPS:
    var t := j / 12.0
    var a := angle - t * (.45 + surge * .58)
    var point := orbit(i, a)
    var fade := _visibility(point, sin(a)) * (1.0 - t)
    _trail_pts.append(point)
    _trail_col.append(Color(color, fade * (.4 + .4 * surge)))
    if j % 2:
      var drift := Vector2.from_angle(i * 7.3 + j * 2.4 + time * 2.6)
      var dust := point + drift * (3.0 + 11.0 * t)
      var radius := 1.1 + .57 * sin(j * 3.8 + time * 5.2)
      _queue_glow(dust, radius * 3.2, Color(color, fade * 0.95))

  # Soft-edged ribbon strip replaces antialiased polyline generation.
  var base := _tri_verts.size()
  var half_w := (1.1 + surge) * 1.15
  var normal := Vector2.UP
  for j in TRAIL_STEPS:
    var prev := _trail_pts[maxi(j - 1, 0)]
    var next := _trail_pts[mini(j + 1, TRAIL_STEPS - 1)]
    var dir := next - prev
    if dir.length_squared() > 0.0001:
      dir = dir.normalized()
      normal = Vector2(-dir.y, dir.x)
    var p := _trail_pts[j]
    var c := _trail_col[j]
    var edge := Color(c.r, c.g, c.b, 0.0)
    var off := normal * half_w
    _tri_verts.append(p - off)
    _tri_verts.append(p)
    _tri_verts.append(p + off)
    _tri_colors.append(edge)
    _tri_colors.append(c)
    _tri_colors.append(edge)
    if j > 0:
      var k := base + (j - 1) * 3
      _tri_indices.append(k)
      _tri_indices.append(k + 1)
      _tri_indices.append(k + 4)
      _tri_indices.append(k)
      _tri_indices.append(k + 4)
      _tri_indices.append(k + 3)
      _tri_indices.append(k + 1)
      _tri_indices.append(k + 2)
      _tri_indices.append(k + 5)
      _tri_indices.append(k + 1)
      _tri_indices.append(k + 5)
      _tri_indices.append(k + 4)

func _append_part(
  pts: Array, tips: Array, tris: Array,
  pos: Vector2, axis: Vector2, down: Vector2, span: float,
  color: Color, tip: Color
) -> void:
  var base := _tri_verts.size()
  for k in pts.size():
    var v: Vector2 = pts[k]
    _tri_verts.append(pos + axis * (v.x * span) + down * (v.y * span))
    _tri_colors.append(tip if tips[k] else color)
  for idx: int in tris:
    _tri_indices.append(base + idx)

func _butterfly(pos: Vector2, i: int, span: float, roll: float, color: Color) -> void:
  _queue_glow(pos, 44.0 * span, Color(color, color.a * .47))
  var beat := time * (16.0 + sin(i) * 2.0) + i * 3.7
  var pitch := .64 + .54 * sin(beat)
  var tip := Color(color.lerp(Color.WHITE,.74), color.a)
  var down := Vector2.DOWN.rotated(roll)
  for side: int in [-1, 1]:
    # Project the hinged wings with a slight phase offset between the two sides.
    var flap := pitch + side * .16 * cos(beat)
    var axis := Vector2(side * cos(flap), -.53 * sin(flap)).rotated(roll)
    _append_part(WING, WING_TIP, WING_TRIS, pos, axis, down, span, color, tip)
    _append_part(TAIL, TAIL_TIP, TAIL_TRIS, pos, axis, down, span, color, tip)
  var core_base := _tri_verts.size()
  var core_r := 1.85 * span
  for v: Vector2 in CORE_HEX:
    _tri_verts.append(pos + v * core_r)
    _tri_colors.append(tip)
  for idx in [0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 5]:
    _tri_indices.append(core_base + idx)
