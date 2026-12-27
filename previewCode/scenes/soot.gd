extends "res://previewCode/shared/single_card.gd"

const Soot := preload("res://Sts2DynamicCardsCode/soot/soot_frame.gd")
const QUICK_TIME := .20
var frame := Soot.new()
var hover := false
var timer := 0.0
var raised := 0.0
var slow := false
var vfx: Control

func _ready() -> void:
  if not mount_game():
    frame.free()
    return
  build_room()
  show_card("soot", frame)
  frame.bind(card.get_node("%Portrait"))
  caption.visible = hint.visible
  reset_demo()

func reset_demo() -> void:
  slow = false
  _restore()

func _restore() -> void:
  hover = false
  timer = 0.0
  raised = 0.0
  frame.reset()
  if vfx:
    vfx.free()
    vfx = null
  card.show()
  if automatic and effects:
    frame.drawn()

func exhaust() -> void:
  if not effects or vfx:
    return
  timer = 0.0
  vfx = Control.new()
  vfx.mouse_filter = MOUSE_FILTER_IGNORE
  card.get_node("%CardVfxContainer").add_child(vfx)
  frame.ignite(card, vfx, true)
  frame.burn.set_process(false)

func update_card(delta: float) -> String:
  if vfx and not effects:
    _restore()
  if vfx and slow:
    clock -= delta * .75
    delta *= .25
  if automatic or vfx:
    timer += delta
  if vfx:
    if timer >= 1.58:
      _restore()
  elif automatic:
    hover = timer >= 1.65 and timer < 3.65
    if timer >= 5.5:
      timer = 0.0
      exhaust()
  # Anchor the bottom so the hand-size preview never slips off the pointer.
  if not vfx:
    raised = 1.0 if hover else move_toward(raised, 0.0, delta * 4.2)
  if hand_size:
    var amount := raised * raised
    card.scale = Vector2.ONE * lerpf(.8, 1.0, amount)
    card.position.y -= 42. * amount
  frame.present(clock, delta, hover, effects)
  if vfx:
    # Mirror QuickVfx leaving CardVfxContainer. Only the preview hides a
    # card, in the game the host frees the original on this same event.
    if timer >= QUICK_TIME and vfx.get_parent() != self:
      vfx.reparent(self, false)
      card.hide()
    if vfx.get_parent() == self:
      vfx.position = card.position
      vfx.scale = card.scale
    if is_instance_valid(frame.burn):
      frame.burn.advance(delta)
  var label := "灯芯余烬"
  if not effects:
    label = "原版"
  elif vfx:
    label = ("烧尽 · 余烟" if timer > .64 else "消耗 · 烧穿") + ("  × 0.25" if slow else "")
  elif frame.draw_age < Soot.DRAW_TIME:
    label = "抽入手牌"
  elif frame.focused:
    label = "展牌扬灰" if frame.gust_age < .75 else "烛火复燃"
  elif frame.lift > 0.0:
    label = "灰烬落回"
  caption.text = "煤灰   ·   " + label
  return "D  抽牌     移入移出或 ← → 切换     回车或右键  消耗     S  " + ("正常速度" if slow else "慢放消耗")

func _input(event: InputEvent) -> void:
  if event is InputEventKey and event.is_pressed() and not event.echo and event.keycode == KEY_S:
    slow = not slow
    return
  if vfx:
    return
  if event is InputEventKey and event.is_pressed() and not event.echo and event.keycode == KEY_D:
    automatic = false
    _restore()
    frame.drawn()
    return
  if event is InputEventMouseMotion:
    var inside := over_card(make_canvas_position_local(event.position))
    if inside or not automatic:
      automatic = false
      hover = inside
      timer = 0.0
    return
  if event is InputEventKey and event.is_pressed() and not event.echo and event.keycode in [KEY_LEFT, KEY_RIGHT]:
    automatic = false
    hover = event.keycode == KEY_RIGHT
    timer = 0.0
    return
  if step_input(event, KEY_RIGHT, KEY_ENTER) < 0:
    automatic = false
    exhaust()
