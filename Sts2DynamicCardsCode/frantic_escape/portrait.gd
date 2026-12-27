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

func _init() -> void:
  shader = Wind
  stones.resize(CHIPS.size() + 1)
  pose(0, 0, 0, 0)

func pose(time: float, lift: float, flash: float, flight: float) -> void:
  # A slow arc around the apex. Independent tumbling survives even at the
  # top of the arc, where the translation is momentarily almost still.
  for i in CHIPS.size():
    var chip: Vector3 = CHIPS[i]
    var angle := time * (1.15 + i * 0.095) + i * 2.27
    var reach := chip.z * 0.5 + 3.0
    var x := chip.x + reach * sin(angle) + 2 * sin(0.72*time + i)
    var y := chip.y - reach * cos(angle) - 2 * sin(angle * 1.7)
    if i >= 2:
      x += 9 * flash
      y -= 7 * lift + 12 * flight
    var spin := time * (0.88 + 0.19*i) * (-1 if i % 2 == 0 else 1)
    stones[i] = Vector4(x, y, chip.z, spin + 1.37*i)
  # The close pass grazes the heel, then falls below the field of view.
  var u := fposmod(time - 1.35, 7.2) / 1.20
  var offset := -170 + 1360*u
  stones[6] = Vector4(offset, 590 - 158*u + 242*u*u, 33 + 22*u, time * 3.8)
  set_shader_parameter("stones", stones)
  set_shader_parameter("phase", time)
  set_shader_parameter("tension", lift)
  set_shader_parameter("kick", flash)
  set_shader_parameter("flight", flight)
