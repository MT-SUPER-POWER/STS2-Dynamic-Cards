extends "res://previewCode/shared/single_card.gd"

const Sand := preload("res://Sts2DynamicCardsCode/frantic_escape/sand.gd")
const Burrow := preload("res://Sts2DynamicCardsCode/frantic_escape/burrow.gd")
const LIFT := 155.0
const PLAY_AT := 0.78
const COUNTS := [4, 2, 1, 1]
const TITLES := ["沙坑 4   ·   常态", "沙坑 2   ·   流沙", "沙坑 1   ·   露齿", "提牌   ·   扑咬 / 撤回"]
const COMPARE_PERIOD := 4.8
const BITE_AT := 3.12
@export var compare := false

class Sample:
  var view: Control
  var fx: Sand
  var label: Label

  func _init(target: Control, effect: Sand, caption: Label) -> void:
    view = target
    fx = effect
    label = caption

var samples: Array[Sample] = []
var frame := Sand.new()
var burrow := Burrow.new()
var detail: TextureRect
var surface: TextureRect
var art := false
var slow := false
var count := 4
var cost := 1
var pressure := 0.0
var travel := 0.0
var released_from := 0.0
var dragging := false
var origin := Vector2.ZERO
var sway := 0.0
var release_x := 0.0
var release := Sand.DURATION
var demo := -1.0
var hovering := false
var focus := 0.0

func _ready() -> void:
  if not mount_game():
    frame.free()
    burrow.free()
    return
  build_backdrop(Color(0.57, 0.22, 0.08))
  add_child(burrow)
  show_card("frantic_escape", frame)
  surface = bind_art(card, frame)
  burrow.bind(frame.worm, self)
  compare = compare or OS.get_cmdline_user_args().has("--compare")
  if compare:
    for i in range(COUNTS.size() - 1):
      var view := make_card(self, "frantic_escape")
      var fx := Sand.new()
      view.get_node("%OverlayContainer").add_child(fx)
      bind_art(view, fx)
      samples.append(Sample.new(view, fx, make_label(32, LABEL)))
    samples.append(Sample.new(card, frame, make_label(32, LABEL)))
    for i in samples.size():
      samples[i].label.text = TITLES[i]
      samples[i].view.get_node("%EnergyLabel").text = "1"
    _process(0)
    return
  detail = TextureRect.new()
  detail.texture = frame.artwork
  detail.mouse_filter = MOUSE_FILTER_IGNORE
  add_child(detail)
  detail.size = Vector2(1000, 760)
  get_window().focus_exited.connect(cancel_drag)
  _process(0)

func bind_art(view: Control, fx: Sand) -> TextureRect:
  fx.bind(view.get_node("%EnergyIcon"))
  var portrait: TextureRect = view.get_node("%Portrait")
  portrait.texture = fx.artwork
  portrait.material = fx.wind
  return portrait

