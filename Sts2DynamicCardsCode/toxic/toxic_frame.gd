extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Liquid := preload("res://Sts2DynamicCards/toxic/liquid.gdshader")
const Bubbles := preload("res://Sts2DynamicCards/toxic/bubbles.gdshader")
const Rim := preload("res://Sts2DynamicCards/toxic/rim.gdshader")
const Drain := preload("res://Sts2DynamicCards/toxic/drain.gdshader")
const Pop := preload("res://Sts2DynamicCards/toxic/pop.gdshader")
const Wake := preload("res://Sts2DynamicCards/toxic/wake.gdshader")
const Froth := preload("res://Sts2DynamicCards/toxic/froth.gdshader")
const Overflow := preload("res://Sts2DynamicCards/toxic/overflow.gdshader")
const Wash := preload("res://Sts2DynamicCards/toxic/wash.gdshader")
const OVERFLOW_TIME := 0.61
const WASH_TIME := 0.54
const CLEAR_TIME := 0.26
const STOP_EMITTING := 0.40

const PEAK := 0.10
const DURATION := 0.88

# Sources in the 250 x 190 portrait, maximum radius and rise. The longer
# streams flank the symbol. Only shallow blisters fit along the bottom.
const VENTS := [
  Vector4(23, 115, 12, 65), Vector4(215, 158, 15, 65),
  Vector4(68, 172, 13, 32), Vector4(229, 90, 10, 52),
  Vector4(41, 162, 16, 64), Vector4(199, 100, 12, 62),
  Vector4(51, 83, 11, 51), Vector4(178, 169, 11, 35),
  Vector4(17, 166, 8, 44), Vector4(235, 161, 9, 59),
  Vector4(94, 170, 10, 16), Vector4(151, 170, 9, 15),
  Vector4(34, 128, 10, 43), Vector4(208, 129, 12, 43),
  Vector4(51, 169, 9, 34), Vector4(201, 168, 9, 36),
]

# A leader and three satellites per group. Lane -1/+1 follows the left/right
# rim, other lanes rise across the face at that x. Times are measured from
# lift-off, with the largest groups straddling arrival in Play (~0.25 s).
# (lane, start time, radius, lifetime)
const CURRENTS := [
  Vector4(-1, -0.14, 21, 0.45), Vector4(1, -0.11, 27, 0.46),
  Vector4(-1, -0.06, 29, 0.43), Vector4(1, -0.03, 16, 0.44),
  Vector4(-1, 0.02, 17, 0.46), Vector4(1, 0.04, 36, 0.43),
  Vector4(-1, 0.09, 34, 0.39), Vector4(1, 0.12, 20, 0.40),
  Vector4(-1, 0.17, 20, 0.35), Vector4(1, 0.19, 29, 0.36),
  Vector4(-1, 0.24, 26, 0.32), Vector4(1, 0.27, 15, 0.31),
  Vector4(-89, -0.06, 18, 0.39), Vector4(70, -0.04, 23, 0.40),
  Vector4(-28, 0.01, 23, 0.36), Vector4(113, 0.04, 17, 0.42),
  Vector4(-111, 0.06, 28, 0.45), Vector4(29, 0.09, 14, 0.38),
  Vector4(87, 0.11, 30, 0.39), Vector4(-74, 0.145, 28, 0.41),
  Vector4(-8, 0.19, 17, 0.31), Vector4(-93, 0.22, 20, 0.32),
  Vector4(65, 0.212, 31, 0.36), Vector4(-82, 0.29, 21, 0.28),
  Vector4(-50, 0.088, 31, 0.43), Vector4(19, 0.216, 24, 0.35),
  Vector4(-116, 0.25, 24, 0.32), Vector4(99, 0.286, 21, 0.29),
]

static var _currents: MultiMesh
static var _idle: MultiMesh
static var _burst: MultiMesh
var foam: MultiMeshInstance2D
var bubbles := ShaderMaterial.new()

var flow_clock := 0.0
var speed := 1.0
var clearing := false
var wake := ShaderMaterial.new()
var pop := ShaderMaterial.new()
var froth := ShaderMaterial.new()
var plume: MultiMeshInstance2D
var edge: ColorRect
var trail: ColorRect
var wash: ColorRect
var overflow: MultiMeshInstance2D
var surge_fx: ShaderMaterial
var _last_drain := -1.0

