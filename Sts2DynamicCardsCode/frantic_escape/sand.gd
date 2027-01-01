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
const STREAM_COUNT := 514
const WIND_BY_COST := [0., .16, .53, .81, 1.]
const WIND_RAMP := 1.85
const Orbit := preload("orbit.gd")
const BURST_COUNT := 420
const WHIRLPOOL_COUNT := 56
const MESH_BOUNDS := AABB(Vector3(-450.0, -450.0, -1.0), Vector3(900.0, 900.0, 2.0))
var front_orbit: MeshInstance2D
var rear_orbit: MeshInstance2D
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
static var shared_worm: Worm
static var _artwork: Texture2D
var socket: MeshInstance2D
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
var lean := 0.0
var arrival_start := -1.0
var from_draw := false
var pulse := Vector4.ZERO
var wind_level := 0.
var wind_time := 0.
var _last_time := -1.
var _last_cost := -1
var lap_offset := float(hash(get_instance_id()) & 65535)/65536.

# Triggered by pile preview or a successful draw, never by bind/reload.
func arrive(time: float, drawn: bool, delay := 0.) -> void:
  arrival_start = time + delay
  from_draw = drawn
  phase = -1.

func reset_arrival() -> void:
  arrival_start = -1.
  from_draw = false
  phase = -1.

# The leading spiral meets the heel once per revolution. The flat sand
# on the bevel carries a separate impact wave on creation, draw or play.
func drive() -> void:
  var lap := fposmod(wind_time/3.2 + lap_offset, 1.)
  var stamp := (1.-smoothstep(.0,.083,minf(lap,1.-lap))) * (1.-tension)
  var elapsed := phase-arrival_start
  var entry := clampf(elapsed/(.56 if from_draw else .76),0.,1.) if arrival_start >= 0. else 1.
  var origin := -578. if from_draw else 0.
  var power := smoothstep(0.,.12,entry) * (1.-smoothstep(.72,1.,entry))
  var distance := 762.*entry
  if age < DURATION:
    entry = 1.
    origin = 362.
    var kick := clampf((age-STRIKE)/.38,0.,1.)
    distance = 760.*kick*(1.72-.72*kick)
    power = smoothstep(0.,.07,kick)*(1.-smoothstep(.64,1.,kick))
    stamp = 0.
  pulse = Vector4(origin,distance,power,362.+1380.*lap)
  if artwork:
    wind.set_shader_parameter("stride_cue",Vector4(stamp,entry,lean,wind_level))

static func _append_quad(
  verts: PackedVector2Array, uvs: PackedVector2Array,
  custom: PackedFloat32Array, indices: PackedInt32Array,
  v: Vector2, uv: Vector2, id: float, q_idx: float
) -> void:
  var base := verts.size()
  for c in 4:
    verts.append(v)
    uvs.append(uv)
    custom.append_array(PackedFloat32Array([0., id, q_idx, float(c)]))
  indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))

static func make_rim_mesh() -> ArrayMesh:
  var verts := PackedVector2Array()
  var uvs := PackedVector2Array()
  var custom := PackedFloat32Array()
  var indices := PackedInt32Array()

  # Whirlpool particles around the energy medallion.
  for i in WHIRLPOOL_COUNT:
    var seed := i * 2.39996
    var v := Vector2(seed, fposmod(i * 0.2943, 1.0))
    var uv := Vector2(0.38 + 0.09 * sin(seed), 0.55 + 0.65 * cos(seed) * cos(seed))
    var quads := 3 if i % 16 == 0 else 1
    for q in quads:
      _append_quad(verts, uvs, custom, indices, v, uv, float(i), float(q))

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
  dunes.shader = Dunes
  Orbit.dunes(self, dunes)
  var host := icon.get_node("%Frame") as CanvasItem
  rear_orbit = Orbit.ring(host, true)
  # Use card-local coordinates even if a pooled card starts at zero scale.
  var overlay := icon.get_node("%OverlayContainer") as CanvasItem
  var local := overlay.get_transform() * transform
  rear_orbit.transform = host.get_transform().affine_inverse() * local
  front_orbit = Orbit.ring(self, false)
  if not shared_grains:
    shared_grains = make_grains()
  grains = MultiMeshInstance2D.new()
  grains.multimesh = shared_grains
  grains.material = ShaderMaterial.new()
  grains.material.shader = Grains
  grains.material.set_shader_parameter("join_art", use_art)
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
  socket = worm.mount(icon)
  pit = local.affine_inverse() * icon.get_transform() * (icon.size * .5)
  var offset := lap_offset*1380.
  for orbit in [front_orbit,rear_orbit]:
    orbit.material.set_shader_parameter("medallion", pit)
    orbit.material.set_shader_parameter("orbit_start", offset)
    orbit.material.set_shader_parameter("join_art",use_art)
  dunes.set_shader_parameter("medallion", pit)
  grains.material.set_shader_parameter("medallion", pit)
  rim_fx.set_shader_parameter("medallion", pit)