func compare_states() -> void:
  # The three reference cards stay at rest. Only the fourth card moves,
  # leaving its burrow anchored at the original lower edge.
  var height := size.y - (72.0 if hint.visible else 0.0)
  # Leave the outer orbit and the fourth card's lateral reach on screen.
  var zoom := minf(size.x / 1810., height / 740.)
  var home := height * 0.5 + 16 * zoom
  # Start with the hole open so it is visible in a still preview too.
  var cycle := clock + 1.86
  var beat := fposmod(cycle, COMPARE_PERIOD)
  var accepted := floori(cycle / COMPARE_PERIOD) % 2 == 0
  release = clampf(beat-BITE_AT, 0., Sand.DURATION) if accepted and beat >= BITE_AT else Sand.DURATION
  var retract := smoothstep(3.43, 4.04, beat) if accepted else smoothstep(3.27, 4.33, beat)
  travel = smoothstep(.32, 1.10, beat) * (1.-retract)
  sway = (12.*sin(beat*3.3) + 18.*sin(beat*1.25))*travel
  atmosphere.set_shader_parameter("phase", clock)
  for i in samples.size():
    var sample := samples[i]
    var x := size.x * (i + 0.5) / samples.size()
    sample.view.scale = Vector2.ONE * zoom
    sample.view.position = Vector2(x, home)
    sample.label.position = Vector2(x, home + 294 * zoom) - sample.label.size * 0.5
    var lift := 0.0
    var sample_pressure := pressure_for_count(COUNTS[i])
    var elapsed := Sand.DURATION
    var spray := Transform2D.IDENTITY
    if sample.view == card:
      lift = travel
      burrow.scale = card.scale
      burrow.position = card.position + Vector2(0, 207 * zoom)
      elapsed = release
      var kick := 10.*sin(PI*smoothstep(.0,.26,elapsed))
      var offset := Vector2(sway, -106.*lift - kick)
      card.position += offset * zoom
      burrow.pose(clock, lift, elapsed, offset, true)
      if elapsed < Sand.DURATION:
        var x_at_kick := 12.*sin(BITE_AT*3.3)+18.*sin(BITE_AT*1.25)
        spray.origin = Vector2(x_at_kick, -106.) - offset
      var played := accepted and beat >= BITE_AT
      card.get_node("%EnergyLabel").text = "2" if played else "1"
      if played:
        sample_pressure = move_toward(sample_pressure, pressure_for_count(2), maxf(0., elapsed-.31)*1.5)
    sample.fx.pose(clock, sample_pressure, lift, elapsed, spray)
  hint.position = Vector2((size.x - hint.size.x) * 0.5, size.y - hint.size.y - 18)
  hint.text = "第四张  %s     S  %s     空格  %s     R  重置" % [
    "打出" if accepted else "撤回", "常速" if slow else "慢放", "暂停" if automatic else "继续"]

func reset_demo() -> void:
  art = false
  slow = false
  count = 4
  cost = 1
  pressure = 0.0
  travel = 0.0
  released_from = 0.0
  sway = 0.0
  release_x = 0.0
  hovering = false
  focus = 0.0
  dragging = false
  release = Sand.DURATION
  demo = -1.0

func cancel_drag() -> void:
  dragging = false
  demo = -1.0

func play() -> void:
  cancel_drag()
  # A fast drag can finish while the counter is still transitioning.
  # Commit the pre-play pose for the snap, then ease to the new count.
  pressure = pressure_for_count(count)
  count += 1
  cost += 1
  released_from = travel
  release_x = sway
  release = 0.0

func pressure_for_count(counter: int) -> float:
  return clampf((4 - counter) / 3.0, 0, 1)

