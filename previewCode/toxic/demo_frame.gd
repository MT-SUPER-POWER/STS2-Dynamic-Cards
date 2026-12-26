extends "res://Sts2DynamicCardsCode/toxic/toxic_frame.gd"

const Drain := preload("res://preview/toxic/drain.gdshader")
const Pop := preload("res://preview/toxic/pop.gdshader")
const Wake := preload("res://preview/toxic/wake.gdshader")
const CLEAR_TIME := 0.26

var flow_clock := 0.0
var speed := 1.0
var clearing := false
var wake := ShaderMaterial.new()
var pop := ShaderMaterial.new()

func bind(target: TextureRect) -> void:
  super.bind(target)
  pop.shader = Pop
  wake.shader = Wake
  var trail := ColorRect.new()
  trail.position = get_child(0).position
  trail.size = get_child(0).size
  trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
  trail.material = wake
  add_child(trail)

func present(clock: float, delta: float, boil_age: float, play_age: float, enabled: bool) -> void:
  clearing = play_age >= 0.0
  var shader := Drain if clearing else Liquid
  if portrait_fx.shader != shader:
    portrait_fx.shader = shader
    foam.material = pop if clearing else bubbles
    _last_surge = -1.0
  pose(clock, boil_age, enabled)
  # Integrate the rate. Multiplying wall time by the current rate makes
  # the fluid rewind when the burst ends. Keep the artwork on its own clock.
  var heat := surge if enabled else 0.0
  speed = 1.0 + 8.0 * heat
  flow_clock += delta * speed
  rim.set_shader_parameter("phase", flow_clock)
  rim.set_shader_parameter("elapsed", 0.0)
  wake.set_shader_parameter("phase", flow_clock)
  wake.set_shader_parameter("heat", heat)
  modulate.a = 1.0 - smoothstep(0.0, 0.19, play_age)
  if clearing:
    portrait_fx.set_shader_parameter("drain", smoothstep(0.0, CLEAR_TIME, play_age))
    pop.set_shader_parameter("released_at", clock - play_age)
    pop.set_shader_parameter("age", play_age)
    foam.visible = enabled and play_age < 0.15
