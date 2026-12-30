extends Node2D

# Per-card motion, shared meshes and materials. No game timer or random calls.
const Split := preload("split.gd")
const Spray := preload("spray.gd")
const Beads := preload("res://Sts2DynamicCards/wound/drips.gdshader")
# Starting point on the bevel, radius and maximum hanging length.
const RUNS := [
  Color(-146,-152,5.6,51), Color(-137,-147,3.,31),
  Color(146,9,6.1,47), Color(135,7,3.9,32),
  Color(-145,-66,4.7,65), Color(146,73,4.6,53),
  Color(-146,57,3.7,38), Color(-99,-208,3.4,17),
  Color(-114,201,5.1,25), Color(-98,201,3.2,15),
  Color(-22,201,4.4,18), Color(91,201,6.3,28),
  Color(115,201,3.1,14), Color(144,157,4.5,32)
]
const Art := preload("res://Sts2DynamicCards/wound/portrait.gdshader")
const Edge := preload("res://Sts2DynamicCards/wound/edge.gdshader")
const START := Vector2(-149, -165.6)
const END := Vector2(149, 6.6)
const HEAL_TIME := .145
const REST := 1.0
static var _texture: Texture2D
static var _paint: ShaderMaterial
static var _edge: ShaderMaterial
static var _strips: ArrayMesh
static var _beads: MultiMesh
static var _liquid: ShaderMaterial

var show_frame := true
var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var rim: MeshInstance2D
var drips: MultiMeshInstance2D
var sheet: Split
var spray: Spray
var tether := Vector4.ZERO
var stage := 1
var lift := Vector4.ZERO
var _initial_depth := 0.0
var _closing_pose := Vector4.ZERO
var _body: Control
var hurt_by_touch := false
var _contact_x := 0.0
var _held_tip := Vector2.ZERO
var _phase := (hash(get_instance_id()) & 255) / 41.0
var cut_age := REST
var hurt_age := REST
var scar := 0.0
var healing := false
var touching := false
var swing := Vector2.ZERO
var strain := 0.0
var _speed := Vector2.ZERO
var _velocity := Vector2.ZERO
var _last_pin := Vector2.ZERO
var _last_clock := -1.0

static func _make_strips() -> ArrayMesh:
  var vertices := PackedVector2Array()
  var indices := PackedInt32Array()
  for rect: Rect2 in [Rect2(-186,-239,96,393), Rect2(90,-239,96,393),
      Rect2(-90,-239,180,66), Rect2(-186,154,372,86)]:
    var i := vertices.size()
    vertices.append_array(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
      rect.end, Vector2(rect.position.x, rect.end.y)]))
    indices.append_array(PackedInt32Array([i,i+1,i+2, i,i+2,i+3]))
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = vertices
  data[Mesh.ARRAY_INDEX] = indices
  var mesh := ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
  return mesh

func bind(target: TextureRect) -> void:
  surface = target
  if surface:
    original = surface.texture
    original_material = surface.material
    if _texture == null:
      _texture = load("res://images/packed/card_portraits/status/wound.png")
      _paint = ShaderMaterial.new()
      _paint.shader = Art
    artwork = _texture
    surface.texture = artwork
    surface.material = _paint
  if show_frame:
    if _strips == null:
      _strips = _make_strips()
      _edge = ShaderMaterial.new()
      _edge.shader = Edge
    rim = MeshInstance2D.new()
    rim.mesh = _strips
    rim.material = _edge
    rim.set_instance_shader_parameter("frame_only", not surface)
    rim.tree_entered.connect(_place_rim)
    add_child(rim)
    if not _beads:
      _liquid = ShaderMaterial.new()
      _liquid.shader = Beads
      _beads = MultiMesh.new()
      _beads.transform_format = MultiMesh.TRANSFORM_2D
      _beads.use_custom_data = true
      _beads.mesh = QuadMesh.new()
      _beads.mesh.size = Vector2(2.,2.)
      _beads.instance_count = RUNS.size()
      _beads.custom_aabb = AABB(Vector3(-187,-233,-1), Vector3(374,492,2))
      for i in RUNS.size():
        _beads.set_instance_transform_2d(i,Transform2D.IDENTITY)
        _beads.set_instance_custom_data(i,RUNS[i])
    drips = MultiMeshInstance2D.new()
    drips.multimesh = _beads
    drips.material = _liquid
    rim.add_child(drips)

