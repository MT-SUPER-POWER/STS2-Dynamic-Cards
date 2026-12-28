extends Node2D

const SkyShader := preload("res://Sts2DynamicCards/ascenders_bane/sky.gdshader")
const Horizon := preload("res://Sts2DynamicCards/ascenders_bane/horizon.gdshader")
const Wake := preload("wake.gd")
const SETTLE_TIME := 1.2
const SKY_SPEED := 0.72

static var _artwork: Texture2D
static var _smoke: Texture2D

var show_frame := true
var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var portrait_fx: ShaderMaterial
var rim: ShaderMaterial
var wake: Wake
var settling := 0.0

static func aim_at(point: Vector2) -> Vector2:
  var direction := point / Vector2(150, 211)
  var distance := maxf(absf(direction.x), absf(direction.y))
  return direction.limit_length() * (1.0 - smoothstep(1.0, 1.55, distance))

func bind(target: TextureRect) -> void:
  surface = target
  if surface:
    original = surface.texture
    original_material = surface.material
    if _artwork == null:
      _artwork = load("res://images/packed/card_portraits/curse/ascenders_bane.png")
    artwork = _artwork
    portrait_fx = ShaderMaterial.new()
    portrait_fx.shader = SkyShader
    surface.texture = artwork
    surface.material = portrait_fx
  if show_frame:
    if _smoke == null:
      _smoke = load("res://images/vfx/noise_cloud_seamless.png")
    rim = ShaderMaterial.new()
    rim.shader = Horizon
    rim.set_shader_parameter("bounds", Wake.BOUNDS.size)
    rim.set_shader_parameter("phase", 0.0)
    rim.set_shader_parameter("gaze", Vector2.ZERO)
    rim.set_shader_parameter("settling", 0.0)
    rim.set_shader_parameter("frame_only", not surface)
    rim.set_shader_parameter("smoke", _smoke)
    var edge := ColorRect.new()
    edge.position = Wake.BOUNDS.position
    edge.size = Wake.BOUNDS.size
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    edge.material = rim
    add_child(edge)

func pose(clock: float, gaze: Vector2, age: float, enabled: bool) -> void:
  visible = enabled and show_frame
  if surface and (surface.material == portrait_fx) != enabled:
    surface.material = portrait_fx if enabled else original_material
    surface.texture = artwork if enabled else original
  if not enabled:
    return
  if surface:
    portrait_fx.set_shader_parameter("phase", clock * SKY_SPEED)
    portrait_fx.set_shader_parameter("gaze", gaze)
  if show_frame:
    settling = 1.0 - smoothstep(0.0, SETTLE_TIME, age)
    rim.set_shader_parameter("phase", clock)
    rim.set_shader_parameter("gaze", gaze)
    rim.set_shader_parameter("settling", settling)
    rim.set_shader_parameter("wrapping", is_instance_valid(wake))

func begin_exhaust(vfx: Node) -> void:
  if not show_frame or is_instance_valid(wake):
    return
  wake = Wake.new(rim, vfx.get("_anticipationDuration"))
  rim.set_shader_parameter("wrapping", true)
  vfx.add_child(wake)

func cancel_exhaust() -> void:
  if is_instance_valid(wake) and not wake.released:
    wake.hide()
    wake.queue_free()
