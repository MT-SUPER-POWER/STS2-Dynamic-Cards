extends "res://previewCode/shared/single_card.gd"

const Mirror := preload("res://previewCode/bad_luck/silver_mirror.gd")
const Loupe := preload("res://preview/bad_luck/loupe.gdshader")
const TURN := 4.35
const END := Mirror.SPREAD + 1.22
const HOVER := "悬停   ·   指尖靠近"
const REACH := "回合结束"
const FRACTURE := "镜中倒影碎裂"
const FALL := "整张碎开   ·   失去 13 点生命"
var frame := Mirror.new()
var timer := .0
var elapsed := -1.
var focus := .0
var gaze := Vector2.ZERO
var slow := false
var stepping := false
var next_slow := false
var inspect_edges := false
var loupes: Node2D

func _ready() -> void:
  if not mount_game():
    frame.free()
    return
  build_room()
  show_card("bad_luck", frame)
  frame.bind(card)
  _setup_loupes()
  caption.visible = hint.visible
  # Rasterizing new label glyphs during the first click stalls the frame
  # right as the description changes. Shape all variants before playback.
  _prime_label(caption, HOVER+REACH+FRACTURE+FALL+"霉运原版¼ 倍速 0123456789 ms")
  _prime_label(hint, "切换手动自动演示原版动效")
  reset_demo()

func _prime_label(label: Label, text: String) -> void:
  var font := label.get_theme_font("font")
  font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))

func _setup_loupes() -> void:
  loupes = Node2D.new()
  loupes.visible = false
  add_child(loupes)
  for side in [-1,1]:
    var lens := ColorRect.new()
    lens.size = Vector2(432,432)
    lens.position = Vector2(587.*side,0) - lens.size*.5
    lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var lens_material := ShaderMaterial.new()
    lens_material.shader = Loupe
    lens_material.set_shader_parameter("surface", frame.sheet.get_texture())
    lens_material.set_shader_parameter("side", float(side))
    lens.material = lens_material
    loupes.add_child(lens)
    var label := make_label(23,Color("bfd4d4"))
    label.size.x = 450.
    label.position = Vector2(587.*side-225.,225.)
    label.text = "发丝倒影" if side < 0 else "指尖倒影"
    _prime_label(label, label.text)
    label.reparent(loupes, false)

func reset_demo() -> void:
  elapsed = -1.
  timer = .0
  focus = .0
  gaze = Vector2.ZERO
  slow = false
  next_slow = false
  stepping = false

func _trigger(slower: bool) -> void:
  automatic = false
  effects = true
  timer = TURN
  elapsed = .0
  stepping = false
  slow = slower

func _input(event: InputEvent) -> void:
  if not card:
    return
  if event is InputEventKey and event.pressed:
    if event.keycode in [KEY_LEFT, KEY_RIGHT]:
      if elapsed < .0:
        _trigger(false)
        elapsed = Mirror.CONTACT
      automatic = false
      stepping = true
      elapsed = clampf(elapsed + (1. if event.keycode == KEY_RIGHT else -1.) / 60., .0, END)
    elif not event.echo:
      if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
        _trigger(event.shift_pressed)
      elif event.keycode == KEY_D:
        automatic = false
        reset_demo()
      elif event.keycode == KEY_TAB:
        inspect_edges = not inspect_edges
  elif event is InputEventMouseMotion and event.relative.length() > 1. and elapsed < .0:
    if over_card(make_canvas_position_local(event.position)):
      automatic = false
  elif event is InputEventMouseButton and event.pressed and over_card(make_canvas_position_local(event.position)):
    if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
      _trigger(event.button_index == MOUSE_BUTTON_RIGHT)

func _unhandled_key_input(event: InputEvent) -> void:
  super._unhandled_key_input(event)
  if event.is_pressed() and event.keycode == KEY_R:
    inspect_edges = false

func update_card(delta: float) -> String:
  if not effects:
    reset_demo()
  if automatic:
    stepping = false
  var dt := delta * .25 if slow and elapsed >= .0 else delta
  if stepping:
    dt = .0
  clock -= delta - dt
  timer += dt
  if elapsed >= .0:
    elapsed += dt
    if elapsed >= END and not stepping:
      var repeat_slow := next_slow
      reset_demo()
      next_slow = repeat_slow
  elif automatic and effects and timer >= TURN:
    elapsed = timer - TURN
    slow = next_slow
    next_slow = not next_slow
  var pointer := card.get_local_mouse_position() / Vector2(150, 211)
  if elapsed < .0:
    var hovered := pointer.abs().x < 1. and pointer.abs().y < 1.
    var near := (timer > 1. and timer < 3.25) if automatic else hovered
    focus = move_toward(focus, 1. if near else .0, dt * 1.33)
    var target := pointer.limit_length() if hovered else Vector2.ZERO
    if automatic:
      target = Vector2(-.8*cos(timer*1.41), .58*sin(timer*1.62))
    gaze = gaze.lerp(target, 1.-exp(-dt*9.))
  var entry := smoothstep(.0,.28,timer) if effects else 1.
  card.position.y += 22.*(1.-entry)
  card.modulate.a = entry
  frame.present(clock, smoothstep(.0,1.,focus), gaze, elapsed, effects)
  loupes.visible = inspect_edges and effects and elapsed < Mirror.CONTACT+.045
  if loupes.visible:
    loupes.position = size*.5-Vector2(0,68)
    loupes.modulate.a = entry*(1.-smoothstep(.19,Mirror.CONTACT+.045,elapsed))
  caption.text = "霉运" if effects else "原版"
  if effects and focus > .0:
    caption.text = HOVER
  if elapsed >= .0:
    if elapsed < Mirror.CONTACT:
      caption.text = REACH
    elif elapsed < Mirror.SPREAD:
      caption.text = FRACTURE
    else:
      caption.text = FALL
    if stepping:
      caption.text += "   ·   %d ms" % roundi(elapsed*1000.)
    elif slow:
      caption.text += "   ·   ¼ 倍速"
  return "Tab  放大镜边     回车  结算     Shift + 回车  慢放     ← →  逐帧     D  入手"
