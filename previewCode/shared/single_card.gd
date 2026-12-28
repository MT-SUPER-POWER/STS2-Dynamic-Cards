extends "res://previewCode/shared/card_preview.gd"

const Backdrop := preload("res://preview/shared/status_backdrop.gdshader")
var card: Control
var caption: Label
var hint: Label
var atmosphere: ShaderMaterial
var clock := 0.0
var automatic := true
var effects := true
var hand_size := false

func build_room(room := "glory", layers := ["00_a", "01_a", "02_b", "03_c"], shade_color := Color("0b06147b")) -> void:
  for id in layers:
    var layer := load("res://scenes/backgrounds/%s/layers/%s_bg_%s.tscn" % [room, room, id]) as PackedScene
    add_child(layer.instantiate())
  var shade := ColorRect.new()
  shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
  shade.color = shade_color
  add_child(shade)

func build_backdrop(tint: Color) -> void:
  atmosphere = ShaderMaterial.new()
  atmosphere.shader = Backdrop
  atmosphere.set_shader_parameter("tint", tint)
  var backdrop := ColorRect.new()
  backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
  backdrop.material = atmosphere
  backdrop.mouse_filter = MOUSE_FILTER_IGNORE
  add_child(backdrop)

func show_card(id: String, frame: Node2D) -> void:
  if OS.has_environment("STS2_PREVIEW_TILE"):
    tile_preview(OS.get_environment("STS2_PREVIEW_TILE"))
  card = make_card(self, id)
  get_window().title = "Sts2DynamicCards · %s (%s)" % [card.get_node("%TitleLabel").text, id]
  card.get_node("%OverlayContainer").add_child(frame)
  if not atmosphere:
    caption = make_label(29, LABEL)
  hint = make_label(21, Color("e7e5da"))
  hint.size.x = 1800
  hint.visible = not OS.get_cmdline_user_args().has("--clean")
  layout_card()

# Only the interactive multi-select launcher assigns a slot to each window.
func tile_preview(slot: String) -> void:
  var index := slot.get_slice("/", 0).to_int()
  var count := slot.get_slice("/", 1).to_int()
  if count < 2 or index < 0 or index >= count:
    return
  # Wait for the native window's initial placement before moving it.
  await RenderingServer.frame_post_draw
  var window := get_window()
  var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
  var columns := ceili(sqrt(count))
  var rows := ceili(float(count) / columns)
  var cell := screen.size / Vector2i(columns, rows)
  var origin := screen.position + Vector2i(index % columns, floori(float(index) / columns)) * cell
  var border := window.get_size_with_decorations() - window.size
  var inset := window.position - window.get_position_with_decorations()
  var space := cell - border - Vector2i(8, 8)
  var scale_factor := minf(space.x / 1920.0, space.y / 1080.0)
  window.size = Vector2i(Vector2(1920, 1080) * scale_factor)
  var target := origin + (cell - window.size - border) / 2 + inset
  await RenderingServer.frame_post_draw
  window.position = target

func layout_card() -> void:
  if atmosphere:
    card.position = size * 0.5 + Vector2(0, 12)
    card.scale = Vector2.ONE * 1.7
  else:
    card.position = size * 0.5 - Vector2(0, 62)
    card.scale = Vector2.ONE * (0.8 if hand_size else 1.8)
    caption.position = card.position + Vector2(-500, 241 * card.scale.y)

func _process(delta: float) -> void:
  clock += delta
  layout_card()
  if atmosphere:
    atmosphere.set_shader_parameter("phase", clock)
  var controls := update_card(delta)
  hint.position = (size - hint.size) * Vector2(0.5, 1.0) - Vector2(0, 18)
  hint.text = "%s     空格  %s     %sV  %s     R  重置" % [
    controls, "切换手动" if automatic else "自动演示",
    "H  切换尺寸     " if caption else "", "原版" if effects else "动效"]

func update_card(_delta: float) -> String:
  return ""

func reset_demo() -> void:
  pass

func _unhandled_key_input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo():
    return
  match event.keycode:
    KEY_ESCAPE:
      get_tree().quit()
    KEY_V:
      effects = not effects
    KEY_H when caption != null:
      hand_size = not hand_size
    KEY_SPACE:
      automatic = not automatic
    KEY_R:
      automatic = true
      effects = true
      hand_size = false
      clock = 0.0
      reset_demo()

func over_card(point: Vector2) -> bool:
  return Rect2(-150, -211, 300, 422).has_point(card.get_transform().affine_inverse() * point)

func step_input(event: InputEvent, increase: Key, decrease: Key) -> int:
  if event is InputEventKey and event.pressed and not event.echo:
    if event.keycode in [increase, decrease]:
      return 1 if event.keycode == increase else -1
  if event is InputEventMouseButton and event.pressed and over_card(make_canvas_position_local(event.position)):
    if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
      return 1 if event.button_index == MOUSE_BUTTON_LEFT else -1
  return 0
