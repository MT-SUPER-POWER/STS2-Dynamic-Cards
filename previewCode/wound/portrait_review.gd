extends "res://previewCode/shared/single_card.gd"

# Static study only. Keep the vanilla illustration in the game pack.
const CAPTIONS := ["普通伤口", "实验体 · 多次爪击", "墨影幻灵 · 肢解"]
var cards: Array[Control] = []
var plates: Array[TextureRect] = []
var labels: Array[Label] = []
var framed := false
var focus := -1

func _ready() -> void:
  set_process(false)
  if not mount_game():
    return
  if OS.has_environment("STS2_PREVIEW_TILE"):
    tile_preview(OS.get_environment("STS2_PREVIEW_TILE"))
  get_window().title = "Sts2DynamicCards · 伤口卡图 (wound)"
  build_room()
  var normal := load("res://images/packed/card_portraits/status/wound.png") as Texture2D
  var textures := [normal, _draft("multi_claw"), _draft("dismember")]
  for i in CAPTIONS.size():
    var view := make_card(self, "wound")
    view.get_node("%Portrait").texture = textures[i]
    cards.append(view)
    var plate := TextureRect.new()
    plate.texture = textures[i]
    plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    plate.mouse_filter = MOUSE_FILTER_IGNORE
    add_child(plate)
    plates.append(plate)
    var label := make_label(30,LABEL)
    label.text = CAPTIONS[i]
    labels.append(label)
  hint = make_label(21,Color("e7e5da"))
  hint.visible = not OS.get_cmdline_user_args().has("--clean")
  resized.connect(_layout)
  _layout()

# The CLI can launch a fresh worktree before the editor imports its PNGs.
func _draft(id: String) -> Texture2D:
  var path := "res://preview/wound/%s.png" % id
  var image := Image.new()
  if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
    push_error("无法读取伤口卡图 " + path)
    return null
  return ImageTexture.create_from_image(image)

func _layout() -> void:
  var centre := size * .5
  for i in cards.size():
    var single := focus >= 0
    var x := centre.x if single else centre.x + (i-1)*612.
    cards[i].visible = not single
    cards[i].position = Vector2(x,centre.y + (-57. if framed else 220.))
    cards[i].scale = Vector2.ONE * (1.72 if framed else .8)
    plates[i].visible = (not framed and not single) or focus == i
    plates[i].size = Vector2(1100,836) if single else Vector2(565,429.4)
    plates[i].position = Vector2(x,centre.y - (78. if single else 266.)) - plates[i].size*.5
    labels[i].visible = not single or focus == i
    labels[i].position = Vector2(x-500.,centre.y + (363. if single or framed else -38.))
  hint.position = (size-hint.size)*Vector2(.5,1.) - Vector2(0,18)
  hint.text = "1–3  放大单张      Tab  %s      Esc  %s" % [
    "返回对照" if focus >= 0 else ("卡图与手牌" if framed else "大卡对照"),
    "返回" if focus >= 0 else "退出"]

func _unhandled_key_input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo():
    return
  match event.keycode:
    KEY_1, KEY_2, KEY_3:
      var index := int(event.keycode) - KEY_1
      focus = -1 if focus == index else index
    KEY_TAB, KEY_ESCAPE when focus >= 0:
      focus = -1
    KEY_TAB:
      framed = not framed
    KEY_ESCAPE:
      get_tree().quit()
      return
    _:
      return
  _layout()