# Draw above the cut end of this title banner, in the same z plane as
# the card. A higher z_index would show through the next card in a fan.
# Reapply when a hand card is reparented for exhaust or selection.
func _place_rim() -> void:
  _body = find_parent("CardContainer") as Control
  if not _body or not _body.get_parent() is Control:
    return
  var vfx := _body.get_node_or_null("%CardVfxContainer") as Control
  if vfx and vfx.get_parent() == _body:
    RenderingServer.canvas_item_set_parent(rim.get_canvas_item(), vfx.get_canvas_item())

func restore(draws: int) -> void:
  stage = clampi(draws, 1, 3)
  _initial_depth = .5 * (stage - 1)
  cut_age = REST
  hurt_age = REST
  healing = false
  scar = 0.0
  touching = false
  hurt_by_touch = false
  _contact_x = 0.0
  tether = Vector4.ZERO
  lift = Vector4.ZERO
  _last_clock = -1.0
  _reset_motion()

func cut(draws: int) -> void:
  var last := stage
  restore(draws)
  # Repeated draws at the cap can tear further without resetting to stage 2.
  _initial_depth = clampf(.5 * (last - 1), maxf(.0, _initial_depth - .5), _initial_depth)
  cut_age = 0.0

func hurt() -> void:
  if not healing:
    hurt_by_touch = false
    _contact_x = 0.0
    tether = Vector4.ZERO
    hurt_age = 0.0

func heal() -> void:
  _closing_pose = lift
  healing = true
  hurt_age = REST
  cut_age = REST
  _reset_motion()

func _reset_motion() -> void:
  _velocity = Vector2.ZERO
  _speed = Vector2.ZERO
  swing = Vector2.ZERO
  strain = 0.0

func _touch(local: Vector2) -> void:
  var nearest := Geometry2D.get_closest_point_to_segment(local, START, END)
  var distance := local.distance_to(nearest)
  # The upper lip rises at the far end. The gap between the two faces
  # remains sensitive even after the top half has swung away.
  if local.y < nearest.y and lift.z > 0.:
    var pivot := Vector2(-116.,-146.55)
    var origin := pivot + Vector2(lift.x,.578*lift.x-lift.y)
    var upper_start := origin + (START-pivot).rotated(-lift.z)
    var upper_end := origin + (END-pivot).rotated(-lift.z)
    var upper := Geometry2D.get_closest_point_to_segment(local,upper_start,upper_end)
    distance = minf(distance,local.distance_to(upper))
    if local.y >= upper.y and local.x <= upper_end.x and local.x >= START.x:
      distance = 0.
  if distance > 16.0:
    touching = false
  elif not touching and distance < 8.0 + stage:
    touching = true
    # A pointer resting on the slit must not replace the stronger damage cue.
    if hurt_by_touch or hurt_age > .39:
      hurt()
      hurt_by_touch = true
      _contact_x = nearest.x
      _held_tip = local
      tether = Vector4(nearest.x, nearest.y, local.x, local.y)
  if hurt_by_touch and hurt_age < .43:
    var anchor := Vector2(tether.x,tether.y)
    if hurt_age <= .15:
      _held_tip = anchor + (local-anchor).limit_length(51.0)
    var end := _held_tip.lerp(anchor,smoothstep(.15,.37,hurt_age))
    tether.z = end.x
    tether.w = end.y

func _move(xform: Transform2D, delta: float, resumed: bool) -> void:
  # Track a point on the slit so a rotation about the card centre also tugs
  # the drops. Express acceleration in card units, independent of zoom.
  var pin := xform * Vector2(0,-79.5)
  var step := xform.affine_inverse().basis_xform(pin - _last_pin)
  _last_pin = pin
  if resumed or delta <= 0.0 or delta > .09 or step.length() > 64.0:
    _reset_motion()
    return
  var velocity := step / delta
  var impulse := (velocity - _velocity).limit_length(950.0)
  _velocity = velocity
  strain = maxf(strain * exp(-delta * 9.0), smoothstep(60.0, 610.0, impulse.length()))
  _speed -= impulse * .32
  # Substep the damped spring on slow frames to keep the rebound stable.
  var steps := ceili(delta * 100.0)
  var dt := delta / steps
  for i in steps:
    _speed = (_speed - swing * (470.0 * dt)) * exp(-14.0 * dt)
    swing = (swing + _speed * dt).limit_length(10.0)

