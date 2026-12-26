extends Node2D

const Wind := preload("res://Sts2DynamicCards/frantic_escape/wind.gdshader")
const Dunes := preload("res://Sts2DynamicCards/frantic_escape/dunes.gdshader")
const Worm := preload("res://Sts2DynamicCardsCode/frantic_escape/sandworm.gd")
const Burst := preload("res://Sts2DynamicCards/frantic_escape/breakout.gdshader")
const DURATION := 1.0
const INK := Color("351424")
const OCHRE := Color("d58029")
const SAND := Color("f3b547")
const SUN := Color("ffe193")
const SHALE := Color("1d3655")
const SLATE := Color("5786ab")
const LENGTHS := [18, 32, 39, 33, 29, 35, 27, 19]
const WIDTHS := [4, 8, 12, 16, 11, 8, 5, 3]

var wind := ShaderMaterial.new()
var dunes := ShaderMaterial.new()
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
var burst_origin := Vector2.ZERO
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
  wind.shader = Wind
  if not icon:
    return
  dunes.shader = Dunes
  var edge := ColorRect.new()
  edge.size = Vector2(448, 608)
  edge.position = -edge.size * 0.5
  edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
  edge.show_behind_parent = true
  edge.material = dunes
  add_child(edge)
  # Keep the game's label and its outline last. The ring is local to the
  # icon, so it shares the icon's scale at hand size and on inspection.
  if not shared_worm:
    shared_worm = Worm.new()
  worm = shared_worm
  cloud = ColorRect.new()
  cloud.size = Vector2.ONE * 640
  cloud.position = -cloud.size * 0.5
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

func pose(time: float, pressure: float, lift: float, release: float, origin: Vector2) -> void:
  if phase == time and danger == pressure and tension == lift and age == release:
    return
  phase = time
  danger = pressure
  tension = lift
  age = release
  burst_origin = origin
  scatter = smoothstep(0.0, 0.075, age) * (1.0 - smoothstep(0.15, 0.76, age))
  gape = smoothstep(0.33, 1.0, danger)
  fangs = smoothstep(0.68, 0.97, danger)
  bite = smoothstep(0.09, 0.185, age) * (1 - smoothstep(0.4, 0.7, age))
  vanish = smoothstep(0.18, 0.36, age) * (1 - smoothstep(0.55, DURATION, age))
  wind.set_shader_parameter("phase", phase)
  wind.set_shader_parameter("tension", tension)
  wind.set_shader_parameter("kick", maxf(0.0, sin(PI * smoothstep(0.0, 0.36, age))))
  wind.set_shader_parameter("flight", smoothstep(0.0, 0.36, age) * (1.0 - smoothstep(0.36, 0.88, age)))
  if not socket:
    return
  socket.queue_redraw()
  cloud.visible = age < 0.72
  if cloud.visible:
    cloud.position = burst_origin - cloud.size * 0.5
    cloud.material.set_shader_parameter("age", age)
  dunes.set_shader_parameter("phase", phase)
  dunes.set_shader_parameter("danger", danger)
  queue_redraw()

func _draw() -> void:
  points.clear()
  colors.clear()
  indices.clear()
  for side in [-1.0, 1.0]:
    carapace(side)
  # Balance the energy icon with stonework on the opposite corner.
  carapace(1, true)
  stream()
  if danger > 0.18 and vanish < 1.0:
    whirlpool()
  if age < DURATION:
    release_sand()
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)

# All grains and angular flakes share a single canvas batch.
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

