extends Node2D

# Both the game and the standalone preview supply the age of the latest draw.
const Vortex := preload("res://Sts2DynamicCards/void/void_vortex.gdshader")
const Rim := preload("res://Sts2DynamicCards/void/void_rim.gdshader")
const CORE := Vector2(8, -61)
const ORBIT_RADII := Vector2(111, 53)
const SLOPE := 0.11
const SHARDS := 19
const TURN := 1.16
const STAGGER := 0.16
const IMPACT := TURN + STAGGER
const PEAK := IMPACT + 0.18
const DURATION := PEAK + 0.55
const SHALE := [
  Vector3(-1.0, -0.05, 0.0), Vector3(-0.29, -0.45, 0.0),
  Vector3(1.0, 0.09, 0.0), Vector3(0.26, 0.32, 0.0),
  Vector3(0.15, -0.07, 0.36), Vector3(-0.25, 0.03, -0.28)
]

static var _artwork: Texture2D

var surface: TextureRect
var show_frame := true
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var vortex := ShaderMaterial.new()
var rim := ShaderMaterial.new()
var time := 0.0
var elapsed := -1.0
var pull := 0.0
var flash := 0.0
var _verts := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
var _proj_pts := PackedVector2Array()
var _proj_verts := PackedVector3Array()

func bind(portrait: TextureRect) -> void:
  surface = portrait
  if surface:
    original = surface.texture
    original_material = surface.material
    if _artwork == null:
      _artwork = load("res://images/packed/card_portraits/status/void.png")
    artwork = _artwork
  _proj_pts.resize(SHALE.size())
  _proj_verts.resize(SHALE.size())
  vortex.shader = Vortex
  rim.shader = Rim
  var current := ColorRect.new()
  current.position = Vector2(-192,-256)
  current.size = Vector2(384,512)
  current.mouse_filter = Control.MOUSE_FILTER_IGNORE
  current.material = rim
  current.show_behind_parent = true
  add_child(current)

func pose(clock: float, age: float, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == vortex) != enabled:
    surface.material = vortex if enabled else original_material
    surface.texture = artwork if enabled else original
  if not enabled:
    return
  time = clock
  elapsed = age
  pull = smoothstep(0.25, IMPACT, age) * (1.0 - smoothstep(IMPACT, PEAK, age))
  flash = smoothstep(IMPACT, PEAK, age) * (1.0 - smoothstep(PEAK, DURATION, age))
  vortex.set_shader_parameter("turn", TAU * smoothstep(0.0, PEAK, age))
  vortex.set_shader_parameter("phase", clock)
  vortex.set_shader_parameter("pull", pull)
  vortex.set_shader_parameter("flash", flash)
  if not show_frame:
    return
  rim.set_shader_parameter("phase", clock)
  rim.set_shader_parameter("pull", pull)
  rim.set_shader_parameter("flash", flash)
  queue_redraw()

# Each shard keeps its own place in the orbit from the instant of the draw.
# The last one to disappear sets the timing of the single red pulse.
func orbit_progress(i: int) -> float:
  if elapsed < 0.0 or elapsed >= PEAK:
    return 0.0
  # Adjacent fragments move together rather than overtaking one another.
  var delay := STAGGER * (0.5 - 0.5 * cos(i * TAU / (SHARDS - 1)))
  var u := clampf((elapsed - delay) / TURN, 0.0, 1.0)
  return u * u * (1.82 - 0.82 * u)

func _rim_point(i: int, angle: float, at: float) -> Vector2:
  var ray := Vector2.from_angle(angle)
  var distance := pow(pow(abs(ray.x), 7.0) + pow(abs(ray.y), 7.0), -1.0 / 7.0)
  return ray * distance * Vector2(154, 216) + ray * (8.0 * sin(at * 1.67 + i * 5.3))

