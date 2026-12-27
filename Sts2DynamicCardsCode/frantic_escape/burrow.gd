extends Node2D

const Worm := preload("res://Sts2DynamicCardsCode/frantic_escape/sandworm.gd")
const Runnel := preload("res://Sts2DynamicCards/frantic_escape/pit.gdshader")
const SAND := Color("ffbb42")
const STREAMS := [-108.0, -70.0, -24.0, 34.0, 87.0, 114.0]
const LIGHT := Color("ffe29a")
const MOUTH_SCALE := Vector2(0.87, 0.89)

var worm: Worm
var bed := ShaderMaterial.new()
var foreground: Node2D
var phase := 0.0
var strength := 0.0
var snap := 0.0
var collapse := 0.0
var radius := Vector2.ZERO
var bottom := Vector2.ZERO
var reach := 0.0
var elapsed := 1.0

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
  # The mouth sits below the card. Only the near lip, grains and the very
  # tips of the limbs cross its bottom edge as the card is pulled free.
  foreground = Node2D.new()
  parent.add_child(foreground)
  foreground.draw.connect(draw_lip)
  foreground.texture_filter = texture_filter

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
  queue_redraw()
  foreground.queue_redraw()

func _draw() -> void:
  worm.draw(self, radius * MOUTH_SCALE, phase, 1, 0.37 + 0.63*snap, strength, true)
  if worm.forearm and reach > 0.001:
    for side: float in [-1.0, 1.0]:
      grasp(self, side, true)
  # Loose sand drops back into the hole. The tail of each stream separates
  # from the moving card first, and the last grains arrive after the snap.
  var lines := PackedVector2Array()
  var colors := PackedColorArray()
  for i in 540:
    var seed := 2.39996 * i
    var f := fposmod(i * 0.1727 + phase * (2.0 + 0.51 * sin(seed * 4.6)), 1.0)
    var y := f*f
    if elapsed < 1.0 and y < smoothstep(0, 0.23, elapsed):
      continue
    var track: float = STREAMS[i%6]
    var p := bottom.lerp(Vector2(track * 0.63, -1), y)
    p.x += track * (1 - y) + (6 + 10*y)*sin(seed) + 4.2*cos(4*y + phase*3 + i%6)
    var a := strength * sin(PI * f) * (0.62 + 0.35*cos(seed*3))
    lines.append(p)
    lines.append(p + Vector2(-track * 0.006, 1 + 3*f))
    colors.append(Color(LIGHT if i%4 == 1 else SAND, a))
  if not lines.is_empty():
    draw_multiline_colors(lines, colors, 0.88)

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
  for i in 185:
    var seed := i * 2.39996
    var u := fposmod(i*0.371 + phase * 0.43, 1.0)
    var angle := seed + u * 1.7
    var p := radius * Vector2.from_angle(angle) * (1.72 - u * 0.82)
    p.y -= minf(4.0, radius.y * 0.2)*sin(PI*u)
    foreground.draw_circle(p, 0.8 + 0.5*sin(seed), Color(LIGHT if i%4 == 1 else SAND, strength*sin(PI*u)))
