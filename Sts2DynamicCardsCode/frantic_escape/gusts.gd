extends RefCounted

const PERIMETER := 1380.0
const SECTIONS := 18

# Two independent sequences can overlap, arrive back to back, or both
# fall quiet. A new wait starts when the preceding gust actually ends.
class Stream:
  var key: int
  var weight: float
  var serial := 0
  var start := 0.0
  var duration := 0.0
  var origin := 0.0
  var reach := 0.0
  var width := 0.0
  var power := 0.0
  var distance := 0.0
  var impulse := 0.0
  var travel := 0.0

  func _init(identity: int, scale: float) -> void:
    key = identity
    weight = scale

  # Sampling a visual key and an event never advances the game's RNG.
  static func unit(identity: int, event: int, lane: int) -> float:
    return (hash(Vector3i(identity, event, lane)) & 0xffffff) / 16777216.0

  func schedule() -> void:
    serial += 1
    var pause := unit(key, serial, 0)
    var wait := 0.10 + 3.8 * pause * pause if serial > 1 else 2.6 * pause
    start += duration + wait
    duration = 0.65 + 1.25 * unit(key, serial, 1)
    power = weight * (0.42 + 0.79 * unit(key, serial, 2))
    origin = PERIMETER * (unit(key, serial, 3) - 0.5)
    var direction := -1.0 if unit(key, serial, 4) < 0.42 else 1.0
    reach = direction * (145 + 285 * unit(key, serial, 5))
    width = 76 + 119 * unit(key, serial, 6)
    distance += impulse
    impulse = duration * power * 0.76

  func sample(time: float) -> Vector4:
    while serial == 0 or time >= start + duration:
      schedule()
    var u := clampf((time - start) / duration, 0.0, 1.0)
    travel = distance + impulse * smoothstep(0.0, 0.91, u)
    var lift := smoothstep(0.0, 0.18, u) * (1 - smoothstep(0.26, 1.0, u))
    # Centre, spread, force and signed age along the closed edge.
    return Vector4(origin + reach*u*(2.0-u), width*(1.0+1.2*u), power*lift, u*signf(reach))

  func reset() -> void:
    serial = 0
    start = 0.0
    duration = 0.0
    distance = 0.0
    impulse = 0.0

var travel := 0.0
var front := Vector4.ZERO
var eddy := Vector4.ZERO
var layers := PackedVector2Array()
var offset := 0.0
var _key: int
var _main: Stream
var _secondary: Stream
var _time := 0.0

func _init(visual_key := 0) -> void:
  _key = visual_key if visual_key else hash(get_instance_id() ^ Time.get_ticks_usec()) & 0x7fffffff
  _main = Stream.new(_key, 1.0)
  _secondary = Stream.new(_key ^ 0x35ac62, 0.68)
  layers.resize(SECTIONS)

func sample(time: float) -> void:
  if time < _time:
    _main.reset()
    _secondary.reset()
  _time = time
  front = _main.sample(time)
  eddy = _secondary.sample(time)
  travel = 0.39 * time + _main.travel + 0.53 * _secondary.travel
  # Move the sand along the rim while individual deposits build up and
  # erode at different times. No corner or side owns a permanent mound.
  offset = fposmod(33.0*travel + 9.0*time + PERIMETER*Stream.unit(_key, -1, 0), PERIMETER)
  var mean := 0.0
  for i in SECTIONS:
    var local := time * (0.21 + 0.21*Stream.unit(_key, i, 9)) + Stream.unit(_key, i, 10)
    var n := floori(local)
    var t := smoothstep(0.0, 1.0, local - n)
    var lane := 11 + 2*i
    var mass := lerpf(Stream.unit(_key,n,lane), Stream.unit(_key,n+1,lane), t)
    var bend := lerpf(Stream.unit(_key,n,lane+1), Stream.unit(_key,n+1,lane+1), t)
    var s := offset + PERIMETER * i / SECTIONS
    mass += transfer(front, s) + transfer(eddy, s)
    layers[i] = Vector2(mass, 2.6*bend - 1.3)
    mean += mass
  for i in SECTIONS:
    layers[i].x = clampf(0.5 + (layers[i].x - mean / SECTIONS)*1.22, 0, 1)

# The back of the gust scours the bed and the leading edge deposits sand.
static func transfer(p: Vector4, s: float) -> float:
  if p.z <= 0.0:
    return 0.0
  var u := (fposmod(s - p.x + 690, PERIMETER) - 690) / p.y
  var falloff := maxf(0, 1 - u*u)
  return 0.67 * p.z * signf(p.w) * u * falloff * falloff

# Match the shader for the loose rocks and the partially buried stones.
func layer_at(s: float) -> Vector2:
  var u := fposmod(s - offset, PERIMETER) * SECTIONS / PERIMETER
  var i := floori(u)
  return layers[i].lerp(layers[(i+1) % SECTIONS], smoothstep(0.0, 1.0, u-i))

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
  material.set_shader_parameter("layers", layers)
  material.set_shader_parameter("bed_shift", offset)
