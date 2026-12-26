extends Node2D

const PortraitShader := preload("res://Sts2DynamicCards/slimed/slimed_portrait.gdshader")
const GelShader := preload("res://Sts2DynamicCards/slimed/slimed_gel.gdshader")
# Distances are in unscaled card coordinates, including the bottom of the film.
const REST := Vector2(0, 217)
const MAX_PULL := Vector2(132, 127) / 1.7
const MAX_RETURN := Vector2(MAX_PULL.x, 10.0)
const RELEASE_TIME := 0.44
# In v0.115.0 a played Slimed enters the exhaust viewport after ~0.26 s.
const PLAY_SNAP_TIME := 0.24
# Measure from the bottom of the card to the hand, in unscaled card units.
const TEAR_LENGTH := 180.0
const TEAR_RANGE := 80.0
static var _artwork: Texture2D

var surface: TextureRect
var show_frame := true
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var flow := ShaderMaterial.new()
var gel := ShaderMaterial.new()
var _uniforms_ready := false
var _last_skin_lag := Vector2.ZERO
var _last_tip_lag := Vector2.ZERO
var _last_stretch := -1.0
var _last_lift := -1.0
var _last_recoil := -1.0
var _last_snap := -2.0
var drag_origin := Transform2D.IDENTITY
var hand_viewport_id := 0
var hand_x := 0.0
var hand_release_age := -1.0
var tear_age := -1.0
var released_from := Vector2.ZERO
var foot := REST

# At the rim the gel follows the card quickly. A heavier tip follows that
# layer, so reversing direction bends the stem before the bulb swings back.
var last_card := Vector2.ZERO
var skin := Vector2.ZERO
var skin_velocity := Vector2.ZERO
var tip := Vector2.ZERO
var tip_velocity := Vector2.ZERO
var skin_lag := Vector2.ZERO
var tip_lag := Vector2.ZERO

static func return_factor(age: float, snapped: bool) -> float:
  var t := maxf(0.0, age - (RELEASE_TIME if snapped else 0.0))
  if t >= 1.25:
    return 0.0
  if t <= 0.39:
    return 1.0 - smoothstep(0.0, 0.39, t)
  return -sin((t - 0.39) * 17.0) * 0.17 * exp(-8.0 * (t - 0.39))

func begin_drag() -> void:
  # The game has already enlarged the hovered card. Pin below its original
  # slot, in viewport coordinates, before it starts following the pointer.
  var canvas := get_global_transform_with_canvas()
  drag_origin = canvas.affine_inverse()
  hand_viewport_id = get_viewport().get_instance_id()
  hand_x = (canvas * REST).x / get_viewport_rect().size.x
  hand_release_age = -1.0
  tear_age = -1.0
  set_notify_transform(true)
  track(Vector2.ZERO, 0.0)

func release(played: bool, was_dragging: bool) -> void:
  hand_release_age = 0.0
  if not was_dragging:
    # Auto-play has no pickup point, even after cancelling a manual play.
    _unpin()
    tear_age = -1.0
  if played and tear_age < 0.0:
    tear_age = 0.0
  # A long drag may span the whole screen. Return only the visible stretch,
  # keeping both springs' velocities and their offsets relative to the card.
  var pull := last_card.clamp(-MAX_PULL, MAX_RETURN)
  if played:
    pull.y = -MAX_PULL.y
  skin += pull - last_card
  tip += pull - last_card
  last_card = pull
  released_from = pull

func track(card: Vector2, delta: float) -> void:
  if card == last_card and tip == card and skin == card \
      and tip_velocity == Vector2.ZERO and skin_velocity == Vector2.ZERO:
    return
  if delta <= 0.0 or delta > 0.4:
    skin = card
    tip = card
    skin_velocity = Vector2.ZERO
    tip_velocity = Vector2.ZERO
  else:
    # Integrate along the actual drag path, including motion while held.
    var steps := ceili(180.0 * delta)
    var dt := delta / steps
    for i in steps:
      var anchor := last_card.lerp(card, (i + 1.0) / steps)
      skin_velocity += ((anchor - skin) * 576.0 - skin_velocity * 25.0) * dt
      skin += skin_velocity * dt
      tip_velocity += ((skin - tip) * 196.0 - tip_velocity * 10.5) * dt
      tip += tip_velocity * dt
  last_card = card
  skin_lag = _limit(skin - card, Vector2(16, 13))
  tip_lag = _limit(tip - card, Vector2(39, 25))

func _limit(lag: Vector2, extent: Vector2) -> Vector2:
  return extent * Vector2(tanh(lag.x / extent.x), tanh(lag.y / extent.y))

func bind(portrait: TextureRect) -> void:
  surface = portrait
  if surface:
    original = portrait.texture
    original_material = portrait.material
    if _artwork == null:
      _artwork = load("res://images/packed/card_portraits/status/slimed.png")
    artwork = _artwork
  flow.shader = PortraitShader
  gel.shader = GelShader
  material = gel
  _place_pool(REST, 0.0, 0.0)

