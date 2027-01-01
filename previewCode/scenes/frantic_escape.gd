extends "res://previewCode/shared/single_card.gd"

const Sand := preload("res://Sts2DynamicCardsCode/frantic_escape/sand.gd")
const Burrow := preload("res://Sts2DynamicCardsCode/frantic_escape/burrow.gd")
const ARENA := "res://scenes/backgrounds/the_insatiable_boss/the_insatiable_boss_background.tscn"
const Discard := preload("res://previewCode/frantic_escape/sand_discard.gd")
const LIFT := 155.0
const PLAY_AT := 0.78
const COUNTS := [4, 2, 1, 1]
const TITLES := ["沙坑 4   ·   常态", "沙坑 2   ·   陷入", "沙坑 1   ·   露齿", "提牌   ·   扑咬 / 撤回"]
const COST_TITLES := ["1 费", "2 费", "3 费"]
const COMPARE_PERIOD := 4.8
const BITE_AT := 3.12
const LAYER_TITLES := ["仅卡面", "仅卡框", "卡面与卡框"]
@export var compare := false
@export var layers := false
@export var costs := false

class Sample:
  var view: Control
  var fx: Sand
  var label: Label
  var pit: Burrow

  func _init(target: Control, effect: Sand, caption: Label) -> void:
    view = target
    fx = effect
    label = caption

var samples: Array[Sample] = []
var frame := Sand.new()
var burrow := Burrow.new()
var detail: TextureRect
var surface: TextureRect
var arena: Control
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
var sand_demo := false
var discard: Discard
var launched := 0.
var pile: Sprite2D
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
  layers = layers or OS.get_cmdline_user_args().has("--layers")
  costs = not layers and (costs or OS.get_cmdline_user_args().has("--costs"))
  compare = layers or costs or compare or OS.get_cmdline_user_args().has("--compare")
  if costs:
    count = 2
  if compare:
    sync_flow(frame)
  surface = bind_art(card, frame)
  if costs:
    burrow.hide()
  else:
    burrow.bind(frame.worm, self)
  if compare:
    var titles := COST_TITLES if costs else (LAYER_TITLES if layers else TITLES)
    for i in range(titles.size() - 1):
      var view := make_card(self, "frantic_escape")
      var fx := Sand.new()
      view.get_node("%OverlayContainer").add_child(fx)
      var sample := Sample.new(view, fx, make_label(32, LABEL))
      sync_flow(fx)
      if layers:
        bind_art(view, fx, i == 1, i == 0)
        if i == 1:
          sample.pit = Burrow.new()
          add_child(sample.pit)
          move_child(sample.pit,view.get_index())
          sample.pit.bind(fx.worm, self)
      else:
        bind_art(view, fx)
      samples.append(sample)
    samples.append(Sample.new(card, frame, make_label(32, LABEL)))
    if not costs:
      samples.back().pit = burrow
    for i in samples.size():
      samples[i].label.text = titles[i]
      samples[i].view.get_node("%EnergyLabel").text = str(i+1) if costs else "1"
    _process(0)
    return
  detail = TextureRect.new()
  detail.texture = frame.artwork
  detail.mouse_filter = MOUSE_FILTER_IGNORE
  add_child(detail)
  detail.size = Vector2(1000, 760)
  get_window().focus_exited.connect(cancel_drag)
  _process(0)

# Keep the same starting wind and grit on every comparison card.
func sync_flow(fx: Sand) -> void:
  fx.lap_offset = .38
  fx.gusts = Sand.Gusts.new(1535)

func bind_art(view: Control, fx: Sand, use_frame := true, use_art := true) -> TextureRect:
  fx.bind(view.get_node("%EnergyIcon") if use_frame else null, use_art)
  var portrait: TextureRect = view.get_node("%Portrait")
  if use_art:
    portrait.texture = fx.artwork
    portrait.material = fx.wind
  return portrait

# Render the installed sandfall and floor only. Actors, UI and combat
# logic require a live run and are not part of this independent scene.
func toggle_arena() -> void:
  if arena:
    arena.visible = not arena.visible
    return
  assets.substitute_controls([
    "res://src/Core/Nodes/Rooms/NCombatBackground.cs",
    "res://src/Core/Nodes/Rooms/NCombatBackgroundLayer.cs",
    "res://src/Core/Debug/NBgLayerDebug.cs",
  ])
  var scene := load(ARENA) as PackedScene
  if not scene:
    return
  arena = scene.instantiate()
  add_child(arena)
  move_child(arena, 1)
  position_arena()
  resized.connect(position_arena)

