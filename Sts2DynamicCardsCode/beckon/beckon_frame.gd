extends Node2D

const EyeShader := preload("res://Sts2DynamicCards/beckon/beckon_eye.gdshader")
const TideShader := preload("res://Sts2DynamicCards/beckon/beckon_tide.gdshader")
const BubblesShader := preload("res://Sts2DynamicCards/beckon/beckon_bubbles.gdshader")
const WispsShader := preload("res://Sts2DynamicCards/beckon/beckon_wisps.gdshader")
const HaloShader := preload("res://Sts2DynamicCards/beckon/beckon_halo.gdshader")
const EYE := Vector2(-5.5, -87.25)
const TRAVEL := Vector2(12, 6.25)
enum Action { WATCH, REVEAL, DRAW, PLAY, LIFT, STRIKE }
const REVEAL_TIME := 0.52
const SETTLE_TIME := 0.22
const DRAW_TIME := SETTLE_TIME + 1.02
const STRIKE_TIME := 0.50
const EYE_ACCENT := 0.38
const PLAY_TIME := 0.42
const DRIFT_TIME := 0.62
const PICKUP_GRIP := 0.28
const SEA := Color("031c27")
const MINT := Color("67e3d9")
const AMBER := Color("ffbc39")
const SOULS := 8
const BOUNDS := AABB(Vector3(-280.0, -340.0, -1.0), Vector3(560.0, 680.0, 2.0))

static var _shared_rim: Curve2D
static var _shared_size_along := 0.0
static var _shared_gates := Vector2.ZERO
static var _shared_flame: Texture2D
static var _shared_additive: CanvasItemMaterial
static var _shared_artwork: Texture2D
static var _shared_bubble: Texture2D
static var _shared_light: Texture2D
static var _shared_star: Texture2D
static var _shared_waves: Texture2D
static var _shared_tide: Texture2D
static var _shared_mist: Texture2D
static var _bubbles_mesh: MultiMesh
static var _wisps_mesh: MultiMesh
static var _halo_mesh: MultiMesh

var rim: Curve2D
var size_along := 0.0
var gates := Vector2.ZERO
var eye: ShaderMaterial
var tide: ShaderMaterial
var bubbles_fx: ShaderMaterial
var wisps_fx: ShaderMaterial
var halo_fx: ShaderMaterial
var _bubbles_node: MultiMeshInstance2D
var _wisps_node: MultiMeshInstance2D
var _halo_node: MultiMeshInstance2D
var _star_node: TextureRect
var _custom_wisps := false
var surface: TextureRect
var show_frame := true
var original: Texture2D
var artwork: Texture2D
var bubble: Texture2D
var light: Texture2D
var star: Texture2D
var clock := 0.0
var action := Action.WATCH
var age := 0.0
var gaze := Vector2.ZERO
var last_pointer := Vector2.INF
var still := 0.0
var hovering := false
var hover_age := 1.0
var attention := 0.0
var focus := Vector2.ZERO
var heartbeat := 0.0
var flare := 0.0
var warmth := 0.0
var rim_offset := 0.0
var glimmer := 0.0
var wave := -1.0
var draw_in := 0.0
var release := 0.0
var inhale_age := -1.0
var presence := 1.0
var aperture := 1.0
var entry_lid := 0.0
var play_travel := 0.25
var grip := 0.0
var pull_height := -1.0
var drift_out := 0.0
var pupil := EYE
var _head_positions := PackedVector2Array()
var sprite: Texture2D

static func _make_quad_multimesh(items: Array[Color]) -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_custom_data = true
  var quad := QuadMesh.new()
  quad.size = Vector2(2.0, 2.0)
  mesh.mesh = quad
  mesh.instance_count = items.size()
  mesh.custom_aabb = BOUNDS
  for idx in items.size():
    mesh.set_instance_transform_2d(idx, Transform2D.IDENTITY)
    mesh.set_instance_custom_data(idx, items[idx])
  return mesh

