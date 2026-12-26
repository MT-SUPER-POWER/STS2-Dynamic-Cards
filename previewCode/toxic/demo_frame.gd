extends "res://Sts2DynamicCardsCode/toxic/toxic_frame.gd"

const Drain := preload("res://preview/toxic/drain.gdshader")
const Pop := preload("res://preview/toxic/pop.gdshader")
const Wake := preload("res://preview/toxic/wake.gdshader")
const Froth := preload("res://preview/toxic/froth.gdshader")
const CLEAR_TIME := 0.26
const STOP_EMITTING := 0.40

var flow_clock := 0.0
var speed := 1.0
var clearing := false
var wake := ShaderMaterial.new()
var pop := ShaderMaterial.new()
var froth := ShaderMaterial.new()
var plume: MultiMeshInstance2D
var edge: ColorRect

func bind(target: TextureRect) -> void:
  super.bind(target)
  # Share the idle mesh and its vent positions, but time each burst
  # bubble independently so the last ones can finish after the heat falls.
  froth.shader = Froth
  froth.set_shader_parameter("last_start", STOP_EMITTING / DURATION)
  plume = MultiMeshInstance2D.new()
  plume.multimesh = foam.multimesh
  plume.material = froth
  plume.hide()
  foam.add_child(plume)
  pop.shader = Pop
  wake.shader = Wake
  var trail := ColorRect.new()
  edge = get_child(0)
  trail.position = edge.position
  trail.size = edge.size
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
  var boiling := enabled and not clearing and boil_age < DURATION
  pose(clock, boil_age if boiling else DURATION, enabled)
  plume.visible = boiling
  if boiling:
    # Leave the six idle bubbles underneath. The finite plumes take the
    # place of the continuously recycling burst in the game material.
    bubbles.set_shader_parameter("surge", 0.0)
    froth.set_shader_parameter("progress", boil_age / DURATION)
  # Integrate the rate. Multiplying wall time by the current rate makes
  # the fluid rewind when the burst ends. Keep the artwork on its own clock.
  var heat := surge if boiling else 0.0
  speed = 1.0 + 8.0 * heat
  flow_clock += delta * speed
  rim.set_shader_parameter("phase", flow_clock)
  rim.set_shader_parameter("elapsed", 0.0)
  wake.set_shader_parameter("phase", flow_clock)
  wake.set_shader_parameter("heat", heat)
  # During a play the rim empties from both ends towards the portrait.
  var drain := clampf(play_age / CLEAR_TIME, 0.0, 1.0)
  wake.set_shader_parameter("drain", drain)
  edge.modulate.a = 1.0 - smoothstep(0.0, 0.51, drain)
  modulate.a = 1.0 - smoothstep(0.59, 0.98, drain)
  if clearing:
    portrait_fx.set_shader_parameter("drain", drain)
    pop.set_shader_parameter("released_at", clock - play_age)
    pop.set_shader_parameter("age", play_age)
    foam.visible = enabled and play_age < 0.17