func position_arena() -> void:
  arena.position = size*.5
  arena.scale = Vector2.ONE*maxf(size.x/1920.,size.y/1080.)

func compare_costs() -> void:
  var height := size.y - (72. if hint.visible else 0.)
  var zoom := minf(size.x/1560., height/710.)
  atmosphere.set_shader_parameter("phase", clock)
  pressure = pressure_for_count(count)
  for i in samples.size():
    var sample := samples[i]
    var x := size.x*(i+.5)/samples.size()
    sample.view.scale = Vector2.ONE*zoom
    sample.view.position = Vector2(x,height*.47)
    sample.label.position = sample.view.position+Vector2(0.,286.*zoom)-sample.label.size*.5
    sample.fx.pose(clock,pressure,0.,Sand.DURATION,Transform2D.IDENTITY,0.,i+1)
  hint.position = Vector2((size.x-hint.size.x)*.5,size.y-hint.size.y-18)
  hint.text = "1–4  沙坑 %d     B  战场     S  慢放     空格  暂停     R  重置" % count

func compare_states() -> void:
  # Keep the countdown references still. In layer mode all three
  # cards share the gesture, but only the two frame samples have pits.
  var height := size.y - (72.0 if hint.visible else 0.0)
  # Leave the outer orbit and the fourth card's lateral reach on screen.
  var zoom := minf(size.x / (1460. if layers else 1810.), height / 740.)
  var home := height * 0.5 + 16 * zoom
  # The countdown view starts with the hole open. Layer mode starts at creation.
  var period := COMPARE_PERIOD + (1.8 if layers else 0.)
  var cycle := clock + (0. if layers else 1.86)
  var beat := fposmod(cycle, period) - (1.8 if layers else .0)
  var accepted := floori(cycle / period) % 2 == 0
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
    var sample_pressure := 1. if layers else pressure_for_count(COUNTS[i])
    var sample_cost := 1
    var elapsed := Sand.DURATION
    var spray := Transform2D.IDENTITY
    if layers:
      var start := floorf(cycle / period) * period
      if not is_equal_approx(sample.fx.arrival_start, start):
        sample.fx.arrive(start, not accepted)
    if layers or sample.view == card:
      lift = travel
      elapsed = release
      var kick := 10.*sin(PI*smoothstep(.0,.26,elapsed))
      var offset := Vector2(sway, -106.*lift - kick)
      if sample.pit:
        sample.pit.scale = sample.view.scale
        sample.pit.position = sample.view.position + Vector2(0, 207 * zoom)
        sample.pit.pose(clock, lift, elapsed, offset, true)
      sample.view.position += offset * zoom
      if elapsed < Sand.DURATION:
        var x_at_kick := 12.*sin(BITE_AT*3.3)+18.*sin(BITE_AT*1.25)
        spray.origin = Vector2(x_at_kick, -106.) - offset
      var played := accepted and beat >= BITE_AT
      sample_cost = 2 if played else 1
      sample.view.get_node("%EnergyLabel").text = str(sample_cost)
      if played:
        sample_pressure = move_toward(sample_pressure, pressure_for_count(2), maxf(0., elapsed-.31)*1.5)
    sample.fx.pose(clock, sample_pressure, lift, elapsed, spray, sway/90.*lift, sample_cost)
  hint.position = Vector2((size.x - hint.size.x) * 0.5, size.y - hint.size.y - 18)
  var stage := "打出" if accepted else "撤回"
  if layers and beat < 0.:
    stage = "生成" if accepted else "抽入"
  hint.text = "%s  %s     B  战场     S  %s     空格  %s     R  重置" % [
    "三层同步" if layers else "第四张", stage, "常速" if slow else "慢放", "暂停" if automatic else "继续"]

func reset_demo() -> void:
  end_discard()
  frame.reset_arrival()
  art = false
  slow = false
  count = 2 if costs else 4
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
  if demo >= 0 and sand_demo:
    end_discard()
  dragging = false
  demo = -1.0

# P opts into a single simulated discard. Leave D, ordinary drags and
# the runtime card untouched. Both preflight poses use the same rig.
func show_discard() -> void:
  if not pile:
    pile = Sprite2D.new()
    pile.texture = load("res://images/packed/combat_ui/discard_pile.png")
    add_child(pile)
  Discard.field() # Prepare the shared grid before the kick.
  sand_demo = true
  art = false
  pile.show()

func end_discard() -> void:
  if discard:
    discard.restore()
    discard.queue_free()
    discard = null
  sand_demo = false
  if pile:
    pile.hide()
  card.modulate.a = 1.

