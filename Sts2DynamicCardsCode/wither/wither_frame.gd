extends Node2D

# Wither is unbounded. Material density approaches a visual limit; each upgrade
# still sends a fresh wave up the card, regardless of the current portrait.
const SHADER := preload("res://Sts2DynamicCards/wither/wither_tide.gdshader")
const DUST_SHADER := preload("res://Sts2DynamicCards/wither/wither_dust.gdshader")
const FX := "res://images/vfx/monsters/aeon_glass/"
const Grip := preload("wither_grip.gd")
const BOUNDS := AABB(Vector3(-210.0, -260.0, -1.0), Vector3(420.0, 520.0, 2.0))

static var _shared_vapor: Texture2D
static var _shared_grain: Texture2D
static var _shared_hourglass: Texture2D
static var _shared_ember: Texture2D
static var _ember_mesh: MultiMesh
static var _hourglass_mesh: MultiMesh

var mist := ShaderMaterial.new()
var dust_fx := ShaderMaterial.new()
var embers: MultiMeshInstance2D
var imprints: MultiMeshInstance2D
var grip := Grip.new()
var clock := 0.0
var level := 0
var strength := 0.0
var age := 0.0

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
  mist.shader = SHADER
  mist.set_shader_parameter("vapor", _shared_vapor)
  mist.set_shader_parameter("grain", _shared_grain)
  rim.material = mist
  add_child(rim)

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

  # Keep embers and the thin hourglass imprint behind the small joints.
  add_child(grip)

func pose(time: float, upgrades: int, since_upgrade: float) -> void:
  clock = time
  level = upgrades
  age = since_upgrade
  strength = level / (3.0 + level)
  mist.set_shader_parameter("phase", clock)
  mist.set_shader_parameter("strength", strength)
  mist.set_shader_parameter("surge_age", minf(2.0, age))
  dust_fx.set_shader_parameter("phase", clock)
  dust_fx.set_shader_parameter("age", age)
  imprints.visible = age < 1.0
  grip.pose(time, level, age)