static func _ensure_shared() -> void:
  if _shared_rim != null:
    return
  _shared_artwork = load("res://images/packed/card_portraits/status/beckon.png")
  _shared_bubble = load("res://images/vfx/bubble_particle.png")
  _shared_light = load("res://images/vfx/light.png")
  _shared_star = load("res://images/vfx/common/common_clean_flare_1.png")
  _shared_waves = load("res://images/vfx/monsters/soul_fysh/beckonwave.png")
  _shared_tide = load("res://images/vfx/water_texture.png")
  _shared_mist = load("res://images/vfx/noise_cloud_seamless.png")
  _shared_additive = CanvasItemMaterial.new()
  _shared_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
  _shared_flame = load("res://images/vfx/fire/flame_paricle_tex.png")
  _shared_rim = Curve2D.new()
  # Explicit tangents make the turns continuous at the four corners.
  _shared_rim.bake_interval = 2.0
  _shared_rim.add_point(Vector2(0,202), Vector2(-42,0), Vector2(42,0))
  _shared_rim.add_point(Vector2(108,202), Vector2(-28,0), Vector2(25,0))
  _shared_rim.add_point(Vector2(144,157), Vector2(0,27), Vector2(0,-70))
  _shared_rim.add_point(Vector2(144,-160), Vector2(0,70), Vector2(0,-27))
  _shared_rim.add_point(Vector2(108,-202), Vector2(25,0), Vector2(-63,0))
  _shared_rim.add_point(Vector2(-108,-202), Vector2(63,0), Vector2(-25,0))
  _shared_rim.add_point(Vector2(-144,-160), Vector2(0,-27), Vector2(0,70))
  _shared_rim.add_point(Vector2(-144,157), Vector2(0,-70), Vector2(0,27))
  _shared_rim.add_point(Vector2(-108,202), Vector2(-25,0), Vector2(28,0))
  _shared_rim.add_point(Vector2(0,202), Vector2(-42,0), Vector2(42,0))
  _shared_size_along = _shared_rim.get_baked_length()
  _shared_gates = Vector2(
    _shared_rim.get_closest_offset(Vector2(-144,-79)),
    _shared_rim.get_closest_offset(Vector2(144,-79))
  )

  var bubble_items: Array[Color] = []
  for j in 31:
    bubble_items.append(Color(float(j), 0.0, 0.0, 0.0))
  _bubbles_mesh = _make_quad_multimesh(bubble_items)

  var wisp_items: Array[Color] = []
  for i in SOULS:
    for layer in 3:
      wisp_items.append(Color(float(i), float(layer), 0.0, 0.0))
  _wisps_mesh = _make_quad_multimesh(wisp_items)

  var halo_items: Array[Color] = [Color(0.0, 0.0, 0.0, 0.0)]
  for j in SOULS:
    halo_items.append(Color(1.0, float(j), 0.0, 0.0))
  _halo_mesh = _make_quad_multimesh(halo_items)

func bind(portrait: TextureRect) -> void:
  _ensure_shared()
  rim = _shared_rim
  size_along = _shared_size_along
  gates = _shared_gates
  surface = portrait
  original = portrait.texture if portrait else null
  artwork = _shared_artwork
  sprite = _shared_flame
  bubble = _shared_bubble
  light = _shared_light
  star = _shared_star
  _head_positions.resize(SOULS)
  if portrait:
    eye = ShaderMaterial.new()
    eye.shader = EyeShader
    portrait.texture = artwork
    portrait.material = eye
  if not show_frame:
    return
  tide = ShaderMaterial.new()
  tide.shader = TideShader
  tide.set_shader_parameter("waves", _shared_waves)
  tide.set_shader_parameter("tide", _shared_tide)
  tide.set_shader_parameter("mist", _shared_mist)
  var water := ColorRect.new()
  water.position = Vector2(-201, -262)
  water.size = Vector2(402, 524)
  water.mouse_filter = Control.MOUSE_FILTER_IGNORE
  water.material = tide
  water.show_behind_parent = true
  add_child(water)

  bubbles_fx = ShaderMaterial.new()
  bubbles_fx.shader = BubblesShader
  _bubbles_node = MultiMeshInstance2D.new()
  _bubbles_node.multimesh = _bubbles_mesh
  _bubbles_node.texture = bubble
  _bubbles_node.material = bubbles_fx
  add_child(_bubbles_node)

  wisps_fx = ShaderMaterial.new()
  wisps_fx.shader = WispsShader
  _wisps_node = MultiMeshInstance2D.new()
  _wisps_node.multimesh = _wisps_mesh
  _wisps_node.texture = sprite
  _wisps_node.material = wisps_fx
  add_child(_wisps_node)

  if surface:
    halo_fx = ShaderMaterial.new()
    halo_fx.shader = HaloShader
    _halo_node = MultiMeshInstance2D.new()
    _halo_node.multimesh = _halo_mesh
    _halo_node.texture = light
    _halo_node.material = halo_fx
    add_child(_halo_node)

    _star_node = TextureRect.new()
    _star_node.texture = star
    _star_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _star_node.stretch_mode = TextureRect.STRETCH_SCALE
    _star_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _star_node.material = _shared_additive
    _star_node.visible = false
    add_child(_star_node)

