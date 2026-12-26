extends Node2D

const Portrait := preload("res://Sts2DynamicCards/regret/portrait.gdshader")
const Rim := preload("res://Sts2DynamicCards/regret/rim.gdshader")
const Shadows := preload("shadows.gd")
const PEAK := 0.14
const DURATION := 0.90

var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var show_frame := true
var portrait_fx := ShaderMaterial.new()
var rim: ShaderMaterial
var shadows := Shadows.new()
var cards := 0
var tension := 0.0
var impact := 0.0
var elapsed := DURATION
var resolving: bool:
  get: return elapsed < DURATION

func bind(target: TextureRect) -> void:
  surface = target
  if surface:
    original = surface.texture
    original_material = surface.material
    artwork = load("res://images/packed/card_portraits/curse/regret.png")
    portrait_fx.shader = Portrait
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

func reset() -> void:
  cards = 0
  tension = 0.0
  impact = 0.0
  elapsed = DURATION

func resolve(snapshot: int) -> void:
  if snapshot > 0:
    cards = clampi(snapshot, 1, 10)
  elapsed = 0.0

func pose(clock: float, delta: float, count: int, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == portrait_fx) != enabled:
    surface.material = portrait_fx if enabled else original_material
    surface.texture = artwork if enabled else original
  shadows.visible = enabled
  # Regret counts itself. Let the first few draws have the greatest effect.
  var held := cards if resolving and cards > 0 else clampi(count, 1, 10)
  var target := (held - 1.0) / (held + 2.0)
  if cards == 0:
    tension = target
  else:
    var speed := 9.0 if target > tension else 6.5
    tension = lerpf(tension, target, 1.0 - exp(-speed * delta))
    if absf(target - tension) < 0.001:
      tension = target
  cards = held
  elapsed = minf(elapsed + delta, DURATION)
  impact = smoothstep(0.0, PEAK, elapsed) * (1.0 - smoothstep(0.36, DURATION, elapsed))
  if not enabled:
    return
  var pull := lerpf(tension, 1.0, impact)
  var breath := sin(clock * 2.25) * (1.0 - pull)
  var sink := 8.0 * impact + 2.2 * pull + breath * 1.35
  var motion := Vector3(clock, pull, sink)
  if surface:
    portrait_fx.set_shader_parameter("motion", motion)
  if rim:
    rim.set_shader_parameter("motion", motion)
  shadows.ink.set_shader_parameter("motion", motion)