func pose_discard() -> void:
  if not sand_demo:
    return
  pile.position = size - Vector2(81, 89)
  var age := clock - launched if demo < 0 else 0.
  var receive := sin(PI*smoothstep(Discard.LANDING.x,Discard.LANDING.y,age))
  pile.scale = Vector2.ONE * (80.+18.*receive) / pile.texture.get_size()
  pile.modulate = Color.WHITE + Color(.44,.33,.16,0.)*receive
  if demo >= 0:
    return
  if not discard:
    discard = Discard.new()
    add_child(discard)
    discard.start(card, frame)
  if age < Discard.FINISH:
    discard.advance(age, pile.position)
    return
  # The preview reuses one card. Fade it back in only after the last
  # sand has landed; resetting early must restore all three draw paths.
  discard.restore()
  card.modulate.a = smoothstep(Discard.FINISH,Discard.FINISH+.22,age)
  if card.modulate.a >= 1.:
    end_discard()

func play() -> void:
  dragging = false
  demo = -1.
  launched = clock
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
  if costs:
    compare_costs()
    return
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
  var impulse := 0. if sand_demo else sin(PI * smoothstep(0, 0.26, release))
  # v0.115.0 HandPosHelper and NPlayerHand.RefreshLayout, centre card of
  # a five-card hand. Let the actual viewport clip the lower half.
  var raised := hovering or dragging or demo >= 0.0 or release < 0.73 or travel > 0
  focus = move_toward(focus, 1.0 if raised else 0.0, delta * 7.5) if hand_size else 0.0
  var amount := smoothstep(0, 1, focus)
  var home := size.y - lerpf(50, 209, amount) if hand_size else size.y * 0.5 + 18
  card.position = Vector2(size.x * 0.5 + sway, home - LIFT * travel - 14 * impulse)
  card.scale = Vector2.ONE * (lerpf(0.8, 1.0, amount) if hand_size else 1.55)
  if sand_demo and not hand_size:
    # Leave headroom for the dust that travels up against the kick.
    card.scale -= Vector2.ONE*.16*travel
    card.position.y += 42.*travel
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
    if not sand_demo and release < Sand.DURATION:
      blast = Vector2(release_x - sway, LIFT * (travel - released_from) + 14 * impulse) / card.scale
    frame.pose(clock, pressure, travel, release, Transform2D(0, blast), sway/115.*travel, cost)
  pose_discard()
  hint.position = Vector2((size.x - hint.size.x) * 0.5, 18 if hand_size else size.y - hint.size.y - 18)
  if sand_demo:
    hint.text = "蹬地化沙     B  战场     S  %s     空格  %s     R  重置" % [
      "常速" if slow else "慢放", "暂停" if automatic else "继续"]
    return
  var action := "D  挣脱     P  化沙     ←/→  费用"
  if dragging:
    action = "松手挣脱" if travel > PLAY_AT else "继续上拖"
  hint.text = "1–4  沙坑 %d     G  生成     J  抽入     %s     B  战场     S  %s     空格  %s     Tab  %s     H  %s     V  %s     R  重置" % [
    count, action, "常速" if slow else "慢放", "暂停" if automatic else "继续",
    "整牌" if art else "放大立绘", "整牌" if hand_size and not art else "手牌", "原版" if effects else "动效"]

func pull(point: Vector2) -> void:
  travel = clampf((origin.y - point.y) / LIFT, 0, 1)
  sway = clampf(point.x - origin.x, -115, 115)

func _input(event: InputEvent) -> void:
  if compare or sand_demo:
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
  if event.keycode == KEY_B:
    toggle_arena()
    return
  if compare:
    if costs and event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
      count = event.keycode-KEY_1+1
    elif event.keycode == KEY_S:
      slow = not slow
    elif event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_R]:
      super._unhandled_key_input(event)
    return
  if sand_demo and event.keycode not in [KEY_R, KEY_SPACE, KEY_S, KEY_ESCAPE]:
    return
  match event.keycode:
    KEY_ESCAPE when sand_demo and discard != null:
      reset_demo()
    KEY_G, KEY_J when not dragging and demo < 0 and release >= Sand.DURATION:
      effects = true
      automatic = true
      frame.arrive(clock, event.keycode == KEY_J)
    KEY_D, KEY_P when not dragging and demo < 0 and release >= Sand.DURATION:
      if event.keycode == KEY_P:
        show_discard()
      demo = 0.0
      automatic = true
      effects = true
    KEY_ESCAPE when dragging or demo >= 0:
      cancel_drag()
    KEY_LEFT, KEY_RIGHT:
      cost = maxi(0,cost+(1 if event.keycode==KEY_RIGHT else -1))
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
