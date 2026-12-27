extends RefCounted

# Each gust crosses the upper edge first. A slower eddy curls around the
# opposite corner. These are local animation times, never gameplay RNG.
const INTERVAL := 3.42
var travel := 0.0
var front := Vector4.ZERO
var eddy := Vector4.ZERO

# Centre along the rim, footprint, intensity and age. The wind picks up
# quickly, then spreads and loses strength while the lifted dust settles.
static func puff(origin: float, reach: float, power: float, age: float) -> Vector4:
  var u := clampf(age, 0.0, 1.0)
  var lift := smoothstep(0.0, 0.17, u) * (1 - smoothstep(0.26, 1.0, u))
  return Vector4(origin + reach * u * (2.0 - u), 123 + 185 * u, lift * power, u)

func sample(time: float) -> void:
  var step := floorf(time / INTERVAL)
  var start := 0.56 + 0.49 * sin(step * 2.38 - 0.45)
  var duration := 1.24 + 0.32 * cos(step * 2.79 + 0.37)
  var age := (time - step * INTERVAL - start) / duration
  # Interpolate between cumulative distances. Changing speed must not
  # rewind particles, even when a slow frame skips a whole gust.
  var from := step + 0.32 * sin(step * 2.28)
  var to := step + 1 + 0.32 * sin((step + 1) * 2.28)
  travel = 0.38 * time + lerpf(from, to, smoothstep(0.0, 0.88, age))
  var power := 0.16 + 0.78 * (to - from)
  front = puff(442 + 107*cos(step*1.93), 358, power, age)
  eddy = puff(-238 + 90*sin(step*1.76), 417, 0.78*power, age - 0.21)

static func strength(p: Vector4, s: float) -> float:
  if p.z <= 0.0:
    return 0.0
  var distance := absf(fposmod(s - p.x + 690, 1380) - 690)
  return p.z * (1.0 - smoothstep(0.0, p.y, distance))

func at_edge(s: float) -> float:
  return strength(front, s) + strength(eddy, s)

func apply(material: ShaderMaterial) -> void:
  material.set_shader_parameter("travel", travel)
  material.set_shader_parameter("front", front)
  material.set_shader_parameter("eddy", eddy)