# Integrate angular speed instead of multiplying a running clock by the
# cost. Discounts and higher costs cannot teleport stones across the art.
static func strength_for_cost(cost: int) -> float:
  return WIND_BY_COST[clampi(cost,0,WIND_BY_COST.size()-1)]

func advance_wind(time: float, cost: int) -> void:
  var target := strength_for_cost(cost)
  if _last_time < 0. or time < _last_time:
    wind_level = target
    wind_time = time * (.75+1.28*target)
  else:
    var dt := time-_last_time
    var before := wind_level
    var ramp := minf(dt,absf(target-before)/WIND_RAMP)
    wind_level = move_toward(before,target,dt*WIND_RAMP)
    # Only the ramp is a trapezoid. A long frame may finish at steady speed.
    wind_time += dt*(.75+1.28*wind_level) + ramp*.64*(before-wind_level)
  _last_time = time

func pose(time: float, pressure: float, lift: float, release: float, spray: Transform2D, drift_x := 0., cost := 1) -> void:
  if phase == time and cost == _last_cost and danger == pressure and tension == lift and age == release and trail == spray and lean == drift_x:
    return
  _last_cost = cost
  advance_wind(time,cost)
  phase = time
  danger = pressure
  tension = lift
  age = release
  trail = spray
  lean = drift_x
  drive()
  scatter = smoothstep(STRIKE, 0.09, age) * (1.0 - smoothstep(0.18, 0.76, age))
  gape = smoothstep(0.33, 1.0, danger)
  fangs = smoothstep(0.68, 0.97, danger)
  bite = smoothstep(0.09, 0.185, age) * (1 - smoothstep(0.4, 0.7, age))
  vanish = smoothstep(0.18, 0.36, age) * (1 - smoothstep(0.55, DURATION, age))
  if artwork:
    wind.pose(phase, tension, age)
  if not socket:
    return
  if socket.material:
    var radius := 28.2 + 3.2*gape + .42*sin(phase*2.8) - bite
    var reveal := smoothstep(.18,.68,danger)*(1.-vanish)
    socket.material.set_shader_parameter("warning", Vector4(radius,reveal,fangs*(1.-vanish),phase))
  cloud.visible = age > STRIKE and age < 0.63
  if cloud.visible:
    cloud.position = trail * CONTACT - cloud.pivot_offset
    cloud.rotation = trail.get_rotation()
    cloud.scale = trail.get_scale()
    cloud.material.set_shader_parameter("age", age - STRIKE)
  gusts.sample(wind_time)
  gusts.apply(dunes)
  gusts.apply(grains.material)
  var pull := Vector2(tension, lean)
  var storm := Vector2(wind_time,wind_level)
  for mat in [dunes, grains.material, front_orbit.material, rear_orbit.material]:
    mat.set_shader_parameter("pulse", pulse)
    mat.set_shader_parameter("pull", pull)
    mat.set_shader_parameter("storm", storm)
  dunes.set_shader_parameter("phase", phase)
  for orbit in [front_orbit,rear_orbit]:
    orbit.material.set_shader_parameter("phase",phase)
    orbit.material.set_shader_parameter("scatter", scatter)
  grains.material.set_shader_parameter("phase", phase)
  grains.material.set_shader_parameter("scatter",scatter)
  rim_fx.set_shader_parameter("phase", phase)
  rim_fx.set_shader_parameter("danger", danger)
  rim_fx.set_shader_parameter("vanish", vanish)
  var bursting := age > STRIKE and age < DURATION
  burst_mesh.visible = bursting
  if bursting:
    burst_mesh.transform = trail
    burst_fx.set_shader_parameter("age", age)

# Each card supplies its own time and pressure to the same grain mesh.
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
  mesh.instance_count = STREAM_COUNT
  mesh.custom_aabb = AABB(Vector3(-260, -310, 0), Vector3(520, 620, 1))
  for i in STREAM_COUNT:
    var v := drift(i)
    mesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
    mesh.set_instance_custom_data(i, Color(v.x, v.y, v.z, v.w))
    mesh.set_instance_color(i, Color("ffe193") if i % 3 else Color("d58029"))
  return mesh