func start(event: Action, travel := 0.25) -> void:
  play_travel = travel
  pull_height = -1.0
  if event == Action.DRAW or event == Action.REVEAL:
    entry_lid = release
    grip = 0.0
  action = event
  age = 0.0

func pull(height: float) -> void:
  pull_height = height
  if height >= 0.0 and action == Action.DRAW:
    action = Action.WATCH

# Near the eye, use portrait units for fine movement. Farther out, let each
# axis use its own share of the viewport, even on a tilted card in the fan.
func present(time: float, delta: float, pointer: Vector2, hovered: bool, enabled: bool) -> void:
  # Keep the distance already travelled when the wisps slow down again.
  if warmth > 0.0 and show_frame:
    rim_offset = fposmod(rim_offset + 620.0 * warmth * delta, size_along)
  age += delta
  if pointer.distance_squared_to(last_pointer) > 2.0:
    last_pointer = pointer
    still = 0.0
  else:
    still += delta
  if hovered and not hovering:
    hover_age = 0.0
  hovering = hovered
  hover_age += delta
  if action != Action.PLAY:
    var target := lerpf(PICKUP_GRIP, 1.0, pull_height) if pull_height >= 0.0 else 0.0
    grip = move_toward(grip, target, delta * 7.0)
  var aim := Vector2.ZERO
  var near := 0.0
  var xform := get_global_transform_with_canvas()
  if not is_zero_approx(xform.determinant()):
    var local := xform.affine_inverse() * pointer - EYE
    var close := local / Vector2(84, 58)
    near = 1.0 - smoothstep(0.3, 1.9, close.length())
    var card_scale := Vector2(xform.x.length(), xform.y.length())
    var far := local * card_scale / (get_viewport_rect().size * Vector2(0.24, 0.62))
    aim = 0.4 * close / sqrt(1.0 + close.length_squared()) + Vector2(0.78 * tanh(far.x), 0.66 * tanh(far.y))
    # A brief glance away and back, never a continuous orbit.
    if still > 1.8:
      var t := fposmod(still - 1.8, 3.1)
      var glance := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.43, 0.69, t))
      var side := -1.0 if aim.x > 0.0 else 1.0
      aim = aim.lerp(Vector2(side * 0.68, 0.23), glance * (0.15 if hovered else 0.34))
  attention = lerpf(attention, maxf(near, 0.45 if hovered else 0.0), 1.0 - exp(-delta * 14.0))
  gaze = gaze.lerp(aim.limit_length(), 1.0 - exp(-delta * (20.0 if hovered else 13.0)))
  pose(time, gaze, enabled)

