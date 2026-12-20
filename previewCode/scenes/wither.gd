extends "res://previewCode/shared/single_card.gd"

const WitherFrame := preload("res://Sts2DynamicCardsCode/wither/wither_frame.gd")
const INTERVAL := 4.1
var frame := WitherFrame.new()
var portraits: Array[Texture2D]
var level := 0
var age := 10.0
var remaining := INTERVAL

func _ready() -> void:
  if not mount_game():
    return
  build_room()
  show_card("wither", frame)
  for index in 3:
    portraits.append(load("res://images/atlases/card_atlas.sprites/status/wither%d.tres" % (index + 1)))
  for arg in OS.get_cmdline_user_args():
    if arg.begins_with("--wither=") and arg.get_slice("=", 1).is_valid_int():
      level = maxi(0, arg.get_slice("=", 1).to_int())
      automatic = false
  upgrade(0)

func reset_demo() -> void:
  level = 0
  upgrade(0)

func upgrade(change: int) -> void:
  level = maxi(0, level + change)
  age = 0.0 if change > 0 else 10.0
  remaining = INTERVAL
  card.get_node("%Portrait").texture = portraits[mini(level, 2)]
  card.get_node("%TitleLabel").text = strings["WITHER.title"] + ("+%d" % level if level else "")
  var damage := 3 + 3 * level
  var text: String = strings["WITHER.description"].replace("{Damage:diff()}", str(damage))
  set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "[/gold]。\n" + text)
  caption.text = ("未强化" if level == 0 else "强化 %d 次" % level) + "   ·   %d 点伤害" % damage

func update_card(delta: float) -> String:
  age += delta
  if automatic:
    remaining -= delta
    if remaining <= 0:
      upgrade(1)
  frame.visible = effects
  if effects:
    frame.pose(clock, level, age)
  return "↑ ↓  调整强化等级"

func _input(event: InputEvent) -> void:
  var step := step_input(event, KEY_UP, KEY_DOWN)
  if step:
    automatic = false
    upgrade(step)