# All copies share immutable geometry. Only six quads draw at rest.
# Both the portrait and the whole-card groups are hidden outside a burst.
static func _make_streams(vents: Array, group_size: int, bounds := Rect2(0, 0, 250, 190)) -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_custom_data = true
  mesh.mesh = QuadMesh.new()
  mesh.instance_count = vents.size() * group_size
  mesh.custom_aabb = AABB(Vector3(bounds.position.x, bounds.position.y, 0), Vector3(bounds.size.x, bounds.size.y, 1))
  for i in vents.size():
    var vent: Vector4 = vents[i]
    for j in group_size:
      var index := i * group_size + j
      mesh.set_instance_transform_2d(index, Transform2D.IDENTITY)
      mesh.set_instance_custom_data(index, Color(vent.x, vent.y, vent.z, vent.w))
  return mesh

func _add_layer(fx: ShaderMaterial) -> ColorRect:
  var layer := ColorRect.new()
  layer.position = edge.position
  layer.size = edge.size
  layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
  layer.material = fx
  layer.hide()
  add_child(layer)
  return layer

func bind(target: TextureRect) -> void:
  setup(target, "toxic", Liquid, Rim)
  if show_frame:
    edge = get_child(0)
    var sheet := ShaderMaterial.new()
    sheet.shader = Wash
    sheet.set_shader_parameter("frame_only", not surface)
    wash = _add_layer(sheet)
    wake.shader = Wake
    trail = _add_layer(wake)
    if not _currents:
      _currents = _make_streams(CURRENTS, 4, Rect2(-252, -260, 504, 504))
    overflow = MultiMeshInstance2D.new()
    overflow.multimesh = _currents
    surge_fx = ShaderMaterial.new()
    surge_fx.shader = Overflow
    surge_fx.set_shader_parameter("frame_only", not surface)
    overflow.material = surge_fx
    overflow.hide()
    add_child(overflow)
  if not surface:
    return
  if not _idle:
    _idle = _make_streams(VENTS.slice(0, 6), 1)
    _burst = _make_streams(VENTS, 4)
  foam = MultiMeshInstance2D.new()
  foam.multimesh = _idle
  bubbles.shader = Bubbles
  foam.material = bubbles
  surface.add_child(foam)
  froth.shader = Froth
  froth.set_shader_parameter("last_start", STOP_EMITTING / DURATION)
  plume = MultiMeshInstance2D.new()
  plume.multimesh = _burst
  plume.material = froth
  plume.hide()
  foam.add_child(plume)
  pop.shader = Pop

# Both the game overlay and single-card preview drive the same visual clock.
# Only the host moves or frees the card. Never delay its normal exhaust.
func present(clock: float, delta: float, boil_age: float, play_age: float, enabled: bool) -> void:
  var was_clearing := clearing
  clearing = play_age >= 0.0
  var boiling := enabled and not clearing and boil_age < DURATION
  var heat := 0.0
  if boiling:
    heat = (0.72 + 0.28 * smoothstep(0.0, PEAK, boil_age)) * (1.0 - smoothstep(0.39, DURATION, boil_age))
  var drain := clampf(play_age / CLEAR_TIME, 0.0, 1.0)
  if foam:
    if was_clearing != clearing:
      portrait_fx.shader = Drain if clearing else Liquid
      foam.material = pop if clearing else bubbles
      _last_surge = -1.0
    foam.visible = enabled and play_age < 0.17
    plume.visible = boiling
    if boiling:
      froth.set_shader_parameter("progress", boil_age / DURATION)
    if clearing:
      portrait_fx.set_shader_parameter("drain", drain)
      pop.set_shader_parameter("released_at", clock - play_age)
      pop.set_shader_parameter("age", play_age)
    else:
      bubbles.set_shader_parameter("phase", clock)
  update_layers(clock, heat, enabled)
  # Integrate the rate so the fluid keeps going forward as the rim slows.
  speed = 1.0 + 8.0 * heat
  flow_clock += delta * speed
  if not show_frame:
    return
  # Keep both turn-end layers separate from the manual-play trail.
  wash.visible = boiling and boil_age < WASH_TIME
  if wash.visible:
    wash.material.set_shader_parameter("age", boil_age)
  overflow.visible = boiling and boil_age < OVERFLOW_TIME
  if overflow.visible:
    surge_fx.set_shader_parameter("age", boil_age)
  if not enabled:
    return
  rim.set_shader_parameter("phase", flow_clock)
  trail.visible = boiling or (clearing and drain < 1.0)
  if trail.visible:
    wake.set_shader_parameter("phase", flow_clock)
    wake.set_shader_parameter("heat", heat)
  # Idle cards keep the same tint. Avoid two canvas invalidations per
  # card per frame, but restore both values when a card returns to hand.
  if drain != _last_drain:
    _last_drain = drain
    wake.set_shader_parameter("drain", drain)
    edge.modulate.a = 1.0 - smoothstep(0.0, 0.51, drain)
    modulate.a = 1.0 - smoothstep(0.59, 0.98, drain)
