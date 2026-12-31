extends Node2D

const Worm := preload("res://Sts2DynamicCardsCode/frantic_escape/sandworm.gd")
const Runnel := preload("res://Sts2DynamicCards/frantic_escape/pit.gdshader")
const LipShader := preload("res://Sts2DynamicCards/frantic_escape/burrow_lip.gdshader")
const StreamsShader := preload("res://Sts2DynamicCards/frantic_escape/burrow_streams.gdshader")
const SAND := Color("ffbb42")
const STREAMS := [-108.0, -70.0, -24.0, 34.0, 87.0, 114.0]
const LIGHT := Color("ffe29a")
const MOUTH_SCALE := Vector2(0.87, 0.89)
const LIP_COUNT := 185
const STREAM_COUNT := 540
const BOUNDS := AABB(Vector3(-400.0, -700.0, -1.0), Vector3(800.0, 900.0, 2.0))

static var shared_lip: MultiMesh
static var shared_streams: MultiMesh

var worm: Worm
var bed := ShaderMaterial.new()
var lip_fx := ShaderMaterial.new()
var streams_fx := ShaderMaterial.new()
var foreground: Node2D
var streams: MultiMeshInstance2D
var lip_grains: MultiMeshInstance2D
var phase := 0.0
var strength := 0.0
var snap := 0.0
var collapse := 0.0
var radius := Vector2.ZERO
var bottom := Vector2.ZERO
var reach := 0.0
var elapsed := 1.0
var _had_front_limbs := false

static func make_lip() -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_colors = true
  mesh.use_custom_data = true
  var quad := QuadMesh.new()
  quad.size = Vector2(2.0, 2.0)
  mesh.mesh = quad
  mesh.instance_count = LIP_COUNT
  mesh.custom_aabb = BOUNDS
  for i in LIP_COUNT:
    var seed := i * 2.39996
    mesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
    mesh.set_instance_custom_data(i, Color(seed, fposmod(i * 0.371, 1.0), 0.8 + 0.5 * sin(seed), 0.0))
    mesh.set_instance_color(i, LIGHT if i % 4 == 1 else SAND)
  return mesh

static func make_streams() -> MultiMesh:
  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  mesh.use_colors = true
  mesh.use_custom_data = true
  var quad := QuadMesh.new()
  quad.size = Vector2(1.0, 1.0)
  mesh.mesh = quad
  mesh.instance_count = STREAM_COUNT
  mesh.custom_aabb = BOUNDS
  for i in STREAM_COUNT:
    var seed := 2.39996 * i
    var lane := i % 6
    mesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
    mesh.set_instance_custom_data(i, Color(seed, fposmod(i * 0.1727, 1.0), STREAMS[lane], float(lane)))
    mesh.set_instance_color(i, LIGHT if i % 4 == 1 else SAND)
  return mesh

func bind(model: Worm, parent: CanvasItem) -> void:
  worm = model
  texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
  bed.shader = Runnel
  var area := ColorRect.new()
  area.size = Vector2(500, 170)
  area.position = -area.size * 0.5
  area.mouse_filter = Control.MOUSE_FILTER_IGNORE
  area.material = bed
  area.show_behind_parent = true
  add_child(area)
  if not shared_streams:
    shared_streams = make_streams()
  streams_fx.shader = StreamsShader
  streams = MultiMeshInstance2D.new()
  streams.multimesh = shared_streams
  streams.material = streams_fx
  add_child(streams)
  # The mouth sits below the card. Only the near lip, grains and the very
  # tips of the limbs cross its bottom edge as the card is pulled free.
  foreground = Node2D.new()
  parent.add_child(foreground)
  foreground.draw.connect(draw_lip)
  foreground.texture_filter = texture_filter
  if not shared_lip:
    shared_lip = make_lip()
  lip_fx.shader = LipShader
  lip_grains = MultiMeshInstance2D.new()
  lip_grains.multimesh = shared_lip
  lip_grains.material = lip_fx
  foreground.add_child(lip_grains)

func pose(time: float, height: float, age: float, edge: Vector2, enabled: bool) -> void:
  phase = time
  elapsed = age
  bottom = edge
  var played := age < 1.0
  snap = smoothstep(0.04, 0.16, age) if played else 0.0
  collapse = smoothstep(0.04, 0.44, age) if played else 0.0
  strength = smoothstep(0, 0.32, height) * smoothstep(-6, 19, -bottom.y)
  if played:
    strength *= 1 - smoothstep(0.18, 0.46, age)
  reach = smoothstep(0.16, 0.72, height)
  if played:
    reach *= 1 - smoothstep(0, 0.23, age)
  visible = enabled and strength > 0.001
  foreground.visible = visible
  if not visible:
    return
  foreground.global_transform = global_transform
  # The bite flattens the entire opening before the sand caves in.
  # The lip, teeth, dark hollow and sand rim all share one ellipse.
  radius = Vector2(126 - 11*height, 28 + 7*height)
  radius *= Vector2(1 - 0.12*snap, 1 - 0.66*snap) * (1 - 0.84*collapse)
  bed.set_shader_parameter("phase", time)
  bed.set_shader_parameter("strength", strength)
  bed.set_shader_parameter("collapse", collapse)
  bed.set_shader_parameter("radius", radius)
  streams_fx.set_shader_parameter("phase", time)
  streams_fx.set_shader_parameter("strength", strength)
  streams_fx.set_shader_parameter("elapsed", age)
  streams_fx.set_shader_parameter("bottom", bottom)
  lip_fx.set_shader_parameter("phase", time)
  lip_fx.set_shader_parameter("strength", strength)
  lip_fx.set_shader_parameter("radius", radius)
  queue_redraw()
  var need_limbs := reach > 0.001
  if need_limbs or _had_front_limbs:
    foreground.queue_redraw()
    _had_front_limbs = need_limbs

func _draw() -> void:
  worm.draw(self, radius * MOUTH_SCALE, phase, 1, 0.37 + 0.63*snap, strength, true)
  if worm.forearm and reach > 0.001:
    for side: float in [-1.0, 1.0]:
      grasp(self, side, true)

# Two-link reach in the plane of the hole. Elbows fold outwards when the
# card returns, instead of stretching either piece into a rubber strand.
func grasp(target: Node2D, side: float, rear: bool) -> void:
  var beat := phase * 4.1 + side * 1.6 + (2.8 if rear else 0.0)
  var start := radius * Vector2(side * (0.42 if rear else 0.74), -0.46 if rear else 0.44)
  var hold := smoothstep(0.07 if side < 0 else 0.19, 0.96, reach)
  var goal := bottom + Vector2(side * (46 if rear else 107) + 7*sin(beat), -7 + 4*cos(beat))
  var rest := start + Vector2(side * (-6 + 8*cos(beat)), -24 + 7*sin(beat))
  var segment := (49.0 if rear else 64.0) * (0.60 + 0.40 * hold)
  var span := (rest.lerp(goal, hold) - start).limit_length(1.97 * segment)
  var height := sqrt(maxf(0, segment*segment - 0.25*span.length_squared()))
  var hinge := start + span * 0.5 - side * span.orthogonal().normalized() * height
  var fade := strength * smoothstep(0.08, 0.56, reach)
  worm.limb(target, worm.forearm, start, hinge, Vector2(12,14), Vector2(62,245), fade, side)
  worm.limb(target, worm.finger, hinge, start + span, Vector2(19,94), Vector2(185,6), fade, side)

func draw_lip() -> void:
  if worm.forearm and reach > 0.001:
    for side: float in [-1.0, 1.0]:
      grasp(foreground, side, false)
