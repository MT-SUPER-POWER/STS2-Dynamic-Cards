extends Node2D

const Portrait := preload("portrait.gd")
const Gusts := preload("gusts.gd")
const Dunes := preload("res://Sts2DynamicCards/frantic_escape/dunes.gdshader")
const Grains := preload("res://Sts2DynamicCards/frantic_escape/grains.gdshader")
const Worm := preload("res://Sts2DynamicCardsCode/frantic_escape/sandworm.gd")
const Burst := preload("res://Sts2DynamicCards/frantic_escape/breakout.gdshader")
const DURATION := 1.0
# The 1000x760 painting occupies (-125,-168)..(125,22) on the card.
# Weight lands near (820,605), just behind the gold tread.
const CONTACT := Vector2(80, -17)
const STRIKE := 0.044
const STREAM_COUNT := 530
const ROCK_STEP := 34
const INK := Color("351424")
const OCHRE := Color("d58029")
const SAND := Color("f3b547")
const SUN := Color("ffe193")
const SHALE := Color("1d3655")
const SLATE := Color("5786ab")
const SHOULDER_LENGTHS := [39, 33, 29]
const SHOULDER_WIDTHS := [12, 16, 11]
# Signed distance around the lower corners, radius, period and start phase.
# The two banks have different groupings and never turn over in unison.
const RUBBLE := [
  Vector4(-195, 5.1, 3.6, .49), Vector4(-169, 8.2, 4.9, .86),
  Vector4(-139, 14.5, 6.1, .31), Vector4(-116, 4.7, 3.3, .38),
  Vector4(-87, 8.6, 4.6, .77), Vector4(-66, 3.8, 3.1, .14),
  Vector4(71, 4.2, 3.7, .62), Vector4(94, 9.3, 5.7, .43),
  Vector4(117, 4.9, 3.9, .12), Vector4(146, 13.8, 6.05, .92),
  Vector4(170, 5.0, 3.75, .05), Vector4(193, 7.3, 5.4, .54)
]

var wind := Portrait.new()
var gusts := Gusts.new()
var dunes := ShaderMaterial.new()
static var shared_grains: MultiMesh
var grains: MultiMeshInstance2D
var rocks := PackedVector4Array()
var banks := PackedFloat32Array()
static var shared_worm: Worm
var socket: Node2D
var worm: Worm
var cloud: ColorRect
var artwork: Texture2D
var phase := -1.0
var danger := 0.0
var tension := 0.0
var age := DURATION
var scatter := 0.0
var trail := Transform2D.IDENTITY
var pit := Vector2.ZERO
var gape := 0.0
var fangs := 0.0
var bite := 0.0
var vanish := 0.0
var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()

func bind(icon: TextureRect, use_art := true) -> void:
  if use_art:
    artwork = load("res://images/packed/card_portraits/status/frantic_escape.png")
    wind.set_shader_parameter("source", artwork)
  if not icon:
    return
  rocks.resize(RUBBLE.size())
  banks.resize(RUBBLE.size())
  dunes.shader = Dunes
  var edge := ColorRect.new()
  edge.size = Vector2(448, 608)
  edge.position = -edge.size * 0.5
  edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
  edge.show_behind_parent = true
  edge.material = dunes
  add_child(edge)
  if not shared_grains:
    shared_grains = make_grains()
  grains = MultiMeshInstance2D.new()
  grains.multimesh = shared_grains
  grains.material = ShaderMaterial.new()
  grains.material.shader = Grains
  add_child(grains)
  # Keep the game's label and its outline last. The ring is local to the
  # icon, so it shares the icon's scale at hand size and on inspection.
  if not shared_worm:
    shared_worm = Worm.new()
  worm = shared_worm
  cloud = ColorRect.new()
  cloud.size = Vector2.ONE * 640
  cloud.pivot_offset = cloud.size * 0.5
  cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
  cloud.material = ShaderMaterial.new()
  cloud.material.shader = Burst
  cloud.show_behind_parent = true
  cloud.hide()
  add_child(cloud)
  texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
  socket = Node2D.new()
  socket.texture_filter = texture_filter
  socket.position = icon.size * 0.5
  socket.draw.connect(draw_socket)
  icon.add_child(socket)
  icon.move_child(socket, 0)
  pit = to_local(icon.get_global_transform() * (icon.size * 0.5))
  dunes.set_shader_parameter("medallion", pit)
  grains.material.set_shader_parameter("medallion", pit)

