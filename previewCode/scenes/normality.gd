extends "res://previewCode/shared/single_card.gd"

const NormalityFrame := preload("res://Sts2DynamicCardsCode/normality/normality_frame.gd")
const HandLock := NormalityFrame.HandLock
const INTERVAL := 1.35
enum Exit { NONE, DISCARD, EXHAUST }

@export var hand := false
@export var taut := HandLock.DEFAULT_TAUT
var frame := NormalityFrame.new()
var neighbors: Array[Control] = []
var locks: Array[HandLock] = []
var bindings: Array[Control] = []
var plays := 0
var age := 10.0
var remaining := INTERVAL
var pending := Exit.NONE
var leaving := Exit.NONE
var slow := false
var refill := 1.0
var variant: Label
var window_title: String

func _ready() -> void:
  if not mount_game():
    frame.free()
    return
  build_room()
  show_card("normality", frame)
  window_title = get_window().title
  var args := OS.get_cmdline_user_args()
  taut = args.has("--chain=b") or (taut and not args.has("--chain=a"))
  variant = make_label(30, LABEL)
  variant.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
  variant.position = Vector2(48, 28)
  _set_style(taut)
  variant.visible = hint.visible or args.has("--chain=a") or args.has("--chain=b")
  hand = hand or OS.get_cmdline_user_args().has("--hand")
  if hand:
    _show_hand()
  reset_demo()
  var start := OS.get_environment("STS2_NORMALITY_START_MS").to_float() / 1000.0
  if start > 0.0:
    var elapsed := Time.get_unix_time_from_system() - start
    clock = elapsed
    remaining = maxf(.3, 5.0 - elapsed)

func _set_style(tensioned: bool) -> void:
  taut = tensioned
  frame.set_taut(tensioned)
  variant.text = "B   绷紧抽链" if taut else "A   铁索连环"
  get_window().title = window_title + "  /  " + variant.text
  if plays == 3 and leaving == Exit.NONE:
    play(0)
    age = 0.0

func _show_hand() -> void:
  if neighbors.is_empty():
    for id in ["slimed", "frantic_escape", "burn", "dazed"]:
      neighbors.append(make_card(self, id))
  for view in neighbors:
    view.visible = hand

func reset_demo() -> void:
  _clear_locks()
  if frame.soulbound:
    _toggle_binding()
  slow = false
  refill = 1.0
  plays = 0
  play(0)

# Stand in for the game's own overlays. Keep the right card unaffected for
# comparison, and keep both green frames when toggling our effects with V.
func _toggle_binding() -> void:
  var bound := not frame.soulbound
  if bound:
    hand = true
    _show_hand()
    if plays == 3 and leaving == Exit.NONE and locks.is_empty():
      _lock_neighbors()
    var stock := load("res://scenes/cards/overlays/afflictions/bound.tscn") as PackedScene
    for view in [card, neighbors[0]]:
      var overlay := stock.instantiate() as Control
      overlay.mouse_filter = MOUSE_FILTER_IGNORE
      view.get_node("%OverlayContainer").add_child(overlay)
      bindings.append(overlay)
  else:
    for overlay in bindings:
      overlay.free()
    bindings.clear()
  frame.set_soulbound(bound)
  if not locks.is_empty() and is_instance_valid(locks[0]):
    locks[0].set_soulbound(bound)

func layout_card() -> void:
  super.layout_card()
  if not hand:
    return
  var zoom := .8 if hand_size else 1.14
  card.scale = Vector2.ONE * zoom
  caption.position.y = card.position.y + 322.0 * zoom
  for i in neighbors.size():
    var side := (2 * (i % 2) - 1) * (1 + floori(i / 2.0))
    var view := neighbors[i]
    view.position = card.position + Vector2(side * (224 if hand_size else 324), 12 * side * side) * zoom
    view.scale = card.scale
    view.rotation = .048 * side

func _clear_locks() -> void:
  for seal in locks:
    if is_instance_valid(seal):
      seal.free()
  locks.clear()

func _lock_neighbors() -> void:
  _clear_locks()
  if not hand:
    return
  for i in neighbors.size():
    var view := neighbors[i]
    var seal := HandLock.new()
    view.get_node("%OverlayContainer").add_child(seal)
    var anchor: Node2D = frame if i < 2 else locks[i - 2]
    var delay := .29 if i < 2 else .45
    seal.catch_hand(true, true, delay, frame.soulbound and i == 0, anchor, .16, taut)
    seal.set_process(false)
    locks.append(seal)

