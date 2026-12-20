extends "res://previewCode/shared/card_preview.gd"

func _ready() -> void:
  if not mount_game():
    get_tree().quit(1)
    return
  for id in ["00_a","01_b","02_a","03_a","04_b"]:
    var layer := load("res://scenes/backgrounds/soul_fysh_boss/layers/soul_fysh_boss_bg_%s.tscn" % id) as PackedScene
    add_child(layer.instantiate())
  var shade := ColorRect.new()
  shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
  shade.color = Color("09051e92")
  add_child(shade)
  for i in [0,2,1]:
    var id: String = ["wither","beckon","normality"][i]
    var card := make_card(self, id)
    card.position = Vector2(960 + (i-1)*474, 500 if i == 1 else 576)
    card.rotation_degrees = (i-1)*12
    card.scale = Vector2.ONE * (1.77 if i == 1 else 1.53)
    var frame := preload("res://Sts2DynamicCards/frame.tscn").instantiate()
    card.get_node("%OverlayContainer").add_child(frame)
    var portrait := card.get_node("%Portrait") as TextureRect
    if id == "wither":
      portrait.texture = load("res://images/atlases/card_atlas.sprites/status/wither3.tres")
      card.get_node("%EnergyIcon").hide()
      card.get_node("%TitleLabel").text += "+2"
      set_text(card, "[gold]不能打出。[/gold]\n" + strings["WITHER.description"].replace("{Damage:diff()}", "9"))
    elif id == "normality":
      set_text(card, "[gold]不能打出。[/gold]\n" + strings["NORMALITY.description"].replace("{InCombat:", "").replace("{CalculatedCards}", "0").replace("|}", ""))
    else:
      set_text(card, strings["BECKON.description"].replace("{HpLoss}", "6"))
    frame.bind_card(id, portrait, func(): return [2,0,3][i])
    frame.set_process(false)
    frame._process(0.06)
  var title := make_label(108, Color("fff1bc"))
  title.position = Vector2(460, 836)
  title.text = "动态卡牌"
  title.add_theme_constant_override("outline_size", 22)
  var sub := make_label(38, Color("b6f9ee"))
  sub.position = Vector2(460, 982)
  sub.text = "D Y N A M I C    C A R D S"
  await get_tree().create_timer(1.0).timeout
  await RenderingServer.frame_post_draw
  var shot := get_viewport().get_texture().get_image()
  shot.resize(960, 540, Image.INTERPOLATE_LANCZOS)
  var error := shot.save_png("res://workshop/image.png")
  get_tree().quit(error)