# Overlapping chips trace the bend of the card, with the same slate faces
# and ochre edges as the flying stones above the boot.
func carapace(side: float, shoulder := false) -> void:
  var first := points.size()
  var start := 113.0 if shoulder else 75.0
  for i in range(2 if shoulder else 0, 5 if shoulder else LENGTHS.size()):
    var seed := i * 2.71 + side
    var wave := sin(phase * 1.88 - 0.032 * start + side)
    var size := 0.72 + 0.38*danger + 0.12*wave
    var length: float = LENGTHS[i] * (0.95 + 0.06*sin(seed))
    var w: float = WIDTHS[i] * size
    if shoulder:
      length *= 0.88
      w *= 0.85
    var d := 1.9 * sin(seed) + wave * 1.3
    var end := start + length
    var s := start + length * 0.41
    var heel := edge_point(side * (start - 4), d - w * 0.55)
    var root := edge_point(side * (s + 3), d - w * 0.89)
    var point := edge_point(side * end, d - w * 0.05)
    var crown := edge_point(side * (s + 3), d + w * 1.08)
    var edge := edge_point(side * (start + 3), d + w * 0.56)
    var ridge := edge_point(side * (s + 5), d + w * 0.30)
    var alpha := 1.0
    var shade := Color(INK, alpha)
    var warm := Color(OCHRE, alpha)
    var blue := Color(SHALE, alpha)
    var sun := Color(SUN, alpha)
    quad(heel, root, point, ridge, shade, blue)
    quad(heel, ridge, crown, edge, blue, shade)
    quad(ridge, point, crown, crown, Color(SLATE, alpha), blue)
    quad(edge, crown, point, crown.lerp(ridge, 0.31), warm, sun)
    quad(heel, edge, crown.lerp(ridge, 0.31), edge.lerp(ridge, 0.35), shade, warm)
    if i > 0 and i < 6:
      var tip := root.lerp(ridge, 0.45)
      quad(heel, tip, ridge, heel.lerp(ridge, 0.27), Color(SLATE, alpha), blue)
    start += length * 0.69
  if shoulder:
    for j in range(first, points.size()):
      points[j].y *= -1.0

func draw_socket() -> void:
  var r := 28.2 + 3.2*gape + 0.42*sin(phase*2.8) - bite
  var reveal := smoothstep(0.18, 0.68, danger) * (1 - vanish)
  worm.draw(socket, Vector2.ONE*r, phase, reveal, fangs*(1-vanish), 0.48 + 0.52*reveal)

func stream() -> void:
  for i in 530:
    var seed := i * 2.39996
    var rock := i % 34 == 0
    var s := i * 119.45 + phase * (73 + 28 * sin(2.47 * seed))
    var u := s * TAU / 1380.0
    var bend := sin(5*u - 1.8*phase) + 0.56 * cos(12*u - 3.4*phase)
    var grain := 0.5 + 0.5 * sin(seed * 5.76)
    var spray := smoothstep(0.25, 1.0, grain) * (0.53 + 0.47 * sin(phase * 1.8 + 4*u + seed))
    var r := -4 + 5*bend + 8*grain + spray * (23 + 18*danger)
    var p := edge_point(s, r)
    var opacity := clearance(p) * (0.68 + 0.32*cos(seed + phase*2.2))
    opacity *= 1 - smoothstep(205, 224, absf(p.x))
    if opacity < 0.01:
      continue
    if rock:
      chip(p, 2.5 + 2.2 * grain + danger, seed + phase * 1.17, opacity)
    else:
      speck(p, 0.52 + 0.83 * grain, seed + phase, Color(SUN if i % 3 else OCHRE, opacity), 1.16)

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
  # Short fast grains and heavier stone fragments all start at the card's
  # centre. Evaluate their trajectories by age for reproducible slow motion.
  for i in 540:
    var seed := i * 2.399963
    var delay := (0.062 if i < 400 else 0.19) * (0.5 + 0.5 * sin(seed*3.872))
    var t := (age - delay) / (0.59 + 0.28 * sin(seed*5.19))
    if t <= 0.0 or t >= 1.0:
      continue
    var direction := Vector2.from_angle(seed + 0.09*sin(seed*3))
    var reach := 154 + 145 * (0.5 + 0.5 * sin(i*9.53)) + 28*cos(seed*6)
    var p := burst_origin + direction * (9.0 + reach * (1.0 - exp(-4.8*t)))
    p.y += 99*t*t - 29*t
    var alpha := smoothstep(0, 0.075, t) * (1 - smoothstep(0.34, 1.0, t))
    var width := 0.9 + 0.66 * sin(seed*1.37)
    if i % 32 == 0:
      chip(p, 1.7 + 2.1 * width, seed + t * 6, alpha)
    else:
      var stretch := 1.0 + 5.8 * exp(-8.0*t)
      speck(p, width, seed - PI/2, Color(SUN if i % 4 else OCHRE, alpha), stretch)