func _process(delta: float) -> void:
  var dt := delta * (0.25 if slow else 1.0) if automatic else 0.0
  clock += dt
  if compare:
    compare_states()
    return
  release = minf(Sand.DURATION, release + dt)
  if demo >= 0:
    demo += dt
    travel = smoothstep(0, 0.68, demo)
    sway = 42 * sin(PI * travel) * sin(demo * 8)
    if demo >= 0.92:
      play()
  elif release < Sand.DURATION:
    var return_factor := 1 - smoothstep(0.26, 0.72, release)
    travel = released_from * return_factor
    sway = release_x * return_factor
  elif not dragging:
    travel = move_toward(travel, 0, dt * 4.5)
    sway = move_toward(sway, 0, dt * 540)
  # Finish the bite at its original size before revealing the safer state.
  if release >= 0.31:
    var speed := 3.0 if dragging or demo >= 0 else 1.5
    pressure = move_toward(pressure, pressure_for_count(count), dt * speed)
  atmosphere.set_shader_parameter("phase", clock)
  card.visible = not art
  detail.visible = art
  detail.position = (size - detail.size) * 0.5
  var impulse := sin(PI * smoothstep(0, 0.26, release))
  # v0.115.0 HandPosHelper and NPlayerHand.RefreshLayout, centre card of
  # a five-card hand. Let the actual viewport clip the lower half.
  var raised := hovering or dragging or demo >= 0.0 or release < 0.73 or travel > 0
  focus = move_toward(focus, 1.0 if raised else 0.0, delta * 7.5) if hand_size else 0.0
  var amount := smoothstep(0, 1, focus)
  var home := size.y - lerpf(50, 209, amount) if hand_size else size.y * 0.5 + 18
  card.position = Vector2(size.x * 0.5 + sway, home - LIFT * travel - 14 * impulse)
  card.scale = Vector2.ONE * (lerpf(0.8, 1.0, amount) if hand_size else 1.55)
  card.get_node("%EnergyLabel").text = str(cost)
  frame.visible = effects
  frame.socket.visible = effects
  frame.rear_orbit.visible = effects
  surface.material = frame.wind if effects else null
  detail.material = surface.material
  # The hole belongs to the hand, not to the card. Calculate its tether
  # from the card's current lower edge in the hole's own coordinate space.
  burrow.position = Vector2(size.x*0.5, size.y - Burrow.FLOOR_MARGIN if hand_size else size.y * 0.5 + 337)
  burrow.scale = Vector2.ONE * (1.0 if hand_size else 1.55)
  var edge := burrow.transform.affine_inverse() * (card.get_transform() * Vector2(0, 207))
  burrow.pose(clock, travel, release, edge, effects and not art)
  if effects:
    # The plume is launched once. The returning card cannot haul it back.
    var blast := Vector2.ZERO
    if release < Sand.DURATION:
      blast = Vector2(release_x - sway, LIFT * (travel - released_from) + 14 * impulse) / card.scale
    frame.pose(clock, pressure, travel, release, Transform2D(0, blast))
  hint.position = Vector2((size.x - hint.size.x) * 0.5, 18 if hand_size else size.y - hint.size.y - 18)
  var action := "上拖 / D  挣脱"
  if dragging:
    action = "松手挣脱" if travel > PLAY_AT else "继续上拖"
  hint.text = "1–4 / ↑ ↓  沙坑 %d     %s     S  %s     空格  %s     Tab  %s     H  %s     V  %s     R  重置" % [
    count, action, "常速" if slow else "慢放", "暂停" if automatic else "继续",
    "整牌" if art else "放大立绘", "整牌" if hand_size and not art else "手牌", "原版" if effects else "动效"]

func pull(point: Vector2) -> void:
  travel = clampf((origin.y - point.y) / LIFT, 0, 1)
  sway = clampf(point.x - origin.x, -115, 115)

func _input(event: InputEvent) -> void:
  if compare:
    return
  if hand_size and not art and event is InputEventMouseMotion:
    hovering = over_card(make_canvas_position_local(event.position))
  if not effects or art:
    return
  if event is InputEventMouseMotion and dragging:
    if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
      pull(make_canvas_position_local(event.position))
    else:
      cancel_drag()
  if event is InputEventMouseButton:
    if dragging and (event.button_index == MOUSE_BUTTON_RIGHT or event.canceled):
      cancel_drag()
    elif event.button_index == MOUSE_BUTTON_LEFT:
      var point := make_canvas_position_local(event.position)
      if event.pressed and over_card(point) and demo < 0 and release >= Sand.DURATION:
        origin = point + Vector2(-sway, travel * LIFT)
        dragging = true
        automatic = true
      elif not event.pressed and dragging:
        pull(point)
        if travel > PLAY_AT:
          play()
        else:
          cancel_drag()

func _unhandled_key_input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo():
    return
  if compare:
    if event.keycode == KEY_S:
      slow = not slow
    elif event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_R]:
      super._unhandled_key_input(event)
    return
  match event.keycode:
    KEY_D when not dragging and demo < 0 and release >= Sand.DURATION:
      demo = 0.0
      automatic = true
      effects = true
    KEY_ESCAPE when dragging or demo >= 0:
      cancel_drag()
    KEY_UP, KEY_DOWN:
      count = maxi(1, count + (1 if event.keycode == KEY_UP else -1))
    KEY_1, KEY_2, KEY_3, KEY_4:
      count = event.keycode - KEY_1 + 1
    KEY_TAB:
      cancel_drag()
      art = not art
    KEY_H:
      cancel_drag()
      art = false
      hovering = false
      hand_size = not hand_size
    KEY_S:
      slow = not slow
    _:
      if event.keycode == KEY_V:
        cancel_drag()
      if event.keycode == KEY_SPACE and dragging:
        return
      super._unhandled_key_input(event)