func pose(time: float, pressure: float, lift: float, release: float, spray: Transform2D) -> void:
  if phase == time and danger == pressure and tension == lift and age == release and trail == spray:
    return
  phase = time
  danger = pressure
  tension = lift
  age = release
  trail = spray
  scatter = smoothstep(STRIKE, 0.09, age) * (1.0 - smoothstep(0.18, 0.76, age))
  gape = smoothstep(0.33, 1.0, danger)
  fangs = smoothstep(0.68, 0.97, danger)
  bite = smoothstep(0.09, 0.185, age) * (1 - smoothstep(0.4, 0.7, age))
  vanish = smoothstep(0.18, 0.36, age) * (1 - smoothstep(0.55, DURATION, age))
  if artwork:
    wind.pose(phase, tension, age)
  if not socket:
    return
  socket.queue_redraw()
  cloud.visible = age > STRIKE and age < 0.63
  if cloud.visible:
    cloud.position = trail * CONTACT - cloud.pivot_offset
    cloud.rotation = trail.get_rotation()
    cloud.scale = trail.get_scale()
    cloud.material.set_shader_parameter("age", age - STRIKE)
  gusts.sample(phase)
  gusts.apply(dunes)
  gusts.apply(grains.material)
  dunes.set_shader_parameter("phase", phase)
  dunes.set_shader_parameter("danger", danger)
  roll_stones()
  grains.material.set_shader_parameter("phase", phase)
  grains.material.set_shader_parameter("danger", danger)
  queue_redraw()

func _draw() -> void:
  points.clear()
  colors.clear()
  indices.clear()
  shoulder()
  stream()
  if danger > 0.18 and vanish < 1.0:
    whirlpool()
  if age > STRIKE and age < DURATION:
    release_sand()
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)

# The stonework, loose rocks and play effects share a single canvas batch.
func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, top: Color, bottom: Color) -> void:
  var start := points.size()
  points.append(a)
  points.append(b)
  points.append(c)
  points.append(d)
  colors.append(top)
  colors.append(top)
  colors.append(bottom)
  colors.append(bottom)
  indices.append(start)
  indices.append(start + 1)
  indices.append(start + 2)
  indices.append(start)
  indices.append(start + 2)
  indices.append(start + 3)

func speck(p: Vector2, radius: float, angle: float, color: Color, stretch := 1.0) -> void:
  var axis := Vector2.from_angle(angle) * radius
  var cross := axis.orthogonal() * stretch
  quad(p - axis, p - cross, p + axis, p + cross, color, color.darkened(0.28))

func chip(p: Vector2, radius: float, angle: float, fade: float) -> void:
  var x := Vector2.from_angle(angle) * radius
  var y := x.orthogonal()
  var a := p - x - y * 0.23
  var b := p + x * 0.2 - y
  var c := p + x - y * 0.44
  var d := p + x * 0.69 + y * 0.58
  var e := p - x * 0.67 + y
  quad(a, c, d, e, Color(SHALE, fade), Color(INK, fade))
  quad(a, b, c, p + y * 0.12, Color(SLATE, fade), Color(SHALE, fade))
  quad(b, c, c - x * 0.08 + y * 0.36, p - y * 0.77, Color(SUN, fade), Color(OCHRE, fade))

# The coordinate increases along the bottom to the right, then up the
# right edge. Offset along its normal so debris follows rounded corners.
func edge_point(distance: float, offset: float) -> Vector2:
  var s := fposmod(distance + 690, 1380) - 690
  var x := -1.0 if s < 0 else 1.0
  var y := -1.0 if absf(s) > 345 else 1.0
  var u := minf(absf(s), 690 - absf(s))
  if u <= 120:
    return Vector2(x * u, y * (209 + offset))
  if u >= 164:
    return Vector2(x * (148 + offset), y * (345 - u))
  var angle := (u - 120) * PI / 88
  return Vector2(x * (120 + (28 + offset) * sin(angle)), y * (181 + (28 + offset) * cos(angle)))

func clearance(p: Vector2) -> float:
  if p.y > -112:
    return 1.0
  var banner := smoothstep(115, 137, -p.y) * (1 - smoothstep(190, 207, -p.y)) * (1 - smoothstep(159, 173, absf(p.x)))
  return (1 - banner) * smoothstep(30, 39, p.distance_to(pit))

