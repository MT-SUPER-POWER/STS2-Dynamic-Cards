extends "res://previewCode/shared/card_preview.gd"

# Only used by cover.tscn --nexus. Drive the standalone previews at 12.5 fps.
const STEP := 0.08
# Capture through the last trigger in each preview (5, 8.5 and 11.5 seconds).
const GROUPS := {"burn-dazed": 63, "slimed-void": 107, "wither-beckon-normality": 144}
var regular: Font
var bold: Font

func render(stage: Control, layout: Callable) -> Error:
  strings = JSON.parse_string(FileAccess.get_file_as_string("res://localization/eng/cards.json"))
  keywords = JSON.parse_string(FileAccess.get_file_as_string("res://localization/eng/card_keywords.json"))
  regular = load("res://fonts/kreon_regular.ttf")
  bold = load("res://fonts/kreon_bold.ttf")
  var art := Control.new()
  stage.add_child(art)
  var effects: Dictionary = layout.call(art)
  var error := await capture(stage, "cover", 60, animate_cover.bind(effects))
  art.queue_free()
  for group in GROUPS:
    if error != OK:
      break
    var demos := {}
    var cards: PackedStringArray = group.split("-")
    for id in cards:
      # Keep the preview's event timeline and effects. Only its card is visible here.
      var demo = load("res://preview/%s.tscn" % id).instantiate()
      demo.process_mode = Node.PROCESS_MODE_DISABLED
      demo.hide()
      add_child(demo)
      demo.card.reparent(stage, false)
      demo.card.scale = Vector2.ONE * (1.53 if cards.size() == 3 else 1.78)
      demos[id] = demo
      format_card(demo.card, id)
    error = await capture(stage, group, GROUPS[group], animate_cards.bind(demos))
    for demo in demos.values():
      demo.card.queue_free()
      demo.queue_free()
  return error

func capture(stage: Control, name: String, frames: int, pose: Callable) -> Error:
  var file := FileAccess.open("res://dist/nexus/%s.rgb" % name, FileAccess.WRITE)
  if not file:
    return FileAccess.get_open_error()
  for i in frames:
    pose.call(i * STEP)
    await RenderingServer.frame_post_draw
    var shot := stage.get_viewport().get_texture().get_image()
    if name == "cover" and i == 0:
      var error := shot.save_png("res://dist/nexus/01-cover.png")
      if error != OK:
        return error
    shot.resize(768, 432, Image.INTERPOLATE_BILINEAR)
    shot.convert(Image.FORMAT_RGB8)
    if not file.store_buffer(shot.get_data()):
      return ERR_FILE_CANT_WRITE
  return file.get_error()

func animate_cover(t: float, effects: Dictionary) -> void:
  var phase := TAU * t / 4.8
  var aim := Vector2(-sin(phase), sin(2 * phase) * 0.35) * 0.8
  effects.slimed.pose(t + 1.2, STEP, Vector2.ZERO, deg_to_rad(-20), -1.0, false, true)
  var chain := fposmod(t + 4.0, 4.8)
  effects.normality.pose(t + 1.2, int(chain / 1.2), fposmod(chain, 1.2))
  effects.dazed.pose(t + 2.5, fposmod(t + 0.55, 4.8), true)
  effects.beckon.pose(t + 0.06, aim, false, false, 1.0, true)
  effects.burn.pose(t + 2.5, fposmod(t - 3.25, 4.8), true)

func animate_cards(t: float, demos: Dictionary) -> void:
  var index := 0
  for id in demos:
    var demo = demos[id]
    var x := 960 + (index - (demos.size() - 1) * 0.5) * (604 if demos.size() == 3 else 780)
    demo.card.position = Vector2(x, 580 if demos.has("slimed") else 550)
    demo.clock = t + (1.5 if id == "dazed" else 0.0)
    demo.update_card(STEP)
    if id == "wither":
      var level: int = demo.level
      demo.card.get_node("%TitleLabel").text = strings["WITHER.title"] + ("+%d" % level if level else "")
      set_text(demo.card, unplayable() + strings["WITHER.description"].replace("{Damage:diff()}", str(3 + level * 3)))
    elif id == "normality":
      var left: int = 3 - demo.plays
      var message: String = strings["NORMALITY.description"].get_slice("{InCombat:", 0)
      var count := "1 card" if left == 1 else "%d cards" % left
      set_text(demo.card, unplayable() + message + "\n(%s left)" % count)
    index += 1

func unplayable() -> String:
  return "[gold]%s.[/gold]\n" % keywords["UNPLAYABLE.title"]

func format_card(card: Control, id: String) -> void:
  var title: Label = card.get_node("%TitleLabel")
  title.add_theme_font_override("font", bold)
  title.text = strings[id.to_upper() + ".title"]
  var type: Label = card.get_node("%TypeLabel")
  type.add_theme_font_override("font", bold)
  type.text = "Curse" if id == "normality" else "Status"
  var description: RichTextLabel = card.get_node("%DescriptionLabel")
  description.add_theme_font_override("normal_font", regular)
  description.add_theme_font_override("bold_font", bold)
  description.add_theme_font_size_override("normal_font_size", 22)
  description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
  var text: String = strings[id.to_upper() + ".description"]
  var ethereal := "[gold]%s.[/gold]" % keywords["ETHEREAL.title"]
  match id:
    "burn": set_text(card, unplayable() + text.replace("{Damage:diff()}", "2"))
    "dazed": set_text(card, unplayable() + ethereal)
    "slimed": set_text(card, text + "\n[gold]%s.[/gold]" % keywords["EXHAUST.title"])
    "void": set_text(card, unplayable() + text.replace("{Energy:energyIcons()}", "1 Energy") + "\n" + ethereal)
    "beckon": set_text(card, text.replace("{HpLoss}", "6"))
