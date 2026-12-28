extends Node2D

const Portrait := preload("res://Sts2DynamicCards/regret/portrait.gdshader")
const Rim := preload("res://Sts2DynamicCards/regret/rim.gdshader")
const Shadows := preload("shadows.gd")
const Fragments := preload("fragments.gd")
const PEAK := 0.085
const RELEASE := 0.20
const DURATION := 0.68
const GATHER := 0.22

enum Grip { ANKLE, BIND, TEAR }

static var _artwork: Texture2D
static var _mist: Texture2D

var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var show_frame := true
var portrait_fx: ShaderMaterial
var rim: ShaderMaterial
var shadows := Shadows.new()
var fragments: Fragments
var cards := 0
var grip: Grip:
  get:
    if cards <= 1:
      return Grip.ANKLE
    return Grip.BIND if cards <= 3 else Grip.TEAR
var tension := 0.0
var impact := 0.0
var elapsed := DURATION
var lifting := false
var struck := false
var withdrawal := 0.0
var reach := Vector2.ZERO
var current := 0.0
var swell := 0.0
var resolving: bool:
  get: return lifting or elapsed < DURATION

func bind(target: TextureRect) -> void:
  surface = target
  if surface:
    original = surface.texture
    original_material = surface.material
    if _artwork == null:
      _artwork = load("res://images/packed/card_portraits/curse/regret.png")
    if _mist == null:
      _mist = load("res://images/vfx/noise_cloud_seamless.png")
    artwork = _artwork
    portrait_fx = ShaderMaterial.new()
    portrait_fx.shader = Portrait
    portrait_fx.set_shader_parameter("mist", _mist)
    surface.texture = artwork
    surface.material = portrait_fx
  if show_frame:
    var edge := ColorRect.new()
    edge.size = Vector2(310,432)
    edge.position = -edge.size * 0.5
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rim = ShaderMaterial.new()
    rim.shader = Rim
    edge.material = rim
    add_child(edge)
    add_child(shadows)
    shadows.ink.set_shader_parameter("frame_only", not surface)
  else:
    # Draw behind the stock bevel when just the artwork is enabled.
    surface.add_child(shadows)
    shadows.position = Vector2(125, 168)
    shadows.ink.set_shader_parameter("art_only", true)
  if surface:
    fragments = Fragments.new()
    if show_frame:
      add_child(fragments)
      fragments.top_level = true
    else:
      surface.add_child(fragments)
      fragments.position = shadows.position
      fragments.spray.set_shader_parameter("art_only", true)

func reset() -> void:
  if fragments:
    fragments.hide()
  struck = false
  withdrawal = 0.0
  cards = 0
  tension = 0.0
  impact = 0.0
  elapsed = DURATION
  lifting = false
  reach = Vector2.ZERO
  swell = 0.0
  current = 0.0

func _lock_hand(snapshot: int) -> void:
  if snapshot > 0:
    cards = clampi(snapshot, 1, 10)
  # A last-moment discard must not carry the previous grip into the hit.
  tension = pressure_for(cards)
  withdrawal = 0.0
  elapsed = 0.0

func lift(snapshot: int) -> void:
  _lock_hand(snapshot)
  lifting = true
  struck = false

func strike(snapshot: int) -> void:
  _lock_hand(snapshot)
  lifting = false
  struck = true
  if grip == Grip.TEAR and fragments and show_frame:
    # Keep the point of impact as the card starts to rotate toward Discard.
    fragments.global_transform = global_transform

# The mesh's three poses are at 0 (heel), .5 (waist) and 1 (shoulders).
# The live hand drives interpolation, the saved count decides the hit.
static func pressure_for(count: int) -> float:
  if count <= 1:
    return 0.0
  if count <= 3:
    return .38 if count == 2 else .5
  return .84 + .025 * (count - 4)

static func aim_at(point: Vector2) -> Vector2:
  var offset := point / Vector2(150,211)
  var distance := maxf(absf(offset.x), absf(offset.y))
  return offset.limit_length() * (1.0 - smoothstep(1.0, 1.45, distance))

func pose(clock: float, delta: float, count: int, aim: Vector2, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == portrait_fx) != enabled:
    surface.material = portrait_fx if enabled else original_material
    surface.texture = artwork if enabled else original
  # Regret counts itself.
  var held := cards if resolving and cards > 0 else clampi(count, 1, 10)
  var target := pressure_for(held)
  if cards == 0:
    tension = target
  else:
    if held != cards:
      swell = 1.0 if held > cards else -1.0
    var speed := 9.0 if target > tension else 6.5
    tension = lerpf(tension, target, 1.0 - exp(-speed * delta))
    if absf(target - tension) < 0.001:
      tension = target
  cards = held
  elapsed = minf(elapsed + delta, DURATION)
  # The game's damage callback ends the wind-up. If it
  # never arrives (e.g. interrupted combat), let go without a false hit.
  if elapsed >= DURATION:
    lifting = false
  var hold := 1.0 - smoothstep(0.31, DURATION, elapsed)
  var gather := smoothstep(0.0, GATHER, elapsed) * hold if lifting else hold
  impact = smoothstep(0.0, PEAK, elapsed) * hold if struck else 0.0
  # Stay withdrawn throughout the flight, even once the burst has ended.
  withdrawal = clampf((elapsed - PEAK) / (RELEASE - PEAK), 0.0, 1.0) if struck else 0.0
  shadows.visible = enabled and withdrawal < 1.0
  if fragments:
    fragments.visible = enabled and struck and grip == Grip.TEAR and elapsed < Fragments.DURATION
    if fragments.visible:
      fragments.spray.set_shader_parameter("age", elapsed)
  if not enabled:
    return
  reach = reach.lerp(Vector2.ZERO if resolving else aim, 1.0 - exp(-delta * 10.0))
  swell *= exp(-delta * 4.5)
  current += delta * (1.35 + 3.1 * gather)
  var limit := float(grip) * .5
  var pull := lerpf(tension, limit, gather)
  var breath := sin(clock * 2.25) * (1.0 - pull)
  var sink := (2.0 + 4.5 * limit) * gather + 2.2 * pull + breath * 1.35
  # A short rebound as the opposing grips separate.
  var recoil := sin(PI * smoothstep(PEAK, 0.225, elapsed))
  var force := impact * (1.0 - .19 * recoil)
  var tug := Vector2.ZERO
  if grip == Grip.ANKLE:
    tug.x = force
  elif grip == Grip.BIND:
    tug.y = force * (.76 if held == 2 else 1.0)
  var motion := Vector4(current, pull, sink, force if grip == Grip.TEAR else 0.0)
  if surface:
    portrait_fx.set_shader_parameter("motion", motion)
    portrait_fx.set_shader_parameter("tug", tug)
  if rim:
    rim.set_shader_parameter("motion", motion)
  shadows.ink.set_shader_parameter("motion", motion)
  shadows.ink.set_shader_parameter("tug", tug)
  shadows.ink.set_shader_parameter("reach", reach)
  shadows.ink.set_shader_parameter("swell", swell)
  shadows.ink.set_shader_parameter("withdraw", withdrawal)
