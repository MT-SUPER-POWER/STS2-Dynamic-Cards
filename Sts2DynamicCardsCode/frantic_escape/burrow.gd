extends Node2D

const Worm := preload("sandworm.gd")
const FLOOR_MARGIN := 40.
const Runnel := preload("res://Sts2DynamicCards/frantic_escape/pit.gdshader")
const LipShader := preload("res://Sts2DynamicCards/frantic_escape/burrow_lip.gdshader")
const StreamsShader := preload("res://Sts2DynamicCards/frantic_escape/burrow_streams.gdshader")
const SAND := Color("ffbb42")
const STREAMS := [-108.0, -70.0, -24.0, 34.0, 87.0, 114.0]
const LIGHT := Color("ffe29a")
const Rig := preload("maw.gd")
const LIP_COUNT := 185
const STREAM_COUNT := 540
const BOUNDS := AABB(Vector3(-400.0, -700.0, -1.0), Vector3(800.0, 900.0, 2.0))

static var shared_lip: MultiMesh
static var shared_streams: MultiMesh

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
var foot_axis := Vector2.RIGHT
var worm: Worm
var mouth: ShaderMaterial
var centre := Vector2.ZERO
var face_size := Vector2.ZERO
var rear_skin: ShaderMaterial
var front_skin: ShaderMaterial
var rise := 0.0
var descent := 0.0
var _biting := false
var _lift := 0.0
var _exposure := 0.0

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
  bed.shader = Runnel
  var area := ColorRect.new()
  area.size = Vector2(500, 220)
  area.position = Vector2(-250, -135)
  area.mouse_filter = Control.MOUSE_FILTER_IGNORE
  area.material = bed
  area.show_behind_parent = true
  add_child(area)
  rear_skin = Rig.arms(self, worm, false)
  mouth = Rig.open(self, worm)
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
  front_skin = Rig.arms(foreground, worm, true)
  if not shared_lip:
    shared_lip = make_lip()
  lip_fx.shader = LipShader
  lip_grains = MultiMeshInstance2D.new()
  lip_grains.multimesh = shared_lip
  lip_grains.material = lip_fx
  foreground.add_child(lip_grains)

func pose(time: float, height: float, age: float, edge: Vector2, enabled: bool, axis := Vector2.RIGHT) -> void:
  phase = time
  foot_axis = axis
  bottom = edge
  var played := age < 1.0
  # The hand may already be shrinking into the discard pile. Hold its
  # launch height until the head has actually gone under the sand.
  if not played or not _biting:
    _lift = height
    _exposure = smoothstep(0., .32, height) * smoothstep(-6., 19., -bottom.y)
  _biting = played
  snap = smoothstep(.045, .15, age) if played else 0.
  descent = smoothstep(.142, .446, age) if played else 0.
  collapse = smoothstep(.182, .436, age) if played else 0.
  strength = _exposure * (1. - smoothstep(.344, .475, age) if played else 1.)
  reach = smoothstep(.16, .72, _lift)
  if played:
    reach *= 1. - smoothstep(.026, .237, age)
  visible = enabled and worm.lip != null and strength > .001
  foreground.visible = visible
  if not visible:
    return
  foreground.global_transform = global_transform

  # The open throat tips up, the teeth seat and then the entire head
  # dives. Neither the rim nor the ground is scaled down on withdrawal.
  var thrust := smoothstep(.01, .134, age) if played else 0.
  var breath := sin(phase*3.1)*(1.-thrust)
  rise = 7. + 4.*reach + 1.1*breath + 30.*thrust - 98.*descent
  radius = Vector2(126. - 11.*_lift, 28. + 7.*_lift)
  centre = Vector2(clampf(bottom.x*.10,-9.,9.)*reach + 6.*thrust - 8.*descent, 6.-rise)
  face_size = Vector2(radius.x*.94*(1.-.14*snap), 20.+13.*_lift+1.5*breath+8.*thrust)
  pose_surface(bed)
  pose_surface(mouth)
  mouth.set_shader_parameter("snap", snap)
  mouth.set_shader_parameter("size", face_size)
  mouth.set_shader_parameter("centre", centre)
  pose_joints(rear_skin, false)
  pose_joints(front_skin, true)
  streams_fx.set_shader_parameter("phase", time)
  streams_fx.set_shader_parameter("strength", strength)
  streams_fx.set_shader_parameter("elapsed", age)
  streams_fx.set_shader_parameter("bottom", bottom)
  streams_fx.set_shader_parameter("foot_axis", foot_axis)
  streams_fx.set_shader_parameter("rise", -centre.y)
  lip_fx.set_shader_parameter("elapsed", age)
  lip_fx.set_shader_parameter("phase", time)
  lip_fx.set_shader_parameter("strength", strength)
  lip_fx.set_shader_parameter("radius", radius)

func pose_surface(surface: ShaderMaterial) -> void:
  surface.set_shader_parameter("phase", phase)
  surface.set_shader_parameter("strength", strength)
  surface.set_shader_parameter("radius", radius)
  surface.set_shader_parameter("collapse", collapse)

func pose_joints(skin: ShaderMaterial, near: bool) -> void:
  var roots := Vector4.ZERO
  var elbows := Vector4.ZERO
  var wrists := Vector4.ZERO
  for i in 2:
    var side := -1. if i == 0 else 1.
    var beat := phase*4.1 + side*1.6 + (0. if near else 2.8)
    var start := centre + face_size * Vector2(side*(.79 if near else .53), .56 if near else -.77)
    var lead := (side < 0.) == near
    var hold := smoothstep(.06 if lead else .23, .94, reach)
    var target := bottom + foot_axis * side * (110. if near else 50.)
    # Fold out below the neighbouring titles, keeping the tips alive
    # even when the card is well beyond their reach.
    target.y = maxf(target.y, -109. if near else -114.)
    target += Vector2(4.*sin(beat), -11.+4.*cos(beat))
    if near:
      target.y -= 5.*pow(maxf(0.,sin(beat*.58)),4.)
    var rest := start + Vector2(side*(25.+9.*cos(beat)), -18.+6.*sin(beat))
    # A joint folds out, never in towards the throat. Limit each limb
    # independently so a wide drag breaks the far grip first.
    var link := (74. if near else 56.)*(.45+.55*hold)
    var span := (rest.lerp(target, hold)-start).limit_length(1.96*link)
    if span.length_squared() < .01:
      span = Vector2.UP
    var h := sqrt(maxf(0., link*link - .25*span.length_squared()))
    var elbow := start + .5*span - side*span.orthogonal().normalized()*h
    roots[2*i] = start.x
    roots[2*i+1] = start.y
    elbows[2*i] = elbow.x
    elbows[2*i+1] = elbow.y
    wrists[2*i] = start.x + span.x
    wrists[2*i+1] = start.y + span.y
  skin.set_shader_parameter("roots", roots)
  skin.set_shader_parameter("elbows", elbows)
  skin.set_shader_parameter("wrists", wrists)
  skin.set_shader_parameter("strength", strength)
  skin.set_shader_parameter("reach", reach)