func pose(time: float, aim: Vector2, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == eye) != enabled:
    surface.material = eye if enabled else null
    surface.texture = artwork if enabled else original
  if not enabled:
    return
  clock = time
  # Match the 0.25 s swell and 0.5 s fall of NSoulFyshVfx.StartBeckon/EndBeckon.
  var beat := fposmod(clock + 0.4, 2.36)
  var rise := 1.0 - pow(1.0 - clampf(beat / 0.25, 0, 1), 2)
  var fall := 1.0 - pow(clampf((beat - 0.25) / 0.50, 0, 1), 2)
  heartbeat = 0.3 + 0.7 * rise * fall
  var blink_age := fposmod(clock, 5.68)
  var lid := smoothstep(2.84, 2.98, blink_age) * (1.0 - smoothstep(3.02,3.26,blink_age))
  var lock := smoothstep(0.0, 0.055, hover_age) * (1.0 - smoothstep(0.055, 0.23, hover_age))
  var center := 0.0
  draw_in = 0.0
  inhale_age = -1.0
  release = 0.0
  drift_out = 0.0
  presence = 1.0
  glimmer = 0.0
  flare = 0.0
  warmth = 0.0
  wave = -1.0
  match action:
    Action.REVEAL:
      lid = 1.0 - smoothstep(0.07, 0.42, age)
      center = 1.0 - smoothstep(0.30, REVEAL_TIME, age)
      wave = age / REVEAL_TIME
      glimmer = 0.44 * sin(PI * clampf(wave, 0.0, 1.0))
      if age >= REVEAL_TIME:
        action = Action.WATCH
    Action.DRAW:
      # Wait for the fan to spread before the wisps leave the visible corners.
      var t := maxf(0.0, age - SETTLE_TIME)
      lid = maxf(entry_lid, 0.56 * smoothstep(0.0, 0.14, age)) * (1.0 - smoothstep(0.0, 0.19, t))
      inhale_age = t if age >= SETTLE_TIME and t < 0.75 else -1.0
      var recovery := smoothstep(0.68, DRAW_TIME - SETTLE_TIME, t)
      draw_in = smoothstep(0.0, 0.54, t) * (1.0 - recovery)
      center = smoothstep(0.0, 0.25, t) * (1.0 - recovery)
      presence = 1.0 - smoothstep(0.60, 0.75, t) + smoothstep(0.75, DRAW_TIME - SETTLE_TIME, t)
      glimmer = smoothstep(0.45, 0.67, t) * (1.0 - smoothstep(0.67, 1.0, t))
      if age >= DRAW_TIME:
        action = Action.WATCH
    Action.WATCH:
      # The wisps keep swimming along the rim as the lids narrow.
      lid = lerpf(lid, 0.58, grip)
      center = grip
    Action.PLAY:
      var snap := smoothstep(0.0, play_travel, age) if play_travel > 0.02 else 1.0
      lid = lerpf(maxf(0.58 * grip, 0.25), 1.0, snap)
      release = 0.42 * snap + 0.58 * smoothstep(0.0, PLAY_TIME, age)
      # The lids snap shut at game speed, but the wisps drift in real time.
      drift_out = 1.0 - pow(1.0 - minf(age / DRIFT_TIME, 1.0), 1.7)
      presence = 1.0 - smoothstep(0.025, DRIFT_TIME, age)
      center = lid
    Action.LIFT:
      center = smoothstep(0.0, play_travel * 0.72, age)
      lid = 0.53 * center
      warmth = smoothstep(0.0, 0.18, age)
    Action.STRIKE:
      # Open the eye on resolution. The water changes colour in place.
      lid = 0.0
      center = 1.0 - smoothstep(0.23, STRIKE_TIME, age)
      flare = EYE_ACCENT * (1.0 - smoothstep(0.05, 0.27, age))
      warmth = 1.0 - smoothstep(0.07, STRIKE_TIME, age)
      if age >= STRIKE_TIME:
        action = Action.WATCH
  if action != Action.WATCH or pull_height >= 0.0:
    lock = 0.0
  lid *= 1.0 - lock
  aperture = 1.0 - smoothstep(0.28,0.9,lid)
  focus = aim * (1.0 - center)
  pupil = EYE + focus * TRAVEL
  if surface:
    eye.set_shader_parameter("phase", time)
    # One source of truth for the 1000x760 painting and the 250x190 overlay.
    eye.set_shader_parameter("shift", focus * TRAVEL * 4.0)
    eye.set_shader_parameter("attention", attention * (1.0 - center) + lock * 1.4)
    eye.set_shader_parameter("glimmer", glimmer)
    eye.set_shader_parameter("wave", wave)
    eye.set_shader_parameter("heartbeat", heartbeat)
    eye.set_shader_parameter("blink", lid)
    eye.set_shader_parameter("flare", flare)
    eye.set_shader_parameter("released", release)
  if not show_frame:
    return
  tide.set_shader_parameter("phase", time)
  tide.set_shader_parameter("heartbeat", heartbeat)
  tide.set_shader_parameter("pull", draw_in)
  # A press alone only narrows the lids. Keep the last drag height during
  # play so the rim fades from its current brightness without flashing back.
  var lift := smoothstep(PICKUP_GRIP, 1.0, grip) if action == Action.WATCH or action == Action.PLAY else 0.0
  tide.set_shader_parameter("hand_lift", lift)
  tide.set_shader_parameter("warmth", warmth)
  tide.set_shader_parameter("released", release)
  tide.set_shader_parameter("wave", wave)
  for j in SOULS:
    _head_positions[j] = _soul_pos(j)

  var show_particles := presence > 0.012
  _bubbles_node.visible = show_particles
  if show_particles:
    bubbles_fx.set_shader_parameter("phase", clock)
    bubbles_fx.set_shader_parameter("presence", presence)
  _wisps_node.visible = show_particles and not _custom_wisps
  if _wisps_node.visible:
    wisps_fx.set_shader_parameter("phase", clock)
    wisps_fx.set_shader_parameter("presence", presence)
    wisps_fx.set_shader_parameter("heartbeat", heartbeat)
    wisps_fx.set_shader_parameter("draw_in", draw_in)
    wisps_fx.set_shader_parameter("pupil", pupil)
    wisps_fx.set_shader_parameter("heads", _head_positions)
  if surface:
    halo_fx.set_shader_parameter("phase", clock)
    halo_fx.set_shader_parameter("presence", presence)
    halo_fx.set_shader_parameter("heartbeat", heartbeat)
    halo_fx.set_shader_parameter("glimmer", glimmer)
    halo_fx.set_shader_parameter("aperture", aperture)
    halo_fx.set_shader_parameter("release", release)
    halo_fx.set_shader_parameter("pupil", pupil)
    halo_fx.set_shader_parameter("heads", _head_positions)
    _star_node.visible = glimmer > 0.0
    if _star_node.visible:
      var rays := Vector2(265.0, 92.0) * glimmer
      _star_node.position = pupil - rays * 0.5
      _star_node.size = rays
      _star_node.modulate = Color(1.0, 0.9, 0.7, 0.23 * glimmer)
  if _custom_wisps:
    queue_redraw()

