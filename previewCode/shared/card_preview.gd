extends Control

# Mount the installed PCK without loading a run, the save file or combat scripts.
const Assets := preload("game_assets.gd")
const CARD_SCRIPTS := ["res://src/Core/Nodes/Cards/NCard.cs", "res://src/Core/Nodes/Cards/NCardHighlight.cs"]
const LABEL := Color("ffedbc")
# Multiple standalone scenes in one smoke test share the same mounted PCK.
static var assets := Assets.new()
static var mounted := false
var deck: PackedScene
var strings: Dictionary
var keywords: Dictionary

func mount_game() -> bool:
  if not mounted:
    mounted = assets.mount(Assets.find_game_pack(), CARD_SCRIPTS)
  if not mounted:
    push_error("请通过 Directory.Build.props 的 Sts2Path 或 STS2_GAME_PCK 指定本机游戏。")
    set_process(false)
    set_process_input(false)
    set_process_unhandled_key_input(false)
    return false
  deck = load("res://scenes/cards/card.tscn")
  strings = JSON.parse_string(FileAccess.get_file_as_string("res://localization/zhs/cards.json"))
  keywords = JSON.parse_string(FileAccess.get_file_as_string("res://localization/zhs/card_keywords.json"))
  return true

func make_label(font_size: int, tint: Color) -> Label:
  var label := Label.new()
  label.add_theme_font_override("font", assets.bold)
  label.add_theme_font_size_override("font_size", font_size)
  label.add_theme_color_override("font_color", tint)
  label.add_theme_color_override("font_outline_color", Color("130f19db"))
  label.add_theme_constant_override("outline_size", 6)
  label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  label.size = Vector2(1000, 54)
  add_child(label)
  return label

