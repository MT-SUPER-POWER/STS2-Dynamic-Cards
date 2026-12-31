extends "res://previewCode/shared/single_card.gd"

const Apparition := preload("res://previewCode/guilty/apparition.gd")
const HandRow := preload("res://previewCode/guilty/hand_row.gd")
const MODES := ["手雾 + 光影","只看光影","上一版"]
var edge := Apparition.new()
var row := HandRow.new()
var fog_only := false
var paused := false
var remaining := 5
var painted := true:
  set(value):
    painted = value
    edge.set_painted(value)

func _ready() -> void:
  if not mount_game(): return
  var shade := ColorRect.new()
  shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
  shade.color = Color("15131f")
  shade.mouse_filter = MOUSE_FILTER_IGNORE
  add_child(shade)
  show_card("guilty",edge)
  caption.hide()
  card.get_node("%Portrait").texture = load("res://images/packed/card_portraits/curse/guilty.png")
  edge.bind_portrait(card.get_node("%Portrait"))
  set_remaining(remaining)
  hint.z_index = 20
  pose(0.)

func set_remaining(count: int) -> void:
  remaining = clampi(count,1,5)
  edge.set_freedom((5.-remaining)/4.)
  set_guilty_text(card,remaining)

func set_count(n: int) -> void:
  row.show_count(self,n)
  hand_size = false

func pose(seconds: float, dt := 0.) -> void:
  clock = fposmod(seconds,Apparition.LOOP)
  edge.visible = effects
  if row.cards.is_empty():
    card.position = size * .5 - Vector2(0, 8 if hint.visible else 0)
    card.scale = Vector2.ONE * (.80 if hand_size else 1.77)
    edge.pose(clock,0.,null,null,fog_only)
  else:
    row.layout(size,dt)
    var nestled := 1.-smoothstep(.8,1.,card.scale.x)
    edge.pose(clock,nestled,row.cards[row.slot-1],row.cards[row.slot+1],fog_only)
  if not hint.visible: return
  hint.position = Vector2((size.x-hint.size.x)*.5, size.y-59. if row.cards.is_empty() else 25.)
  hint.text = "M  %s    ↑↓  剩 %d 场    Tab  单卡 / 五张 / 十张    A  卡图    B  手型    F  雾    空格  %s    ← →  步进    H  大小    V  %s    R  重播" % [
    MODES[edge.mode], remaining, "继续" if paused else "暂停", "原版" if effects else "动效"]

func _process(delta: float) -> void:
  pose(clock if paused else clock+delta,delta)

func _input(event: InputEvent) -> void:
  if event is InputEventMouseMotion and not row.cards.is_empty():
    row.hover(make_canvas_position_local(event.position))

func _unhandled_key_input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo(): return
  match event.keycode:
    KEY_ESCAPE: get_tree().quit()
    KEY_V: effects = not effects
    KEY_M:
      effects = true
      fog_only = false
      edge.animate_art = true
      edge.mode = (edge.mode + 1) % MODES.size()
    KEY_UP, KEY_DOWN:
      effects = true
      fog_only = false
      edge.animate_art = true
      set_remaining(remaining + (1 if event.keycode==KEY_UP else -1))
    KEY_1: set_count(0)
    KEY_5: set_count(5)
    KEY_0: set_count(10)
    KEY_TAB: set_count(5 if row.cards.is_empty() else (10 if row.cards.size()==5 else 0))
    KEY_H:
      if not row.cards.is_empty(): set_count(0)
      hand_size = not hand_size
    KEY_SPACE: paused = not paused
    KEY_A:
      effects = true
      fog_only = false
      edge.animate_art = not edge.animate_art
    KEY_B:
      if edge.mode == Apparition.Mode.LIGHT_ONLY: edge.mode = Apparition.Mode.COMBINED
      effects = true
      fog_only = false
      painted = not painted
    KEY_F:
      if edge.mode == Apparition.Mode.LIGHT_ONLY: edge.mode = Apparition.Mode.COMBINED
      effects = true
      fog_only = not fog_only
    KEY_LEFT, KEY_RIGHT:
      paused = true
      clock += (1. if event.keycode == KEY_RIGHT else -1.)/30.
    KEY_R:
      edge.mode = Apparition.Mode.COMBINED
      set_remaining(5)
      clock = 0.
      effects = true
      painted = true
      edge.animate_art = true
      paused = false
      fog_only = false
      hand_size = false
  pose(clock)