func _current(distance: float, drift: float) -> Vector2:
  var point := rim.sample_baked_with_rotation(fposmod(distance, size_along), true)
  return point.origin + point.y * drift

func _distance(index: int, time: float) -> float:
  return size_along * index / SOULS + 39 * sin(2.4 * index) + 96 * time - 10 * cos(time * 2.66) + rim_offset

func _soul_pos(index: int) -> Vector2:
  var seed := 2.4 * index
  # Release from the position each wisp actually occupied at play time.
  var swim_time := clock - age if action == Action.PLAY else clock
  var s := _distance(index, swim_time)
  var drift := 2.8 + 6.7 * sin(swim_time * 4.1 + seed)
  var p := _current(s, drift)
  if inhale_age >= 0:
    # Pick the nearer side on entry. Follow the rim to eye level before
    # diving inward, so the wisps never sweep across the rules text.
    var origin := _distance(index, clock - inhale_age)
    var side := signf(_current(origin, 0).x)
    var gate := gates.x if side < 0 else gates.y
    var delta := fposmod(gate - origin + size_along * 0.5, size_along) - size_along * 0.5
    var wait := 0.018 * (index * 3 % SOULS)
    var travel := inhale_age * 0.80 - wait
    var bend := smoothstep(0.0,0.27,travel)
    var dive := smoothstep(0.21,0.46,travel) if surface else 0.0
    p = _current(lerpf(s, origin + delta, bend), drift * (1 - bend))
    var curve := Vector2(-side * 9, 46.0 * sin(seed + 1.0))
    p = p.lerp(pupil, dive) + curve * sin(PI * dive)
  elif drift_out > 0.0:
    # Fan gently upward. Lower wisps skim the bottom corners until they
    # are clear of the rules text instead of rising through the description.
    var progress := drift_out
    var spread := p.normalized() * (65.0 + 16.0 * sin(seed))
    var rise := Vector2(11.0 * sin(clock * 5.0 + seed), -102.0 - 20.0 * cos(seed))
    if p.y > 155.0 and absf(p.x) < 146.0:
      var side := -1.0 if _current(s, 0.0).x < 0.0 else 1.0
      p.x = lerpf(p.x, side * 184.0, 1.0 - pow(1.0 - progress, 2.0))
      p.y += rise.y * smoothstep(0.46, 1.0, progress)
    else:
      p += (spread + rise) * progress
  # Leave room for the wider head of each spirit beside multi-line text.
  var text_band := smoothstep(9.0, 36.0, p.y) * (1.0 - smoothstep(169.0, 196.0, p.y))
  p.x += 4.6 * signf(p.x) * text_band
  return p
