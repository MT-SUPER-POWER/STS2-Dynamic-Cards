extends Node2D

const Portrait := preload("portrait.gd")
const Gusts := preload("gusts.gd")
const Dunes := preload("res://Sts2DynamicCards/frantic_escape/dunes.gdshader")
const Grains := preload("res://Sts2DynamicCards/frantic_escape/grains.gdshader")
const RimShader := preload("res://Sts2DynamicCards/frantic_escape/sand_rim.gdshader")
const BurstShader := preload("res://Sts2DynamicCards/frantic_escape/sand_burst.gdshader")
const Worm := preload("res://Sts2DynamicCardsCode/frantic_escape/sandworm.gd")
const Burst := preload("res://Sts2DynamicCards/frantic_escape/breakout.gdshader")
const DURATION := 1.0
# The 1000x760 painting occupies (-125,-168)..(125,22) on the card.
# Weight lands near (820,605), just behind the gold tread.
const CONTACT := Vector2(80, -17)
const STRIKE := 0.044
const STREAM_COUNT := 530
const ROCK_STEP := 34
const SHOULDER_LENGTHS := [39, 33, 29]
const SHOULDER_WIDTHS := [12, 16, 11]
const BURST_COUNT := 420
const WHIRLPOOL_COUNT := 56
const MESH_BOUNDS := AABB(Vector3(-450.0, -450.0, -1.0), Vector3(900.0, 900.0, 2.0))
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
var rim_fx := ShaderMaterial.new()
var burst_fx := ShaderMaterial.new()
static var shared_grains: MultiMesh
static var shared_rim: ArrayMesh
static var shared_burst: ArrayMesh
var grains: MultiMeshInstance2D
var rim_mesh: MeshInstance2D
var burst_mesh: MeshInstance2D
var rocks := PackedVector4Array()
var banks := PackedFloat32Array()
static var shared_worm: Worm
static var _artwork: Texture2D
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

static func _append_quad(
  verts: PackedVector2Array, uvs: PackedVector2Array,
  custom: PackedFloat32Array, indices: PackedInt32Array,
  v: Vector2, uv: Vector2, kind: float, id: float, q_idx: float
) -> void:
  var base := verts.size()
  for c in 4:
    verts.append(v)
    uvs.append(uv)
    custom.append_array(PackedFloat32Array([kind, id, q_idx, float(c)]))
  indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))

static func make_rim_mesh() -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()

  # Kind 0: 3 fixed shoulder stones, 6 quads each.
  var start := 113.0
  for i in SHOULDER_LENGTHS.size():
    var seed := (i + 2) * 2.71 + 1.0
    var length: float = SHOULDER_LENGTHS[i] * (0.95 + 0.06 * sin(seed)) * 0.88
    var v := Vector2(seed, SHOULDER_WIDTHS[i])
    var uv := Vector2(start, length)
    for q in 6:
      _append_quad(verts, uvs, custom, indices, v, uv, 0.0, float(i), float(q))
    start += length * 0.69

  # Kind 1: stream rocks (every 34th slot), 3 quads each.
  for i in range(0, STREAM_COUNT, ROCK_STEP):
    var d := drift(i)
    var v := Vector2(d.x, d.y)
    var uv := Vector2(d.z, d.w)
    for q in 3:
      _append_quad(verts, uvs, custom, indices, v, uv, 1.0, float(i), float(q))

  # Kind 2: whirlpool particles around the energy medallion.
  for i in WHIRLPOOL_COUNT:
    var seed := i * 2.39996
    var v := Vector2(seed, fposmod(i * 0.2943, 1.0))
    var uv := Vector2(0.38 + 0.09 * sin(seed), 0.55 + 0.65 * cos(seed) * cos(seed))
    var quads := 3 if i % 16 == 0 else 1
    for q in quads:
      _append_quad(verts, uvs, custom, indices, v, uv, 2.0, float(i), float(q))

  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = verts
  data[Mesh.ARRAY_TEX_UV] = uvs
  data[Mesh.ARRAY_CUSTOM0] = custom
  data[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  mesh.custom_aabb = MESH_BOUNDS
  return mesh

static func make_burst_mesh() -> ArrayMesh:
  var verts := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()
  for i in BURST_COUNT:
    var mist := i % 4 == 0
    var rock := i % 17 == 1 and not mist
    var quads := 3 if rock else 1
    for q in quads:
      var base := verts.size()
      for c in 4:
        verts.append(Vector2.ZERO)
        custom.append_array(PackedFloat32Array([float(i), 1.0 if rock else 0.0, float(q), float(c)]))
      indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = verts
  data[Mesh.ARRAY_CUSTOM0] = custom
  data[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  mesh.custom_aabb = MESH_BOUNDS
  return mesh

func bind(icon: TextureRect, use_art := true) -> void:
  if use_art:
    if _artwork == null:
      _artwork = load("res://images/packed/card_portraits/status/frantic_escape.png")
    artwork = _artwork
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
  if not shared_rim:
    shared_rim = make_rim_mesh()
  rim_fx.shader = RimShader
  rim_mesh = MeshInstance2D.new()
  rim_mesh.mesh = shared_rim
  rim_mesh.material = rim_fx
  add_child(rim_mesh)
  if not shared_burst:
    shared_burst = make_burst_mesh()
  burst_fx.shader = BurstShader
  burst_mesh = MeshInstance2D.new()
  burst_mesh.mesh = shared_burst
  burst_mesh.material = burst_fx
  burst_mesh.hide()
  add_child(burst_mesh)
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
  rim_fx.set_shader_parameter("medallion", pit)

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
  gusts.apply(rim_fx)
  dunes.set_shader_parameter("phase", phase)
  dunes.set_shader_parameter("danger", danger)
  roll_stones()
  grains.material.set_shader_parameter("phase", phase)
  grains.material.set_shader_parameter("danger", danger)
  rim_fx.set_shader_parameter("phase", phase)
  rim_fx.set_shader_parameter("danger", danger)
  rim_fx.set_shader_parameter("vanish", vanish)
  var bursting := age > STRIKE and age < DURATION
  burst_mesh.visible = bursting
  if bursting:
    burst_mesh.transform = trail
    burst_fx.set_shader_parameter("age", age)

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
    var layer := gusts.layer_at(s)
    var crest := smoothstep(0.08, 0.92, layer.x)
    var bed := 3.8 + 2.4*layer.y + (3.0 + 6.8*danger)*crest*crest + 4.0*push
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
    mesh.set_instance_color(index, Color("ffe193") if i % 3 else Color("d58029"))
    index += 1
  return mesh