func _draw() -> void:
  # Cover the card and the path to the hand without shading the whole screen
  # or clipping a long diagonal strand at the old preview rectangle.
  if foot.is_equal_approx(REST):
    draw_colored_polygon(PackedVector2Array([
      Vector2(-256, -232), Vector2(256, -232), Vector2(256, 288), Vector2(-256, 288)
    ]), Color.WHITE)
    return
  var hull := Geometry2D.convex_hull(PackedVector2Array([
    Vector2(-256, -232), Vector2(256, -232), Vector2(256, 320), Vector2(-256, 320),
    foot + Vector2(-120, -40), foot + Vector2(120, -40),
    foot + Vector2(-120, 72), foot + Vector2(120, 72)
  ]))
  hull.resize(hull.size() - 1)
  draw_colored_polygon(hull, Color.WHITE)

func _place_pool(point: Vector2, angle: float, strength: float) -> void:
  if not point.is_equal_approx(foot):
    foot = point
    queue_redraw()
  gel.set_shader_parameter("foot", foot)
  gel.set_shader_parameter("angle", angle)
  gel.set_shader_parameter("tether", strength)

func _unpin() -> void:
  set_notify_transform(false)
  hand_viewport_id = 0
  _place_pool(REST, 0.0, 0.0)

func _notification(what: int) -> void:
  # Play-queue tweens can move and scale the card after _process. Reproject
  # only the attachment before rendering, without advancing either spring.
  if what == NOTIFICATION_TRANSFORM_CHANGED and hand_viewport_id and is_inside_tree():
    _pin_to_hand(get_global_transform_with_canvas())

func _pin_to_hand(canvas: Transform2D) -> void:
  # Never mistake the bottom of a card-sized exhaust texture for the hand.
  if get_viewport().get_instance_id() != hand_viewport_id:
    _unpin()
    return
  var size := get_viewport_rect().size
  var bottom := Vector2(hand_x * size.x, size.y - 3.0)
  var height := bottom.y - (canvas * REST).y
  if height <= 0.0 or is_zero_approx(canvas.determinant()):
    _place_pool(REST, 0.0, 0.0)
    return
  var point := canvas.affine_inverse() * bottom
  # A quick flick may cross the entire break zone in a single frame.
  # Only advance the tear, even when the player reverses direction.
  var excess := point.distance_to(REST) - TEAR_LENGTH
  if excess >= 0.0 and (hand_release_age < 0.0 or tear_age >= 0.0):
    tear_age = maxf(tear_age, RELEASE_TIME * minf(excess / TEAR_RANGE, 1.0))
  if tear_age >= RELEASE_TIME:
    _unpin()
    return
  var strength := 1.0 - smoothstep(0.23, RELEASE_TIME, maxf(tear_age, hand_release_age))
  _place_pool(point, canvas.get_rotation(), strength * smoothstep(0.0, 28.0, height))

func pose_in_hand(clock: float, delta: float, age: float, dragging: bool, snapped: bool) -> void:
  var offset := released_from * return_factor(age, snapped)
  # Releasing the strands must never end the drag or reset the free drops.
  if dragging:
    offset = (drag_origin * get_global_transform_with_canvas()).origin
  if tear_age >= 0.0:
    tear_age += delta * (RELEASE_TIME / PLAY_SNAP_TIME)
  if hand_viewport_id:
    if not dragging:
      hand_release_age = age
    if maxf(hand_release_age, tear_age) < RELEASE_TIME:
      _pin_to_hand(get_global_transform_with_canvas())
    else:
      _unpin()
  _animate(clock, delta, offset, tear_age, tear_age >= 0.0, true)

func pose(clock: float, delta: float, offset: Vector2, angle: float, age: float, snapped: bool, enabled: bool) -> void:
  # The standalone preview has a stationary surface beneath the centred card.
  _place_pool((REST - offset).rotated(-angle), angle, 1.0)
  _animate(clock, delta, offset, age, snapped, enabled)

func _animate(clock: float, delta: float, offset: Vector2, age: float, snapped: bool, enabled: bool) -> void:
  track(offset, delta)
  var lift := clampf(-offset.y / MAX_PULL.y, 0.0, 1.0)
  visible = enabled and show_frame
  if surface and (surface.material == flow) != enabled:
    surface.texture = artwork if enabled else original
    surface.material = flow if enabled else original_material
  if not enabled:
    return
  var elapsed := maxf(age, 0.0)
  var wobble := sin(18.0 * elapsed) * exp(-4.0 * elapsed) if snapped else 0.0
  var stretch := lift + 0.38 * wobble
  var snap_val := elapsed if snapped else -1.0
  flow.set_shader_parameter("phase", clock)
  gel.set_shader_parameter("phase", clock)
  if not _uniforms_ready or skin_lag != _last_skin_lag:
    _last_skin_lag = skin_lag
    flow.set_shader_parameter("skin_lag", skin_lag)
    gel.set_shader_parameter("skin_lag", skin_lag)
  if not _uniforms_ready or tip_lag != _last_tip_lag:
    _last_tip_lag = tip_lag
    flow.set_shader_parameter("tip_lag", tip_lag)
    gel.set_shader_parameter("tip_lag", tip_lag)
  if not _uniforms_ready or stretch != _last_stretch:
    _last_stretch = stretch
    flow.set_shader_parameter("stretch", stretch)
  if not _uniforms_ready or lift != _last_lift:
    _last_lift = lift
    gel.set_shader_parameter("lift", lift)
  if not _uniforms_ready or wobble != _last_recoil:
    _last_recoil = wobble
    gel.set_shader_parameter("recoil", wobble)
  if not _uniforms_ready or snap_val != _last_snap:
    _last_snap = snap_val
    gel.set_shader_parameter("snap", snap_val)
  _uniforms_ready = true
