extends Node2D

# Wither is unbounded. Material density approaches a visual limit; each upgrade
# still sends a fresh wave up the card, regardless of the current portrait.
const SHADER := preload("res://Sts2DynamicCards/wither/wither_tide.gdshader")
const DUST_SHADER := preload("res://Sts2DynamicCards/wither/wither_dust.gdshader")
const FX := "res://images/vfx/monsters/aeon_glass/"
const Grip := preload("wither_grip.gd")
const Assets := preload("wither_assets.gd")
const Portrait := preload("portrait.gd")
const Pressure := preload("pressure.gd")
const DRAW_TIME := .96
const RESOLVE := 1.12
const WINDUP := .30
const CONTACT := .432
const BOUNDS := AABB(Vector3(-210.0, -260.0, -1.0), Vector3(420.0, 520.0, 2.0))

static var _shared_vapor: Texture2D
static var _shared_grain: Texture2D
static var _shared_hourglass: Texture2D
static var _shared_ember: Texture2D
static var _ember_mesh: MultiMesh
static var _hourglass_mesh: MultiMesh

var show_frame := true
var art: Portrait
var mist: ShaderMaterial
var dust_fx: ShaderMaterial
var embers: MultiMeshInstance2D
var imprints: MultiMeshInstance2D
var grip: Grip
var pressure: Pressure
var level := -1
var strength := 0.0
var focus := 0.0
var draw_age := DRAW_TIME
var strike := RESOLVE
var _draw_start := -DRAW_TIME
var _lift_start := -1.0
var _travel := .25
var _hit_start := -RESOLVE

static func _make_dust_mesh(items: Array[Color]) -> MultiMesh:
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

func _ready() -> void:
  if not show_frame:
    return
  if _shared_vapor == null:
    _shared_vapor = load(FX + "aeonglass_scrolling_smoke.png")
    _shared_grain = load("res://images/vfx/noise_cloud_seamless.png")
    _shared_hourglass = load(FX + "aeonglass_whither_particle.png")
    _shared_ember = load("res://images/vfx/common/common_glow_speck.png")
    var ember_items: Array[Color] = []
    for i in 62:
      ember_items.append(Color(0.0, float(i), 0.0, 0.0))
    _ember_mesh = _make_dust_mesh(ember_items)
    _hourglass_mesh = _make_dust_mesh([Color(1.0, -1.0, 0.0, 0.0), Color(1.0, 1.0, 0.0, 0.0)])

  var rim := ColorRect.new()
  rim.position = Vector2(-192, -256)
  rim.size = Vector2(384, 512)
  rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rim.show_behind_parent = true
  mist = ShaderMaterial.new()
  mist.shader = SHADER
  mist.set_shader_parameter("vapor", _shared_vapor)
  mist.set_shader_parameter("grain", _shared_grain)
  rim.material = mist
  add_child(rim)

  dust_fx = ShaderMaterial.new()
  dust_fx.shader = DUST_SHADER
  embers = MultiMeshInstance2D.new()
  embers.multimesh = _ember_mesh
  embers.texture = _shared_ember
  embers.material = dust_fx
  add_child(embers)

  imprints = MultiMeshInstance2D.new()
  imprints.multimesh = _hourglass_mesh
  imprints.texture = _shared_hourglass
  imprints.material = dust_fx
  imprints.visible = false
  add_child(imprints)

  # Read the two short strips after the smoke and before drawing the nails.
  pressure = Pressure.new()
  pressure.frame_only = not is_instance_valid(art)
  add_child(pressure)
  grip = Grip.new()
  add_child(grip)

func bind_art(target: TextureRect) -> Portrait:
  art = Portrait.new()
  target.add_child(art)
  target.resized.connect(art.fit)
  art.fit()
  if pressure:
    pressure.frame_only = false
  return art

func set_level(upgrades: int, morph: bool) -> void:
  var next := clampi(upgrades, 0, 2)
  var previous := mini(level, 2) if level >= 0 and morph else next
  level = upgrades
  if grip:
    grip.set_stage(next, previous)
    strength = level / (3.0 + level)
    mist.set_shader_parameter("strength", strength)
  if is_instance_valid(art):
    art.set_stage(Assets.portraits(), next, morph)

func returned() -> void:
  _lift_start = -1.
  _hit_start = -RESOLVE
  _draw_start = -DRAW_TIME
  focus = 0.
  if pressure:
    pressure.hide()

func drawn(time: float) -> void:
  returned()
  _draw_start = time

func lift(time: float, travel: float) -> void:
  returned()
  _lift_start = time
  _travel = maxf(.01, travel)

func hit(time: float) -> void:
  # Instant mode may skip the entire visible lift. Start on contact either way.
  _draw_start = -DRAW_TIME
  _lift_start = -1.
  _hit_start = time
  focus = 0.

func advance(time: float, dt: float, upgrades: int, age: float, hovered: bool) -> void:
  # Use the card's clock so a culled copy never replays a stale draw or dent.
  var beat := minf(RESOLVE, CONTACT + time - _hit_start)
  if _lift_start >= 0.:
    beat = WINDUP * clampf((time-_lift_start)/_travel, 0., 1.)
  var target := 1. if hovered and beat >= RESOLVE else 0.
  focus = lerpf(focus, target, 1.-exp(-dt*9.))
  pose(time, upgrades, age, minf(DRAW_TIME,time-_draw_start), beat, focus)

func pose(time: float, upgrades: int, age: float, arrival := DRAW_TIME,
    beat := RESOLVE, attention := 0.) -> void:
  if upgrades != level:
    set_level(upgrades, upgrades > level and level >= 0)
  draw_age = arrival
  strike = beat
  if is_instance_valid(art):
    art.pose(time, age, beat, attention, true)
  if not show_frame:
    return
  mist.set_shader_parameter("phase", time)
  mist.set_shader_parameter("surge_age", minf(2.0, age))
  dust_fx.set_shader_parameter("phase", time)
  dust_fx.set_shader_parameter("age", age)
  imprints.visible = age < 1.0
  pressure.pose(time, beat, grip.stage, attention, grip.visible)
  if grip.visible:
    grip.pose(time, age, arrival, beat, attention)