func shard_position(i: int, progress: float) -> Vector2:
  var origin := time - elapsed if elapsed >= 0.0 and elapsed < PEAK else time
  var start := i * TAU / SHARDS + origin * 0.23 + 0.105 * sin(i * 4.6 + origin * 0.55)
  var sweep := TAU * progress
  var outer := _rim_point(i, start + sweep, time)
  if not surface:
    return outer
  # Stay on the rim until the next side of the portrait. Finish the same
  # revolution inside the funnel, never crossing the title or rules text.
  var left := 0.85 + fposmod(PI + 0.27 - start - 0.85, TAU)
  var right := 0.85 + fposmod(-0.27 - start - 0.85, TAU)
  var gate := minf(left, right)
  var entry := sweep - gate
  if entry <= -0.43:
    return outer
  # Map the starting ray into the tilted ellipse so the last approach
  # lines up with it even though the core is above the card centre.
  var side := -1.0 if left < right else 1.0
  var radial := _rim_point(i, start, origin) - CORE
  radial.y += radial.x * SLOPE
  var arc := fposmod((side * radial / ORBIT_RADII).angle(), TAU)
  var inner := Vector2.from_angle(arc * entry / (TAU - gate)) * ORBIT_RADII
  inner.y -= inner.x * SLOPE
  var plunge := clampf((progress - 0.53) / 0.47, 0.0, 1.0)
  inner *= (1.0 - plunge * plunge) * side
  return outer.lerp(CORE + inner, smoothstep(-0.43, 0.44, entry))

func _draw() -> void:
  _verts.clear()
  _colors.clear()
  _indices.clear()
  for i in SHARDS:
    var progress := orbit_progress(i)
    var pos := shard_position(i, progress)
    var visibility := 1.0 - smoothstep(0.86, 1.0, progress)
    if elapsed >= PEAK:
      visibility = smoothstep(PEAK, DURATION, elapsed)
    if visibility < 0.03:
      continue
    var span := (11.5 + 5.5 * sin(i * 2.83)) * visibility * (1.0 + 0.14 * sin(progress * PI))
    var tangent := (pos - CORE).angle() + PI * 0.5
    var roll := i * 2.73 + time * 1.75 + progress * 5.3
    var spin := Basis(Vector3.BACK, tangent + 0.4 * sin(i + time)) * Basis(Vector3.RIGHT, roll)
    _draw_shard(pos, spin, span, progress)
  if not _indices.is_empty():
    RenderingServer.canvas_item_add_triangle_array(
      get_canvas_item(), _indices, _verts, _colors
    )

func _draw_shard(pos: Vector2, spin: Basis, span: float, progress: float) -> void:
  # Rotate an irregular crystal in 3D, then project and light the facing facets.
  for idx in SHALE.size():
    var v: Vector3 = spin * SHALE[idx]
    _proj_verts[idx] = v
    _proj_pts[idx] = pos + Vector2(v.x, v.y) * span
  var heat := smoothstep(0.68, 0.96, progress)
  var tint := Color("b9b1ff").lerp(Color("ff7066"), heat)
  var light := Vector3(-0.38, -0.83, 0.4)
  var rim_mix := 0.13 + 0.19 * sin(progress * PI)
  for j in 4:
    var next := (j + 1) % 4
    var edge := _proj_verts[next] - _proj_verts[j]
    for tip in [4, 5]:
      var normal := edge.cross(_proj_verts[tip] - _proj_verts[j]).normalized()
      if tip == 5:
        normal = -normal
      if normal.z <= 0.01:
        continue
      var value := 0.23 + 0.88 * normal.dot(light) + 0.24 * (1.0 - normal.z)
      var color := Color("100b2b").lerp(tint, clampf(value, 0.02, 1.0))
      var rim_light := color.lerp(tint, rim_mix)
      var base := _verts.size()
      _verts.append(_proj_pts[j])
      _verts.append(_proj_pts[next])
      _verts.append(_proj_pts[tip])
      _colors.append(rim_light)
      _colors.append(rim_light)
      _colors.append(color)
      _indices.append(base)
      _indices.append(base + 1)
      _indices.append(base + 2)
