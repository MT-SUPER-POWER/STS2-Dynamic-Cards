extends "res://previewCode/shared/single_card.gd"

const Bane := preload("res://Sts2DynamicCardsCode/ascenders_bane/ascenders_bane_frame.gd")
const HOLD := 5.0
const QUICK_VFX := "res://scenes/vfx/ui/card/vfx_card_exhaust_quick.tscn"
static var quick_scene: PackedScene
var frame := Bane.new()
var age := 0.0
var exhaust_age := -1.0
var vfx: Control
var puff_time := 0.0
var gaze := Vector2.ZERO
var pointer := Vector2.ZERO
var pointer_age := 10.0

func _ready() -> void:
  if not mount_game():
    return
  if not quick_scene:
    _load_quick_scene()
  build_room("glory", ["00_a", "01_a", "02_b", "03_c"], Color("10091c94"))
  show_card("ascenders_bane", frame)
  frame.bind(card.get_node("%Portrait"))
  caption.visible = hint.visible
  reset_demo()

func _load_quick_scene() -> void:
  # Keep the installed scene's emitters and timing, with preview-only
  # substitutes for the fields normally deserialized by the game.
  var stand_ins := {
    "Cards/NCardExhaustQuickVfx": """extends Control
@export var _anticipationDuration: float
@export var _anticipationParticlesContainer: Node2D
@export var _particlesContainer: Node2D""",
    "Utilities/NParticlesContainer": """extends Node2D
@export var _particles: Array[GPUParticles2D]"""
  }
  for id in stand_ins:
    var stub := GDScript.new()
    stub.source_code = stand_ins[id]
    stub.reload()
    stub.take_over_path("res://src/Core/Nodes/Vfx/%s.cs" % id)
    assets.stand_ins.append(stub)
  quick_scene = load(QUICK_VFX)

func layout_card() -> void:
  card.position = size * 0.5 - Vector2(0, 0 if not hint.visible else 50)
  card.scale = Vector2.ONE * (0.8 if hand_size else 1.62)
  caption.position = card.position + Vector2(-500, 249 * card.scale.y)
  if vfx and vfx.get_parent() == self:
    vfx.position = card.position
    vfx.scale = card.scale

func reset_demo() -> void:
  gaze = Vector2.ZERO
  pointer_age = 10.0
  draw_card()

func draw_card() -> void:
  if vfx:
    vfx.free()
    vfx = null
  card.show()
  age = 0.0
  exhaust_age = -1.0

func exhaust() -> void:
  if vfx:
    return
  exhaust_age = 0.0
  vfx = quick_scene.instantiate()
  card.get_node("%CardVfxContainer").add_child(vfx)
  if effects:
    frame.begin_exhaust(vfx)
  puff_time = vfx.get("_anticipationDuration")
  for particles in vfx.get("_anticipationParticlesContainer").get("_particles"):
    particles.restart()

func update_card(delta: float) -> String:
  age += delta
  pointer_age += delta
  if vfx:
    exhaust_age += delta
    if is_instance_valid(frame.wake):
      frame.wake.visible = effects
    # Mirror QuickVfx leaving the card. Only the preview hides the card.
    if exhaust_age >= puff_time and vfx.get_parent() != self:
      vfx.get("_anticipationParticlesContainer").hide()
      vfx.reparent(self, false)
      vfx.position = card.position
      vfx.scale = card.scale
      card.hide()
      for particles in vfx.get("_particlesContainer").get("_particles"):
        particles.restart()
    if exhaust_age >= puff_time + 2.0:
      draw_card()
  elif automatic and age >= HOLD:
    exhaust()
  var idle := Vector2(sin(clock * 0.76) * 0.58, cos(clock * 0.9) * 0.32)
  var aim := Bane.aim_at((pointer - card.position) / card.scale)
  if automatic:
    aim = aim.lerp(idle, smoothstep(1.5, 2.5, pointer_age))
  gaze = gaze.lerp(aim, 1.0 - exp(-delta * 7.0))
  frame.pose(clock, gaze, age, effects)
  caption.text = "回合结束   ·   虚无消耗" if vfx else ("抽入手牌" if age < 1.4 else "进阶之灾   ·   手牌中")
  return "移动鼠标  视差     左键 / ←  入手     右键 / →  虚无"

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion:
    pointer = make_canvas_position_local(event.position)
    pointer_age = 0.0
  var step := step_input(event, KEY_LEFT, KEY_RIGHT)
  if step:
    automatic = false
    if step > 0:
      draw_card()
    else:
      exhaust()
