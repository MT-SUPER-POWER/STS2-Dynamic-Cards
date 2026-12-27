extends ShaderMaterial

const Wind := preload("res://Sts2DynamicCards/frantic_escape/wind.gdshader")

# Centre and radius in the original 1000x760 painting. The two stones on
# the left are in shadow; the other four catch light above the sole.
const CHIPS := [
  Vector3(334, 430, 16), Vector3(372, 418, 7.3),
  Vector3(789, 278, 17.5), Vector3(842, 272, 9.2),
  Vector3(861, 310, 10.2), Vector3(892, 325, 5.5)
]
var stones := PackedVector4Array()
var clock := 0.0
var previous_time := 0.0
var previous_age := 1.0
var base_rate := 1.0
var compression := 0.0
var extension := 0.0
var recovery := 0.0

func _init() -> void:
  shader = Wind
  stones.resize(CHIPS.size() + 1)
  pose(0, 0, 1)

static func rush(age: float) -> float:
  # Integrate the brief acceleration instead of multiplying absolute time.
  # This keeps the ground moving forwards even on the deceleration tail.
  return 1.15*smoothstep(0.035, 0.27, age) + 0.52*smoothstep(0.12, 0.48, age)

func pose(time: float, lift: float, age: float) -> void:
  # Keep the time warp local to this painting. The frame, burrow and
  # every other copy in the hand continue on their own clocks.
  var loading := smoothstep(0.0, 1.0, lift)
  var dt := time - previous_time
  if dt < 0:
    clock = time
    previous_age = age
    dt = 0.0
  var since := previous_age if age >= previous_age else 0.0
  var brake := 1.0 if age >= 1.0 else 1.0 - smoothstep(0.03, 0.095, age)
  var rate := 1.0 - 0.96 * loading * brake
  clock += dt * (base_rate + rate) * 0.5 + (rush(age) - rush(since))
  base_rate = rate
  previous_time = time
  previous_age = age
  # A drag can be cancelled at any point. Only the play event resets age.
  compression = loading
  if age < 1.0:
    compression = lerpf(loading, 1.22, smoothstep(0, 0.045, age)) * (1 - smoothstep(0.045, 0.115, age))
  extension = smoothstep(0.035, 0.1, age) * (1 - smoothstep(0.11, 0.22, age))
  recovery = smoothstep(0.067, 0.205, age) * (1 - smoothstep(0.25, 0.62, age))
  var flash := smoothstep(0.015, 0.075, age) * (1 - smoothstep(0.085, 0.21, age))
  var carry := smoothstep(0.045, 0.295, age)
  var fade := smoothstep(0.195, 0.29, age) * (1 - smoothstep(0.47, 0.77, age))
  update_stones(clock, carry if age < 0.42 else 0.0)
  set_shader_parameter("phase", clock)
  set_shader_parameter("tension", compression)
  set_shader_parameter("kick", flash)
  set_shader_parameter("push", extension)
  set_shader_parameter("flight", recovery)
  set_shader_parameter("dispersion", fade)
  set_shader_parameter("release_age", age)

func update_stones(time: float, carry: float) -> void:
  # A slow arc around the apex. Independent tumbling survives even at the
  # top of the arc, where the translation is momentarily almost still.
  for i in CHIPS.size():
    var chip: Vector3 = CHIPS[i]
    var angle := time * (1.15 + i * 0.095) + i * 2.27
    var reach := chip.z * 0.5 + 3.0
    var x := chip.x + reach * sin(angle) + 2 * sin(0.72*time + i)
    var y := chip.y - reach * cos(angle) - 2 * sin(angle * 1.7)
    if i >= 2:
      x += (225 + 38*(i-2)) * carry
      y += 11 * compression + (140 * carry - 51 + 23 * (i - 2)) * carry
    else:
      x += (271 + 82*i) * carry
      y += (-66 + 173*carry) * carry
    var spin := (time + carry) * (0.88 + 0.19*i) * (-1 if i % 2 == 0 else 1)
    stones[i] = Vector4(x, y, chip.z, spin + 1.37*i)
  # The close pass grazes the heel, then falls below the field of view.
  var u := fposmod(time - 1.35, 7.2) / 1.20
  var offset := -170 + 1360*u
  stones[6] = Vector4(offset, 590 - 158*u + 242*u*u, 33 + 22*u, time * 3.8)
  set_shader_parameter("stones", stones)
