extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Helmet := preload("res://Sts2DynamicCards/dazed/helmet.gdshader")
const Silk := preload("res://Sts2DynamicCards/dazed/silk.gdshader")
const DURATION := 1.47
const FLOCK := 5
const AQUA := Color("24cbee")
const LILAC := Color("9874ee")
const WING := [
  Vector2(0,0), Vector2(3,-6), Vector2(10,-11), Vector2(17,-13),
  Vector2(15,-5), Vector2(10,-1), Vector2(5,0)
]
const TAIL := [
  Vector2(0,0), Vector2(6,-1), Vector2(12,1), Vector2(9,6),
  Vector2(5,9), Vector2(2,6)
]

var turn := 0.0
var flow := 0.0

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
  for layer in [portrait_fx, rim]:
    layer.set_shader_parameter("flow", flow)
    layer.set_shader_parameter("tilt", tilt)
    layer.set_shader_parameter("bob", bob)

# Tilt the orbits in opposite directions. At the back the butterflies pass
# behind the horns, at the front they skim the lower edge of the visor.
func orbit(i: int, angle: float) -> Vector2:
  var x := cos(angle) * (158.0 + 12.0 * sin(i * 2.4) + 12.0 * surge)
  var y := -80.0 + sin(angle) * 44.0 + x * (0.14 if i % 2 else -0.13)
  y += sin(angle * 3.0 + i + time * 3.7) * 6.0
  return Vector2(x, y)

func _draw() -> void:
  for i in FLOCK:
    var angle := TAU * i / FLOCK + flow
    var color := AQUA if i % 2 == 0 else LILAC
    var pos := orbit(i, angle)
    var depth := sin(angle)
    var alpha := _visibility(pos, depth)
    _trail(i, angle, color)
    if alpha > .01:
      var roll := cos(angle) * .52 + sin(time * 3.6 + i) * .23
      _butterfly(pos, i, .85 + depth * .23, roll, Color(color,alpha))
  for side: int in [-1, 1]:
    # The two lower butterflies ride the same folds as the silk.
    var beat := time * 1.66 + side
    var y := 144.0 + 36.0 * cos(beat) - surge * 74.0
    var arc := atan2(y * .71, side * 152.0)
    var x := 152.0 + sin(arc * 4.0 - flow) * (7.0 + 4.0 * surge) + 3.0 * cos(arc * 7.0 + time)
    var pos := Vector2(side * (x + 5.0 * sin(beat)), y)
    _butterfly(pos, side + 7, .83, -side * (.54 + .21 * sin(beat)), LILAC if side < 0 else AQUA)

func _visibility(pos: Vector2, depth: float) -> float:
  var behind := smoothstep(-.65,.05,depth)
  return maxf(behind, smoothstep(67.0,117.0,absf(pos.x))) * (.78 + .22 * depth)

func _trail(i: int, angle: float, color: Color) -> void:
  var points := PackedVector2Array()
  var colors := PackedColorArray()
  for j in 13:
    var t := j / 12.0
    var a := angle - t * (.45 + surge * .58)
    var point := orbit(i, a)
    var fade := _visibility(point, sin(a)) * (1.0 - t)
    points.append(point)
    colors.append(Color(color, fade * (.4 + .4 * surge)))
    if j % 2:
      var drift := Vector2.from_angle(i * 7.3 + j * 2.4 + time * 2.6)
      var dust := point + drift * (3.0 + 11.0 * t)
      var radius := 1.1 + .57 * sin(j * 3.8 + time * 5.2)
      draw_circle(dust, radius, Color(color, fade), true, -1, true)
  draw_polyline_colors(points, colors, 1.1 + surge, true)

func _butterfly(pos: Vector2, i: int, span: float, roll: float, color: Color) -> void:
  glow(pos, 44.0 * span, Color(color, color.a * .47))
  var beat := time * (16.0 + sin(i) * 2.0) + i * 3.7
  var pitch := .64 + .54 * sin(beat)
  var tip := Color(color.lerp(Color.WHITE,.74), color.a)
  for side: int in [-1,1]:
    # Project the hinged wings with a slight phase offset between the two sides.
    var flap := pitch + side * .16 * cos(beat)
    var axis := Vector2(side * cos(flap), -.53 * sin(flap)).rotated(roll)
    var down := Vector2.DOWN.rotated(roll)
    draw_set_transform_matrix(Transform2D(axis * span, down * span, pos))
    draw_polygon(WING, [color, color, tip, tip, color, color, color])
    draw_polygon(TAIL, [color, color, color, tip, color, color])
  draw_set_transform(Vector2.ZERO)
  draw_circle(pos, 1.85 * span, tip, true, -1, true)
