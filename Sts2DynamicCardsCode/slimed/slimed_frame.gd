extends Node2D

const PortraitShader := preload("res://Sts2DynamicCards/slimed/slimed_portrait.gdshader")
const GelShader := preload("res://Sts2DynamicCards/slimed/slimed_gel.gdshader")
# Distances are in unscaled card coordinates, including the bottom of the film.
const REST := Vector2(0, 217)
const MAX_PULL := Vector2(132, 127) / 1.7
const MAX_RETURN := Vector2(MAX_PULL.x, 10.0)
var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var flow := ShaderMaterial.new()
var gel := ShaderMaterial.new()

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
  var t := maxf(0.0, age - (0.44 if snapped else 0.0))
  if t >= 1.25:
    return 0.0
  if t <= 0.39:
    return 1.0 - smoothstep(0.0, 0.39, t)
  return -sin((t - 0.39) * 17.0) * 0.17 * exp(-8.0 * (t - 0.39))

func release_offset(played: bool) -> Vector2:
  # A long drag may span the whole screen. Return only the visible stretch,
  # keeping both springs' velocities and their offsets relative to the card.
  var pull := last_card.clamp(-MAX_PULL, MAX_RETURN)
  if played:
    pull.y = -MAX_PULL.y
  skin += pull - last_card
  tip += pull - last_card
  last_card = pull
  return pull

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
  original = portrait.texture
  original_material = portrait.material
  artwork = load("res://images/packed/card_portraits/status/slimed.png")
  flow.shader = PortraitShader
  gel.shader = GelShader
  var sheet := ColorRect.new()
  sheet.position = Vector2(-256, -232)
  sheet.size = Vector2(512, 640)
  sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
  sheet.material = gel
  add_child(sheet)

func pose(clock: float, delta: float, offset: Vector2, angle: float, age: float, snapped: bool, enabled: bool) -> void:
  # Even beyond the sheet's reach, the actual displacement still drives inertia.
  track(offset, delta)
  var pull := offset.clamp(-MAX_PULL, MAX_RETURN)
  var foot := (REST - pull).rotated(-angle)
  var lift := maxf(-pull.y / MAX_PULL.y, 0.0)
  if visible != enabled or (surface.material == flow) != enabled:
    visible = enabled
    surface.texture = artwork if enabled else original
    surface.material = flow if enabled else original_material
  if not enabled:
    return
  var elapsed := maxf(age, 0.0)
  var wobble := sin(18.0 * elapsed) * exp(-4.0 * elapsed) if snapped else 0.0
  for shader in [flow, gel]:
    shader.set_shader_parameter("phase", clock)
    shader.set_shader_parameter("skin_lag", skin_lag)
    shader.set_shader_parameter("tip_lag", tip_lag)
  flow.set_shader_parameter("stretch", lift + 0.38 * wobble)
  gel.set_shader_parameter("foot", foot)
  gel.set_shader_parameter("angle", angle)
  gel.set_shader_parameter("lift", lift)
  gel.set_shader_parameter("recoil", wobble)
  gel.set_shader_parameter("snap", elapsed if snapped else -1.0)