# Keep the three fixed chips opposite the energy medallion.
func shoulder() -> void:
  var first := points.size()
  var start := 113.0
  for i in SHOULDER_LENGTHS.size():
    var seed := (i + 2) * 2.71 + 1.0
    var wave := sin(phase * 1.88 - 0.032 * start + 1.0)
    var size := 0.72 + 0.38*danger + 0.12*wave
    var length: float = SHOULDER_LENGTHS[i] * (0.95 + 0.06*sin(seed)) * 0.88
    var w: float = SHOULDER_WIDTHS[i] * size * 0.85
    var d := 1.9 * sin(seed) + wave * 1.3
    var end := start + length
    var s := start + length * 0.41
    var heel := edge_point(start - 4, d - w * 0.55)
    var root := edge_point(s + 3, d - w * 0.89)
    var point := edge_point(end, d - w * 0.05)
    var crown := edge_point(s + 3, d + w * 1.08)
    var edge := edge_point(start + 3, d + w * 0.56)
    var ridge := edge_point(s + 5, d + w * 0.30)
    quad(heel, root, point, ridge, INK, SHALE)
    quad(heel, ridge, crown, edge, SHALE, INK)
    quad(ridge, point, crown, crown, SLATE, SHALE)
    quad(edge, crown, point, crown.lerp(ridge, 0.31), OCHRE, SUN)
    quad(heel, edge, crown.lerp(ridge, 0.31), edge.lerp(ridge, 0.35), INK, OCHRE)
    var tip := root.lerp(ridge, 0.45)
    quad(heel, tip, ridge, heel.lerp(ridge, 0.27), SLATE, SHALE)
    start += length * 0.69
  for j in range(first, points.size()):
    points[j].y *= -1.0

# Larger stones lag behind the current. A short slip rolls a new face
# into the light before the next ridge overtakes it. Reset under cover.
func roll_stones() -> void:
  var clock := lerpf(phase, gusts.travel, 0.32)
  for i in RUBBLE.size():
    var stone: Vector4 = RUBBLE[i]
    var cycle := clock / stone.z + stone.w
    var u := fposmod(cycle, 1.0)
    var rise := smoothstep(0.06, 0.34, u) * (1 - smoothstep(0.53, 0.90, u))
    if rise == 0.0:
      rocks[i] = Vector4.ZERO
      banks[i] = 0.0
      continue
    var seed := 2.71 * i + 1.93 * floorf(cycle)
    var radius := stone.y * (0.98 + 0.10 * sin(seed))
    var travel := 0.43 * u + 0.57 * smoothstep(0.21, 0.68, u)
    var push := gusts.at_edge(stone.x)
    var slip := (travel - 0.5) * (23.0 + 1.3 * radius) + 3.2 * push
    var s := stone.x + slip + 3.0 * cos(seed)
    var arc := s * TAU / 1380.0
    var bend := bend_at(arc)
    var crest := 0.5 + 0.5 * sin(3*arc - 0.97*gusts.travel + 0.62*bend)
    var bed := 3.8 + 2.4*bend + (3.0 + 6.8*danger)*crest*crest + 4.0*push
    var p := edge_point(s, bed + (0.8-rise)*radius*0.65)
    var roll := seed + 0.91 * slip / radius
    rocks[i] = Vector4(p.x, p.y, radius, roll)
    banks[i] = bed + radius * (-1.74 + rise * (2.05 + 0.31*danger))
  dunes.set_shader_parameter("rocks", rocks)
  dunes.set_shader_parameter("banks", banks)

func draw_socket() -> void:
  var r := 28.2 + 3.2*gape + 0.42*sin(phase*2.8) - bite
  var reveal := smoothstep(0.18, 0.68, danger) * (1 - vanish)
  worm.draw(socket, Vector2.ONE*r, phase, reveal, fangs*(1-vanish), 0.48 + 0.52*reveal)

# Phase, distance, speed and size for the original procession of sand and
# stones. Each card supplies its own time and pressure to the same mesh.
static func drift(i: int) -> Vector4:
  var seed := i * 2.39996
  return Vector4(fposmod(seed, TAU), fposmod(i * 119.45, 1380.0),
    73 + 28 * sin(2.47 * seed), 0.5 + 0.5 * sin(seed * 5.76))

