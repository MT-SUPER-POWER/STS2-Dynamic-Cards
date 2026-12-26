extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Liquid := preload("res://Sts2DynamicCards/toxic/liquid.gdshader")
const Bubbles := preload("res://Sts2DynamicCards/toxic/bubbles.gdshader")
const Rim := preload("res://Sts2DynamicCards/toxic/rim.gdshader")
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

static var _streams: MultiMesh
var foam: MultiMeshInstance2D
var bubbles := ShaderMaterial.new()

func bind(target: TextureRect) -> void:
  setup(target, "toxic", Liquid, Rim)
  if not surface:
    return
  # One immutable mesh for all copies. In bubbles.gdshader the first six
  # instances drift continuously, then each vent feeds a cluster of four.
  if not _streams:
    _streams = MultiMesh.new()
    _streams.transform_format = MultiMesh.TRANSFORM_2D
    _streams.use_custom_data = true
    _streams.mesh = QuadMesh.new()
    _streams.instance_count = VENTS.size() * 4 + 6
    _streams.custom_aabb = AABB(Vector3.ZERO, Vector3(250, 190, 1))
    for i in _streams.instance_count:
      var vent: Vector4 = VENTS[i if i < 6 else floori((i - 6) / 4.0)]
      _streams.set_instance_transform_2d(i, Transform2D.IDENTITY)
      _streams.set_instance_custom_data(i, Color(vent.x, vent.y, vent.z, vent.w))
  foam = MultiMeshInstance2D.new()
  foam.multimesh = _streams
  bubbles.shader = Bubbles
  foam.material = bubbles
  surface.add_child(foam)

func pose(clock: float, age: float, enabled: bool) -> void:
  # Prime the first wave immediately and keep boiling through the 250 ms
  # lift and the short damage pause. Never hold the game card on screen.
  var elapsed := minf(age, DURATION)
  var heat := (0.72 + 0.28 * smoothstep(0.0, PEAK, elapsed)) * (1.0 - smoothstep(0.39, DURATION, elapsed))
  update_layers(clock, heat, enabled)
  if foam:
    foam.visible = enabled
    bubbles.set_shader_parameter("phase", clock)
    bubbles.set_shader_parameter("elapsed", elapsed)
    bubbles.set_shader_parameter("surge", heat)
  if enabled and show_frame:
    rim.set_shader_parameter("elapsed", elapsed)