func play(change: int) -> void:
  var previous := plays
  plays = posmod(plays + change, 4)
  age = 0.0 if change > 0 else 10.0
  remaining = INTERVAL
  pending = Exit.NONE
  if leaving != Exit.NONE or (previous < 3 and plays < 3):
    _clear_locks()
  leaving = Exit.NONE
  frame.departed = false
  if plays == 3:
    _lock_neighbors()
  elif previous == 3:
    for seal in locks:
      if is_instance_valid(seal):
        seal.release(false, true)
        seal.set_process(false)
  var text: String = strings["NORMALITY.description"].replace("{InCombat:", "").replace("{CalculatedCards}", str(3 - plays)).replace("|}", "")
  set_text(card, "[gold]" + keywords["UNPLAYABLE.title"] + "[/gold]。\n" + text.replace("不能打出", "不能\n打出"))
  caption.text = "本回合已打出 %d 张" % plays if plays < 3 else "本回合无法再出牌"
  caption.add_theme_color_override("font_color", LABEL if plays < 3 else Color("ffae8e"))

func depart(reason: Exit) -> void:
  if plays != 3 or leaving != Exit.NONE:
    play(3 - plays)
    remaining = .9
    pending = reason
    return
  leaving = reason
  pending = Exit.NONE
  age = 0.0
  var shatter := reason == Exit.EXHAUST
  for seal in locks:
    seal.release(shatter)
    seal.set_process(false)
  var remains := frame.leave(self, shatter)
  remains.set_process(false)
  locks.append(remains)
  caption.text = "消耗凡庸   ·   锁链破碎" if shatter else "弃掉凡庸   ·   锁链脱落"
  caption.add_theme_color_override("font_color", LABEL)

func update_card(delta: float) -> String:
  if slow:
    clock -= delta * .75
    delta *= .25
  age += delta
  if leaving != Exit.NONE:
    if age >= 1.05:
      refill = 0.0
      if automatic and leaving == Exit.EXHAUST:
        play(1)
        age = 10.0
      else:
        play(0)
        age = 0.0
        if automatic:
          pending = Exit.EXHAUST
  elif automatic or pending != Exit.NONE:
    remaining -= delta
    if remaining <= 0:
      if pending != Exit.NONE:
        depart(pending)
      elif plays == 3 and hand:
        depart(Exit.DISCARD)
      else:
        play(1)
  # Only the standalone scene moves the source. Metal left behind has its
  # own transform, as it does when the original game reclaims the card.
  card.rotation = 0.0
  card.modulate.a = 1.0
  if leaving != Exit.NONE:
    var gone := smoothstep(0.0, .4, age)
    if leaving == Exit.DISCARD:
      card.position += Vector2(104.0, 134.0) * gone * card.scale.x
      card.rotation = gone * .29
    else:
      card.scale *= 1.0 - .36 * gone
    card.modulate.a = 1.0 - smoothstep(0.0, .82, gone)
  elif refill < 1.0:
    refill = minf(1.0, refill + delta * 5.0)
    card.modulate.a = smoothstep(0.0, 1.0, refill)
    card.position.y += (1.0 - card.modulate.a) * 54.0
  frame.visible = effects
  frame.pose(clock, plays, age if leaving == Exit.NONE else 10.0)
  for seal in locks:
    if is_instance_valid(seal) and not seal.is_queued_for_deletion():
      seal.visible = effects
      seal._process(delta)
  return "← →  出牌数    3  传锁    B  换版    Tab  %s    Q  %s    D  弃牌    X  消耗    S  %s" % [
    "单卡" if hand else "整手牌", "解除魂缚" if frame.soulbound else "魂缚", "正常速度" if slow else "慢放"]

func _input(event: InputEvent) -> void:
  if event is InputEventKey and event.pressed and not event.echo:
    match event.keycode:
      KEY_B:
        _set_style(not taut)
        return
      KEY_3, KEY_KP_3:
        automatic = false
        hand = true
        _show_hand()
        play(3 - plays)
        age = 0.0
        return
      KEY_TAB:
        hand = not hand
        _show_hand()
        if plays == 3 and leaving == Exit.NONE:
          _lock_neighbors()
        get_viewport().set_input_as_handled()
        return
      KEY_D, KEY_X:
        automatic = false
        depart(Exit.DISCARD if event.keycode == KEY_D else Exit.EXHAUST)
        return
      KEY_Q:
        _toggle_binding()
        return
      KEY_S:
        slow = not slow
        return
  var step := step_input(event, KEY_RIGHT, KEY_LEFT)
  if step:
    automatic = false
    play(step)
