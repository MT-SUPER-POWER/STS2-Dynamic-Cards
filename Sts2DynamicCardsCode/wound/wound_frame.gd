extends Node2D

# The two materials and the three disjoint strips are shared across all views.
# Only the pulse and movement uniforms belong to an individual card.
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

var show_frame := true
var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var rim: MeshInstance2D
var stage := 1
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
  for rect: Rect2 in [Rect2(-174,-210,94,364), Rect2(80,-65,94,219), Rect2(-174,154,348,74)]:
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
    # The left tip crosses the end of the title banner above OverlayContainer.
    rim.z_index = 1
    add_child(rim)

func restore(draws: int) -> void:
  stage = clampi(draws, 1, 3)
  cut_age = REST
  hurt_age = REST
  healing = false
  scar = 0.0
  touching = false
  _last_clock = -1.0
  _reset_motion()

func cut(draws: int) -> void:
  restore(draws)
  cut_age = 0.0

func hurt() -> void:
  if not healing:
    hurt_age = 0.0

func heal() -> void:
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
  if distance > 16.0:
    touching = false
  elif not touching and distance < 8.0 + stage:
    touching = true
    hurt()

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

func present(clock: float, delta: float, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == _paint) != enabled:
    surface.material = _paint if enabled else original_material
    surface.texture = artwork if enabled else original
  if not enabled:
    return
  cut_age = minf(REST, cut_age + delta)
  hurt_age = minf(REST, hurt_age + delta)
  if healing:
    scar = minf(1.0, scar + delta / HEAL_TIME)
  elif not is_zero_approx(global_transform.determinant()):
    _move(global_transform, delta, _last_clock < 0.0 or clock - _last_clock > delta + .001)
    _touch(get_local_mouse_position())
  _last_clock = clock
  var cycle := fposmod(clock, 1.64 - stage * .12)
  var beat := pow(maxf(0.0, 1.0 - absf(cycle - .11) / .11), 2.0)
  beat += .64 * pow(maxf(0.0, 1.0 - absf(cycle - .34) / .13), 2.0)
  var jolt := 1.0 - smoothstep(.025, .34, hurt_age)
  var tremor := Vector2(sin(hurt_age * 47.0) * 8.0, sin(hurt_age * 69.0) * 4.0) * jolt
  var lag := swing + tremor
  var pulse := Vector4((stage - 1) * .5, beat, maxf(jolt, strain * .76), scar)
  var motion := Vector4(clock, cut_age, lag.x, lag.y)
  if surface:
    surface.set_instance_shader_parameter("pulse", pulse)
    surface.set_instance_shader_parameter("motion", motion)
  if rim:
    rim.set_instance_shader_parameter("pulse", pulse)
    rim.set_instance_shader_parameter("motion", motion)