static func make_grains() -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_colors = true
  mesh.use_custom_data = true
  mesh.mesh = QuadMesh.new()
  mesh.instance_count = STREAM_COUNT - ceili(float(STREAM_COUNT) / ROCK_STEP)
  mesh.custom_aabb = AABB(Vector3(-224, -304, 0), Vector3(448, 608, 1))
  var index := 0
  for i in STREAM_COUNT:
    if i % ROCK_STEP == 0:
      continue
    var v := drift(i)
    mesh.set_instance_transform_2d(index, Transform2D.IDENTITY)
    mesh.set_instance_custom_data(index, Color(v.x, v.y, v.z, v.w))
    mesh.set_instance_color(index, SUN if i % 3 else OCHRE)
    index += 1
  return mesh

func bend_at(arc: float) -> float:
  return sin(5*arc - 1.8*gusts.travel) + 0.56 * cos(12*arc - 3.4*gusts.travel)

func stream() -> void:
  var clock := lerpf(phase, gusts.travel, 0.72)
  for i in range(0, STREAM_COUNT, ROCK_STEP):
    var v := drift(i)
    var seed := v.x
    var s := v.y + clock * v.z
    var u := s * TAU / 1380.0
    var grain := v.w
    var spray := smoothstep(0.25, 1.0, grain) * (0.53 + 0.47 * sin(clock * 1.8 + 4*u + seed))
    var r := -4 + 5*bend_at(u) + 8*grain + spray * (16 + 13*danger)
    r += (4 + 16*grain) * gusts.at_edge(s)
    var p := edge_point(s, r)
    var opacity := clearance(p) * (0.68 + 0.32*cos(seed + phase*2.2))
    opacity *= 1 - smoothstep(205, 224, absf(p.x))
    if opacity >= 0.01:
      chip(p, 2.5 + 2.2 * grain + danger, seed + clock * 1.17, opacity)

func whirlpool() -> void:
  var opacity := smoothstep(0.18, 0.62, danger) * (1 - vanish)
  for i in 56:
    var seed := i * 2.39996
    var life := fposmod(i * 0.2943 + phase * (0.38 + 0.09*sin(seed)), 1.0)
    var angle := seed + 3.7*life + phase
    var p := pit + Vector2.from_angle(angle) * lerpf(50, 27, life)
    var fade := opacity * sin(PI * life) * clearance(p)
    if i % 16 == 0:
      chip(p, 3.3 * (1-life), angle*2, fade)
    else:
      speck(p, 0.55 + 0.65 * cos(seed)*cos(seed), angle, Color(SAND, fade))

func release_sand() -> void:
  # The first grains skim the card from the centre towards the heel.
  # Stones leave the tread in a narrower, heavier arc and overtake them.
  var first := points.size()
  for i in 420:
    var seed := i * 2.399963
    var mist := i % 4 == 0
    var rock := i % 17 == 1 and not mist
    var delay := STRIKE + (0.07 if mist else 0.031) * (0.5 + 0.5 * sin(seed*3.872))
    var t := (age - delay) / (0.56 + 0.23 * sin(seed*5.19))
    if t <= 0.0 or t >= 1.0:
      continue
    var angle := 0.30 + (0.49 if rock else 0.74) * sin(seed) + 0.16*cos(i*4.73)
    var direction := Vector2.from_angle(angle)
    var reach := 140 + 137 * (0.5 + 0.5 * sin(i*9.53)) + 16*cos(seed*6)
    var start := Vector2(15 + 31*cos(seed*2.7), -15 + 12*sin(seed*3)) if mist else CONTACT
    var distance := reach * (1.0 - exp(-5.7*t))
    var p := start + direction * distance
    p.y += (134 if rock else 79)*t*t - 37*t
    var alpha := smoothstep(0, 0.06, t) * (1 - smoothstep(0.27, 0.94, t))
    var width := 0.9 + 0.66 * sin(seed*1.37)
    if rock:
      chip(p, 2.7 + 2.6 * width, seed + t * 8, alpha)
    else:
      var stretch := 1.0 + 7.5 * exp(-8.0*t)
      speck(p, width, angle - PI/2, Color(SUN if i % 3 else OCHRE, alpha * (0.54 if mist else 1.0)), stretch)
  # Transform only the airborne geometry. The rim stays on the card.
  if trail != Transform2D.IDENTITY:
    for j in range(first, points.size()):
      points[j] = trail * points[j]