func make_card(parent: Control, id: String) -> Control:
  var card := deck.instantiate() as Control
  parent.add_child(card)
  var is_wither := id == "wither"
  var is_curse := id in ["normality", "ascenders_bane", "regret", "bad_luck", "guilty"]
  var pool := "curse" if is_curse else "status"
  var frame_color := "curse" if is_curse else "colorless"
  var starter := id in ["strike_ironclad", "defend_ironclad"]
  var landing := id == "crash_landing"
  var shape := "attack" if id in ["strike_ironclad","crash_landing"] else "skill"
  if starter:
    pool = "ironclad"
    frame_color = "red"
  elif landing:
    pool = "regent"
    frame_color = "orange"
  var rarity := "rare" if landing else ("common" if starter else pool)
  var banner := load("res://materials/cards/banners/card_banner_%s_mat.tres" % rarity)
  for part in ["AncientBanner", "AncientPortrait", "AncientBorder", "AncientTextBg", "Enchantment", "StarIcon", "Highlight", "Lock"]:
    card.get_node("%" + part).hide()
  for part in ["TypePlaque", "TitleBanner", "PortraitBorder"]:
    card.get_node("%" + part).material = banner
  var frame: TextureRect = card.get_node("%Frame")
  frame.texture = load("res://images/atlases/ui_atlas.sprites/card/card_frame_%s_s.tres" % shape)
  frame.material = load("res://materials/cards/frames/card_frame_%s_mat.tres" % frame_color)
  frame.show()
  var edge: TextureRect = card.get_node("%PortraitBorder")
  edge.texture = load("res://images/atlases/ui_atlas.sprites/card/card_portrait_border_%s_s.tres" % shape)
  edge.show()
  card.get_node("%TitleBanner").texture = load("res://images/atlases/ui_atlas.sprites/card/card_banner.tres")
  var title: Label = card.get_node("%TitleLabel")
  title.add_theme_font_override("font", assets.bold)
  title.add_theme_color_override("font_outline_color", Color("550b9e") if is_curse else Color("4f522f"))
  title.text = strings[id.to_upper() + ".title"]
  var type: Label = card.get_node("%TypeLabel")
  type.add_theme_font_override("font", assets.regular)
  type.text = "诅咒" if is_curse else "状态"
  var cost: TextureRect = card.get_node("%EnergyIcon")
  cost.visible = starter or landing or id in ["slimed", "beckon", "toxic", "frantic_escape", "debris"]
  cost.texture = load("res://images/atlases/ui_atlas.sprites/card/energy_%s.tres" % (pool if starter or landing else "colorless"))
  card.get_node("%EnergyLabel").add_theme_color_override("font_color", Color("fff6e2"))
  card.get_node("%EnergyLabel").add_theme_color_override("font_outline_color", Color("5c5440"))
  card.get_node("%EnergyLabel").text = "1"
  var description: RichTextLabel = card.get_node("%DescriptionLabel")
  description.add_theme_font_override("normal_font", assets.regular)
  description.add_theme_font_override("bold_font", assets.bold)
  if not is_wither:
    card.get_node("%Portrait").texture = load("res://images/atlases/card_atlas.sprites/%s/%s.tres" % [pool, id])
  if landing:
    type.text = "攻击"
    card.get_node("%EnergyLabel").add_theme_color_override("font_outline_color", Color("784000"))
    description.add_theme_font_size_override("normal_font_size",18)
    set_text(card,strings["CRASH_LANDING.description"].replace("{Damage:diff()}","21"))
  elif starter:
    type.text = "攻击" if shape == "attack" else "技能"
    var rules: String = strings[id.to_upper()+".description"]
    set_text(card, rules.replace("{Damage:diff()}", "6").replace("{Block:diff()}", "5"))
  elif id == "ascenders_bane":
    set_text(card, "[gold]%s。\n%s。\n%s。[/gold]" % [
      keywords["ETERNAL.title"], keywords["UNPLAYABLE.title"], keywords["ETHEREAL.title"]])
  elif id == "bad_luck":
    description.add_theme_font_size_override("normal_font_size", 18)
    var loss: String = strings["BAD_LUCK.description"].replace("{HpLoss:diff()}", "13")
    set_text(card, "[gold]%s。\n%s。[/gold]\n%s" % [
      keywords["ETERNAL.title"], keywords["UNPLAYABLE.title"], loss.replace("，", "，\n")])
  elif id == "guilty":
    set_guilty_text(card,5)
  elif id == "regret":
    description.add_theme_font_size_override("normal_font_size", 18)
    var text: String = strings["REGRET.description"].replace("如果", "如果\n").replace("失去", "\n失去")
    set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "。[/gold]\n" + text)
  elif id == "frantic_escape":
    set_text(card, strings["FRANTIC_ESCAPE.description"])
  elif id == "debris":
    set_text(card, "[gold]" + keywords["EXHAUST.title"] + "[/gold]。")
  elif id == "soot":
    set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "[/gold]。")
  elif id == "slimed":
    set_text(card, strings["SLIMED.description"] + "\n[gold]" + keywords["EXHAUST.title"] + "[/gold]。")
  elif id == "burn":
    var damage: String = strings["BURN.description"].replace("{Damage:diff()}", "2")
    set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "。[/gold]\n" + damage)
  elif id == "toxic":
    var damage: String = strings["TOXIC.description"].replace("{Damage:diff()}", "5")
    set_text(card, damage + "\n[gold]" + keywords["EXHAUST.title"] + "。[/gold]")
  elif id == "dazed":
    set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "。\n" + keywords["ETHEREAL.title"] + "。[/gold]")
  elif id == "void":
    var text: String = strings["VOID.description"].replace("{Energy:energyIcons()}", "1点能量").replace("，", "，\n")
    set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "。[/gold]\n" + text + "\n[gold]" + keywords["ETHEREAL.title"] + "。[/gold]")
  return card

func set_guilty_text(card: Control, remaining: int) -> void:
  var rules: String = strings["GUILTY.description"].replace("{Combats:diff()}", str(remaining))
  set_text(card, "[gold]%s。[/gold]\n%s" % [keywords["UNPLAYABLE.title"], rules.replace("从你的", "\n从你的")])

func set_text(card: Control, text: String) -> void:
  var label: RichTextLabel = card.get_node("%DescriptionLabel")
  label.text = "[center]" + text.replace("[gold]", "[color=#efc851]").replace("[/gold]", "[/color]") + "[/center]"
