extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Rim := preload("res://Sts2DynamicCards/soot/smoke.gdshader")
const Wick := preload("res://Sts2DynamicCards/soot/cinder.gdshader")
const Ash := preload("res://Sts2DynamicCards/soot/ash.gdshader")
const BurnThrough := preload("res://Sts2DynamicCardsCode/soot/burn_through.gd")
const RISE := .38
const SETTLE := 1.25
const FLASH := .16
const FLOATERS := 12
const CAPACITY := 76
const DRAW_TIME := 1.0
const DRAW_FLAKES := 44

# Only idle oscillations vary by view. All response times stay in seconds.
static var _noise_texture: Texture2D
var phase_offset := (hash(get_instance_id()) & 1023) * .0121
var flakes: MultiMeshInstance2D
var ash := ShaderMaterial.new()
var focused := false
var lift := 0.0
var flame := 0.0
var draw_age := DRAW_TIME
var gust_age := 2.0
var snuff_age := 2.0
var ignited := false
var burn_age := 0.0
var burn: BurnThrough

func bind(target: TextureRect) -> void:
  setup(target, "soot", Wick, Rim)
  if _noise_texture == null:
    _noise_texture = load("res://images/vfx/noise_cloud_seamless.png")
  if surface:
    portrait_fx.set_shader_parameter("cloud", _noise_texture)
  if show_frame:
    rim.set_shader_parameter("cloud", _noise_texture)
  # Individual flakes move in the vertex shader. No mouse trail texture,
  # particle nodes, per-frame instance uploads or calls to the game RNG.
  flakes = MultiMeshInstance2D.new()
  var batch := MultiMesh.new()
  batch.transform_format = MultiMesh.TRANSFORM_2D
  var quad := QuadMesh.new()
  quad.size = Vector2(2,2)
  batch.mesh = quad
  batch.instance_count = CAPACITY
  batch.visible_instance_count = FLOATERS
  batch.custom_aabb = AABB(Vector3(-212,-280,-1),Vector3(424,555,2))
  for i in CAPACITY:
    batch.set_instance_transform_2d(i, Transform2D.IDENTITY)
  flakes.multimesh = batch
  ash.shader = Ash
  ash.set_shader_parameter("frame_only", not surface)
  ash.set_shader_parameter("art_only", not show_frame)
  flakes.material = ash
  if show_frame:
    add_child(flakes)
  else:
    surface.add_child(flakes)
    flakes.position = Vector2(125,168)

func reset() -> void:
  cancel_exhaust()
  draw_age = DRAW_TIME
  focused = false
  lift = 0.0
  flame = 0.0
  gust_age = 2.0
  snuff_age = 2.0
  ignited = false
  burn_age = 0.0

func drawn() -> void:
  if not ignited and not focused:
    draw_age = 0.0

func cancel_exhaust() -> void:
  if is_instance_valid(burn):
    burn.cancel()
  burn = null

func ignite(card: Control = null, vfx: Control = null, quick := false, shortened := false) -> void:
  if ignited:
    return
  ignited = true
  draw_age = DRAW_TIME
  burn_age = 0.0
  focused = false
  gust_age = 2.0
  snuff_age = 2.0
  # Do not mask a disabled layer, including another mod's portrait.
  if card and vfx and show_frame and surface:
    burn = BurnThrough.new()
    if not burn.mount(card, vfx, quick, rim.get_shader_parameter("cloud"), phase_offset):
      burn.free()
      burn = null
    elif shortened:
      var duration = vfx.get("_exhaustDuration")
      burn.speed = BurnThrough.DURATION / (duration if duration is float and duration > 0.0 else .4)

func _breathe(delta: float, hover: bool) -> void:
  # Briefly crossing the hand should not send up a full cloud. Returning
  # before the ash has settled just feeds the same flame.
  if focused != hover:
    focused = hover
    if hover:
      draw_age = DRAW_TIME
      if lift < .5:
        gust_age = 0.0
      snuff_age = 2.0
    else:
      if flame > .6:
        snuff_age = 0.0
      else:
        gust_age = 2.0
  lift = move_toward(lift, 1.0 if hover else 0.0, delta / (RISE if hover else SETTLE))
  flame = move_toward(flame, 1.0 if hover else 0.0, delta / (.16 if hover else .18))
  gust_age = minf(2.0, gust_age + delta)
  snuff_age = minf(2.0, snuff_age + delta)

func present(clock: float, delta: float, hover: bool, enabled: bool) -> void:
  var whole := is_instance_valid(burn)
  if ignited:
    burn_age = minf(1.0, burn_age + delta * (burn.speed if whole else 1.0))
  else:
    _breathe(delta, hover)
    draw_age = minf(DRAW_TIME, draw_age + delta)
  var heat := smoothstep(0.0, FLASH, burn_age)
  update_layers(clock + phase_offset, heat, enabled)
  flakes.visible = enabled and burn_age < .72 and not whole
  if not enabled:
    return
  # Keep the ember visible long enough for the next card to pass in front.
  # This glow never raises the hover flame.
  var impact := smoothstep(.14,.30,draw_age) * (1.0 - smoothstep(.43,.88,draw_age))
  var arrival := Vector2(draw_age,impact)
  # The wick responds first. A short updraft reaches the banks later.
  var gust := smoothstep(.04,.19,gust_age) * (1.0 - smoothstep(.19,.65,gust_age)) * flame
  var flare := heat * (1.0 - smoothstep(FLASH,.45,burn_age))
  var air := Vector3(smoothstep(0.0, 1.0, lift), gust, flare * (.78 if whole else 1.0))
  if surface:
    portrait_fx.set_shader_parameter("arrival", arrival)
    portrait_fx.set_shader_parameter("air", air)
    portrait_fx.set_shader_parameter("flame", flame)
    portrait_fx.set_shader_parameter("snuff", snuff_age)
    portrait_fx.set_shader_parameter("updraft", gust_age)
  if show_frame:
    rim.set_shader_parameter("arrival", arrival)
    rim.set_shader_parameter("air", air)
    rim.set_shader_parameter("burning", whole)
  ash.set_shader_parameter("phase", time)
  ash.set_shader_parameter("arrival", arrival)
  ash.set_shader_parameter("ages", Vector3(gust_age, snuff_age, burn_age))
  ash.set_shader_parameter("lift", lift)
  var busy := ignited or gust_age < 1.3 or snuff_age < 1.4
  var count := DRAW_FLAKES if draw_age < DRAW_TIME else FLOATERS
  flakes.multimesh.visible_instance_count = CAPACITY if busy else count
