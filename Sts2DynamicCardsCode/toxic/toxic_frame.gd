extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Liquid := preload("res://Sts2DynamicCards/toxic/liquid.gdshader")
const Bubbles := preload("res://Sts2DynamicCards/toxic/bubbles.gdshader")
const Rim := preload("res://Sts2DynamicCards/toxic/rim.gdshader")
const Drain := preload("res://Sts2DynamicCards/toxic/drain.gdshader")
const Pop := preload("res://Sts2DynamicCards/toxic/pop.gdshader")
const Wake := preload("res://Sts2DynamicCards/toxic/wake.gdshader")
const Froth := preload("res://Sts2DynamicCards/toxic/froth.gdshader")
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
var _last_drain := -1.0

# All copies share these two immutable meshes. In hand the renderer only
# submits six quads. Four bubbles per vent are drawn only during a burst.
static func _make_streams(vents: int, group_size: int) -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_custom_data = true
  mesh.mesh = QuadMesh.new()
  mesh.instance_count = vents * group_size
  mesh.custom_aabb = AABB(Vector3.ZERO, Vector3(250, 190, 1))
  for i in vents:
    var vent: Vector4 = VENTS[i]
    for j in group_size:
      var index := i * group_size + j
      mesh.set_instance_transform_2d(index, Transform2D.IDENTITY)
      mesh.set_instance_custom_data(index, Color(vent.x, vent.y, vent.z, vent.w))
  return mesh

func bind(target: TextureRect) -> void:
  setup(target, "toxic", Liquid, Rim)
  if show_frame:
    wake.shader = Wake
    edge = get_child(0)
    trail = ColorRect.new()
    trail.position = edge.position
    trail.size = edge.size
    trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    trail.material = wake
    trail.hide()
    add_child(trail)
  if not surface:
    return
  if not _idle:
    _idle = _make_streams(6, 1)
    _burst = _make_streams(VENTS.size(), 4)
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
  if not show_frame or not enabled:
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
