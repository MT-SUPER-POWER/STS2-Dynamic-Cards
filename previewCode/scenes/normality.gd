extends "res://previewCode/shared/single_card.gd"

const NormalityFrame := preload("res://Sts2DynamicCardsCode/normality/normality_frame.gd")
const INTERVAL := 2.65
var frame := NormalityFrame.new()
var plays := 0
var age := 10.0
var remaining := INTERVAL

func _ready() -> void:
  if not mount_game():
    return
  build_room()
  show_card("normality", frame)
  reset_demo()

func reset_demo() -> void:
  plays = 0
  play(0)

func play(change: int) -> void:
  plays = posmod(plays + change, 4)
  age = 0.0 if change > 0 else 10.0
  remaining = INTERVAL
  var text: String = strings["NORMALITY.description"].replace("{InCombat:", "").replace("{CalculatedCards}", str(3 - plays)).replace("|}", "")
  set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "[/gold]。\n" + text.replace("不能打出", "不能\n打出"))
  caption.text = "本回合已打出 %d 张" % plays if plays < 3 else "本回合无法再出牌"
  caption.add_theme_color_override("font_color", LABEL if plays < 3 else Color("ffae8e"))

func update_card(delta: float) -> String:
  age += delta
  if automatic:
    remaining -= delta
    if remaining <= 0:
      play(1)
  frame.visible = effects
  if effects:
    frame.pose(clock, plays, age)
  return "← →  调整出牌数"

func _input(event: InputEvent) -> void:
  var step := step_input(event, KEY_RIGHT, KEY_LEFT)
  if step:
    automatic = false
    play(step)
