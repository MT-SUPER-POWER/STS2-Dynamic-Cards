extends "res://Sts2DynamicCardsCode/status_frame.gd"

const Boil := preload("res://Sts2DynamicCards/burn/boil.gdshader")
const Flames := preload("res://Sts2DynamicCards/burn/flames.gdshader")
const PEAK := 0.085
const DURATION := 0.94
const GLOW_COLOR := Color(1.0, 0.29, 0.025, 0.57)
const SPARK_C0 := Color("fff8ac")
const SPARK_C1 := Color("ffbd35")
const SPARK_C2 := Color("ff4109")
const SPARK_C3 := Color("ff9022")

static var _smoke_texture: Texture2D

var elapsed := DURATION
var beats := Vector2.ZERO
var _glow_pos := PackedVector2Array()
var _glow_rad := PackedFloat32Array()
var _tri_verts := PackedVector2Array()
var _tri_colors := PackedColorArray()
var _tri_indices := PackedInt32Array()

func bind(target: TextureRect) -> void:
  uses_custom_draw = true
  setup(target, "burn", Boil, Flames)
  if show_frame:
    if _smoke_texture == null:
      _smoke_texture = load("res://images/vfx/noise_cloud_seamless.png")
    rim.set_shader_parameter("smoke", _smoke_texture)

func pose(clock: float, age: float, enabled: bool) -> void:
  elapsed = minf(age, DURATION)
  var flash := smoothstep(0.0, PEAK, elapsed) * (1.0 - smoothstep(PEAK, DURATION, elapsed))
  update_layers(clock, flash, enabled)
  if not enabled:
    return
  beats = Vector2(clock * .51, clock * .56 + .49)
  if surface:
    portrait_fx.set_shader_parameter("beats", beats)
    portrait_fx.set_shader_parameter("wave", smoothstep(0.0, 0.59, elapsed))

func _draw() -> void:
  _glow_pos.clear()
  _glow_rad.clear()
  _tri_verts.clear()
  _tri_colors.clear()
  _tri_indices.clear()

  # Each coal has its own ascent and flicker. No calls to the game's RNG.
  for i in 36:
    var seed := i * 2.39996
    var life := fposmod(time * (0.39 + 0.1 * cos(seed)) + i * 0.618, 1.0)
    var x := 152.0 + sin(seed + life * 7.0) * 11.0 + life * (13.0 + 12.0 * sin(seed * 4.1))
    var pos := Vector2(x if i % 2 else -x, 221.0 - life * 480.0)
    var size := (1.6 + 0.81 * sin(seed * 3.6)) * sin(PI * life) * (1.0 + 0.45 * surge)
    _spark(pos, size, sin(seed + life * 9.0) * 0.61)
  # A few cinders peel away as the two largest blisters subside, then
  # drift across the gold bevel into the rising sparks at the sides.
  for i in (8 if surface else 0):
    var left := i % 2 == 0
    var beat := beats.x if left else beats.y
    var seed := i * 2.4
    var life := fposmod(beat - .78 - floorf(i * .5) * .048, 1.0) * (1.68 + .21 * sin(seed))
    if life >= 1.0:
      continue
    var origin := Vector2(-40,-92) if left else Vector2(-17,-55)
    var reach := (-164.0 if left else 164.0) + 12.0 * sin(seed)
    var pos := origin.lerp(Vector2(reach, -135.0 + 24.0 * cos(seed)), life)
    pos.y -= (13.0 + 9.0 * cos(seed)) * sin(life * PI) + 5.0 * sin(seed + life * 8.0)
    var span := (1.25 + .62 * sin(seed)) * sin(life * PI) * smoothstep(-153.0,-132.0,pos.y)
    _spark(pos, span, (1.0 if left else -1.0) + .41 * cos(seed + life * 6.0))
  if surface and elapsed < DURATION:
    # Fan out from the two largest blisters, fading before reaching the banner.
    for i in 21:
      var u := clampf((elapsed - i % 4 * 0.037) / 0.68, 0.0, 1.0)
      var dir := Vector2.from_angle(-PI * 0.5 + sin(i * 5.13) * 1.35)
      var origin := Vector2(-40,-92) if i % 2 else Vector2(-17,-55)
      var pos := origin + dir * (77.0 + 33.0 * sin(i * 4.6)) * u * (2.0 - u)
      pos.y += u * u * 36.0
      var fade := smoothstep(-151.0,-132.0,pos.y) * (1.0 - smoothstep(-8.0,1.0,pos.y))
      _spark(pos, sin(PI * u) * (2.5 + cos(i * 2.0)) * fade, dir.angle() + PI * 0.5 + u)

  # Pass 1: all spark glows share one light.png draw call.
  for g in _glow_pos.size():
    glow(_glow_pos[g], _glow_rad[g], GLOW_COLOR)
  # Pass 2: all spark diamonds share one untextured triangle draw call.
  if not _tri_indices.is_empty():
    RenderingServer.canvas_item_add_triangle_array(
      get_canvas_item(), _tri_indices, _tri_verts, _tri_colors
    )

func _spark(pos: Vector2, span: float, angle: float) -> void:
  if span < 0.35:
    return
  _glow_pos.append(pos)
  _glow_rad.append(span * 6.0)
  var axis := Vector2.from_angle(angle) * span
  var tip := axis.orthogonal() * 2.2
  var base := _tri_verts.size()
  _tri_verts.append(pos + tip)
  _tri_verts.append(pos + axis)
  _tri_verts.append(pos - tip)
  _tri_verts.append(pos - axis)
  _tri_colors.append(SPARK_C0)
  _tri_colors.append(SPARK_C1)
  _tri_colors.append(SPARK_C2)
  _tri_colors.append(SPARK_C3)
  _tri_indices.append(base)
  _tri_indices.append(base + 1)
  _tri_indices.append(base + 2)
  _tri_indices.append(base)
  _tri_indices.append(base + 2)
  _tri_indices.append(base + 3)