# One light nick, a sliding second cut, then a flap hanging from the
# left corner. The lower half stays anchored, so the rules remain legible.
func _separate(progression: float, beat: float, jolt: float) -> Vector4:
  if healing:
    return _closing_pose * (1.0 - smoothstep(0., .84, scar))
  var age := cut_age
  var depth := .5 * (stage - 1)
  var recoil := maxf(0., age - .235)
  var throw := smoothstep(.092, .235, age) * exp(-recoil * 6.7) * cos(recoil * 18.)
  var hit := jolt * smoothstep(.0,.065,hurt_age)
  var pull := hit * (.66 + .0028 * _contact_x if hurt_by_touch else 1.) + strain * .56
  var swell := beat * progression
  var slide := 13.0 * progression + throw * (11.0 + 9.0 * depth) + 3.0 * pull
  var opening := 5.6 * progression + throw * (6.0 + 6.5 * depth) + 3.2 * pull + swell
  var turn := progression * (.034 + .048 * progression) + throw * (.028 + .023 * depth)
  turn += (.029 + .023 * depth) * pull + .009 * swell
  return Vector4(slide + swing.x * .24, maxf(.0,opening), maxf(.0,turn), pull)

func suspend() -> void:
  if rim:
    rim.hide()
  if spray:
    spray.hide()
  if sheet:
    sheet.release()

func _exit_tree() -> void:
  suspend()

static func _send(layer: CanvasItem, pulse: Vector4, motion: Vector4, contact: Vector4) -> void:
  layer.set_instance_shader_parameter("pulse", pulse)
  layer.set_instance_shader_parameter("motion", motion)
  layer.set_instance_shader_parameter("contact", contact)

func present(clock: float, delta: float, enabled: bool, pointer := Vector2.INF) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == _paint) != enabled:
    surface.material = _paint if enabled else original_material
    surface.texture = artwork if enabled else original
  if not enabled:
    suspend()
    return
  var elapsed := maxf(delta, clock - _last_clock) if _last_clock >= 0. else delta
  cut_age = minf(REST, cut_age + elapsed)
  hurt_age = minf(REST, hurt_age + elapsed)
  if healing:
    scar = minf(1.0, scar + elapsed / HEAL_TIME)
  elif not is_zero_approx(global_transform.determinant()):
    _move(global_transform, delta, _last_clock < 0.0 or elapsed > delta + .001)
    _touch(get_local_mouse_position() if not pointer.is_finite() else pointer)
  _last_clock = clock
  var cycle := fposmod(clock + _phase, 1.64 - stage * .12)
  var beat := smoothstep(.0,.11,cycle) * (1.-smoothstep(.11,.24,cycle))
  beat += .6 * smoothstep(.24,.34,cycle) * (1.-smoothstep(.34,.54,cycle))
  var jolt := 1.0 - smoothstep(.055, .39, hurt_age)
  var tremor := Vector2(sin(hurt_age * 47.0) * 8.0, sin(hurt_age * 69.0) * 4.0) * jolt
  var lag := swing + tremor
  var depth := lerpf(_initial_depth, .5 * (stage - 1), smoothstep(.12,.26,cut_age))
  lift = _separate(depth, beat, jolt)
  var pulse := Vector4(depth, beat, maxf(jolt, strain * .76), scar)
  var motion := Vector4(clock, cut_age, lag.x, lag.y)
  var contact := Vector4(_contact_x, hurt_age, float(hurt_by_touch), _phase)
  if surface:
    _send(surface,pulse,motion,contact)
  if rim:
    rim.show()
    _send(rim,pulse,motion,contact)
    _send(drips,pulse,motion,contact)
  if surface and rim and is_instance_valid(_body) and _body.get_parent() is Control and scar < .99 and (
      stage > 1 or cut_age < .94 or hurt_age < .56 or strain > .02):
    if not sheet:
      sheet = Split.new(_body)
      add_child(sheet)
    sheet.pose(pulse, motion, lift, contact)
  elif sheet:
    sheet.release()
  if not healing and (cut_age < .9 or hurt_age < .51):
    if not spray:
      spray = Spray.new(not rim, not surface)
      if sheet:
        sheet.add_child(spray)
      elif rim:
        rim.add_child(spray)
      else:
        surface.add_child(spray)
    spray.show()
    _send(spray,pulse,motion,contact)
    spray.set_instance_shader_parameter("tether",tether)
  elif spray:
    spray.hide()
