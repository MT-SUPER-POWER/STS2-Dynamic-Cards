extends Node2D

const Wither := preload("wither/wither_frame.gd")
const Normality := preload("normality/normality_frame.gd")
const Regret := preload("regret/regret_frame.gd")
const AscendersBane := preload("ascenders_bane/ascenders_bane_frame.gd")
const Beckon := preload("beckon/beckon_frame.gd")
const Slimed := preload("slimed/slimed_frame.gd")
const Escape := preload("frantic_escape/escape_frame.gd")
const VoidFrame := preload("void/void_frame.gd")
const StatusFrame := preload("status_frame.gd")
const Burn := preload("burn/burn_frame.gd")
const Toxic := preload("toxic/toxic_frame.gd")
const Dazed := preload("dazed/dazed_frame.gd")
const Soot := preload("soot/soot_frame.gd")
const Debris := preload("debris/debris_frame.gd")
const BadLuck := preload("bad_luck/bad_luck_frame.gd")
const Guilty := preload("guilty/guilty_frame.gd")
const DEFAULT_BOUNDS := Vector2(235.0, 285.0)
const CARD_BOUNDS := {
  "debris": Vector2(282.,321.),
  "bad_luck": Vector2(260.0, 310.0),
  "guilty": Vector2(238., 320.),
  "normality": Vector2(280.0, 320.0),
  "frantic_escape": Vector2(320.0, 340.0),
  "beckon": Vector2(260.0, 310.0),
  "regret": Vector2(280.0, 330.0),
  "slimed": Vector2(260.0, 330.0),
  "toxic": Vector2(260.0, 285.0),
}

var effect: Node2D
var surface: CanvasItem
var read_state: Callable
var read_focus: Callable
var bounds := DEFAULT_BOUNDS
var clock := 0.0
var age := 10.0
var state := -1
var until_sample := 0.0
var gaze := Vector2.ZERO
var dragging := false
var snapped := false
var drag_start_y := 0.0
var last_on_screen := false

func bind_card(kind: String, portrait: TextureRect, sample: Callable, show_frame := true,
    show_art := true, sample_focus := Callable(), card: Control = null) -> void:
  read_state = sample
  bounds = CARD_BOUNDS.get(kind, DEFAULT_BOUNDS)
  match kind:
    "guilty":
      effect = Guilty.new()
      read_focus = sample_focus
      add_child(effect)
      effect.bind_card(card,show_art,show_frame)
      surface = effect.painting
      if is_visible_in_tree() and _is_effectively_visible() and _is_on_screen():
        _present_guilty(0.)
      return
    "debris":
      effect = Debris.new()
      read_focus = sample_focus
      add_child(effect)
      effect.bind(card,show_art,show_frame)
      surface = effect.art
      return
    "bad_luck":
      effect = BadLuck.new()
      read_focus = sample_focus
      add_child(effect)
      effect.bind(card, show_art, show_frame)
      surface = null
      return
    "wither": effect = Wither.new()
    "normality": effect = Normality.new()
    "regret": effect = Regret.new()
    "ascenders_bane": effect = AscendersBane.new()
    "beckon": effect = Beckon.new()
    "slimed": effect = Slimed.new()
    "frantic_escape": effect = Escape.new()
    "void": effect = VoidFrame.new()
    "burn": effect = Burn.new()
    "toxic": effect = Toxic.new()
    "dazed": effect = Dazed.new()
    "soot": effect = Soot.new()
  if effect is Normality:
    effect.show_frame = show_frame
    effect.show_art = show_art
  elif effect is Wither:
    effect.show_frame = show_frame
    effect.visible = show_frame
    read_focus = sample_focus
    if show_art:
      surface = effect.bind_art(portrait)
    add_child(effect)
    _present_wither(0., true)
    return
  else:
    # With artwork off, never add a child to the game's (possibly reskinned) portrait.
    var layer: TextureRect
    if show_art:
      layer = TextureRect.new()
      layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
      layer.stretch_mode = portrait.stretch_mode
      layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
      portrait.add_child(layer)
      layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
      surface = layer
    effect.show_frame = show_frame
    effect.visible = show_frame
    if effect is Escape:
      add_child(effect)
      effect.configure(layer, portrait)
      return
    effect.bind(layer)
  add_child(effect)

func detach() -> void:
  set_process(false)
  read_state = Callable()
  read_focus = Callable()
  dragging = false
  last_on_screen = false
  hide()
  if effect is Guilty:
    effect.detach()
    surface = null
  if effect is Debris:
    effect.detach()
    surface = null
  if effect is BadLuck:
    effect.detach()
    surface = null
  if effect is AscendersBane or effect is Soot:
    effect.cancel_exhaust()
  if effect is Regret:
    effect.reset()
  if effect is Escape:
    effect.detach()
  if effect is Wither:
    effect.returned()
  if is_instance_valid(surface):
    surface.hide()
    surface.queue_free()

func escape_generated(delay: float) -> void:
  if effect is Escape and not is_queued_for_deletion():
    effect.arrive(clock, false, delay)

func card_drawn() -> void:
  if effect is Escape:
    effect.arrive(clock, true)
  elif effect is Wither:
    effect.drawn(clock)
    _present_wither(0., true)
  elif effect is Beckon:
    dragging = false
    effect.start(Beckon.Action.DRAW)
  elif effect is VoidFrame:
    age = 0.0
  elif effect is Soot:
    age = 0.0
    effect.drawn()

func status_triggered(travel := 0.25) -> void:
  if effect is BadLuck:
    age = 0.0
    effect.lift(travel)
    return
  if effect is Wither:
    effect.lift(clock, travel)
    _present_wither(0., true)
    return
  if effect is Beckon:
    effect.start(Beckon.Action.LIFT, travel)
    effect.pose(clock, effect.gaze, true)
    return
  if effect is Regret:
    age = 0.0
    # A draw can land after the last periodic sample, just before turn end.
    effect.lift(read_state.call())
    return
  if effect is StatusFrame or effect is AscendersBane:
    age = 0.0
    # The play-pile tween callback runs after _process. Draw the first
    # boiling clusters on that same frame, even in instant mode.
    if effect is Toxic:
      effect.present(clock, 0.0, 0.0, -1.0, true)

func beckon_revealed() -> void:
  if effect is Beckon:
    effect.start(Beckon.Action.REVEAL)

func beckon_played(travel := 0.25) -> void:
  if effect is Beckon:
    dragging = false
    effect.start(Beckon.Action.PLAY, travel)
    effect.pose(clock, effect.gaze, true)

func beckon_strike(travel := 0.25) -> void:
  if effect is Beckon:
    effect.start(Beckon.Action.STRIKE, travel)
    # The damage callback may arrive after this frame's _process in fast mode.
    effect.pose(clock, effect.gaze, true)

func regret_strike() -> void:
  if effect is Regret:
    age = 0.0
    effect.strike(read_state.call())

func regret_returned() -> void:
  if effect is Regret:
    effect.reset()
    until_sample = 0.0

func wither_strike() -> void:
  if effect is Wither:
    effect.hit(clock)
    _present_wither(0., true)

func wither_returned() -> void:
  if effect is Wither:
    effect.returned()
    _present_wither(0., true)

func bad_luck_strike(fast := false, instant := false) -> void:
  if effect is BadLuck and not is_queued_for_deletion():
    age = 0.0
    effect.strike(fast, instant)

func bad_luck_returned() -> void:
  if effect is BadLuck:
    effect.returned()

func bad_luck_sync_imprint() -> void:
  if effect is BadLuck and not is_queued_for_deletion():
    effect.sync_imprint()

func bad_luck_reloaded() -> void:
  if effect is BadLuck and not is_queued_for_deletion():
    effect.on_card_reloaded()

func bad_luck_fly(start_pos: Vector2, end_pos: Vector2, arc_dir: float,
    duration: float, speed: float, accel: float) -> bool:
  if effect is BadLuck and not is_queued_for_deletion():
    var took_over: bool = effect.begin_fly(start_pos, end_pos, arc_dir, duration, speed, accel)
    if took_over:
      age = 0.0
    return took_over
  return false

func _present_guilty(delta: float) -> void:
  until_sample -= delta
  if until_sample<=0.:
    state = read_state.call() if read_state.is_valid() else 5
    until_sample = .12
  effect.update(clock,delta,state,read_focus.is_valid() and read_focus.call())

func guilty_neighbors(in_hand: bool, left: CanvasItem, right: CanvasItem) -> void:
  if effect is Guilty: effect.neighbors(in_hand,left,right)

func guilty_reloaded() -> void:
  if effect is Guilty:
    effect.reload_chrome()
    until_sample = 0.

func guilty_defer() -> bool:
  if effect is Guilty: effect.defer_to_map()
  return guilty_waiting()

func guilty_waiting() -> bool:
  return effect is Guilty and effect.waiting and not is_queued_for_deletion()

func guilty_on_map(host: Control) -> Tween:
  if not effect is Guilty or is_queued_for_deletion(): return null
  var animation: Tween = effect.on_map(host)
  if animation: set_process(false)
  return animation

func _present_wither(delta: float, immediate := false) -> void:
  if not effect.is_node_ready() or is_queued_for_deletion():
    return
  until_sample -= delta
  if immediate or until_sample <= 0.:
    var value: int = read_state.call() if read_state.is_valid() else 0
    if state != value:
      age = 0. if state >= 0 and value > state else 10.
      state = value
    until_sample = .05
  effect.advance(clock, delta, state, age, read_focus.is_valid() and read_focus.call())

func toxic_played() -> void:
  if effect is Toxic and not effect.clearing and not is_queued_for_deletion():
    age = 0.0
    effect.present(clock, 0.0, Toxic.DURATION, 0.0, true)

func toxic_returned() -> void:
  if effect is Toxic:
    age = Toxic.DURATION
    effect.present(clock, 0.0, age, -1.0, true)

func soot_returned() -> void:
  if effect is Soot:
    effect.reset()

func normality_bound(bound: bool) -> void:
  if effect is Normality:
    effect.set_soulbound(bound)

func normality_left(hand: Node, shatter: bool) -> void:
  if effect is Normality:
    effect.leave(hand, shatter)

func normality_returned() -> void:
  if effect is Normality:
    effect.departed = false
    until_sample = 0.0

func exhaust_from_hand(vfx: Node, card: Control = null, shortened := false) -> void:
  if effect is AscendersBane:
    effect.begin_exhaust(vfx)
  elif effect is Soot:
    age = 0.0
    effect.ignite(card,vfx,true)
  elif effect is BadLuck and not is_queued_for_deletion():
    age = 0.0
    effect.begin_exhaust(vfx, shortened)

func exhaust_status(card: Control = null, vfx: Control = null, shortened := false) -> void:
  if effect is Soot:
    age = 0.0
    effect.ignite(card,vfx,false,shortened)

func debris_arrived(index: int, swarm: bool, delay: float) -> void:
  if effect is Debris and not is_queued_for_deletion():
    dragging = false
    age = 0.
    effect.enter(index,swarm,delay)

func debris_played() -> void:
  if effect is Debris and not is_queued_for_deletion():
    effect.play_confirmed()

func debris_exhaust(vfx: Control, fast: bool) -> void:
  if effect is Debris and not is_queued_for_deletion():
    effect.exhaust(vfx,fast)

func begin_drag() -> void:
  if effect is Debris:
    dragging = true
    effect.take()
    return
  if effect is Beckon:
    dragging = true
    drag_start_y = get_global_transform_with_canvas().origin.y
    effect.pull(0.0)
    return
  if not (effect is Slimed or effect is Escape) or is_zero_approx(global_transform.determinant()):
    return
  dragging = true
  snapped = false
  effect.begin_drag()

func finish_play(played: bool) -> void:
  if effect is Debris and not is_queued_for_deletion():
    dragging = false
    effect.release(played)
    return
  if effect is Beckon and not is_queued_for_deletion():
    dragging = false
    effect.pull(-1.0)
    return
  if effect is Escape and not is_queued_for_deletion():
    effect.release(played)
    dragging = false
    age = 0.0
    return
  if not effect is Slimed or is_queued_for_deletion():
    return
  effect.release(played, dragging)
  dragging = false
  age = 0.0
  snapped = played

func escape_played() -> void:
  if effect is Escape and not is_queued_for_deletion():
    age = 0.0
    effect.played()

func _is_effectively_visible() -> bool:
  var alpha := modulate.a
  if alpha <= 0.005:
    return false
  var node := get_parent()
  var depth := 0
  while node != null and depth < 4:
    if node is CanvasItem:
      alpha *= (node as CanvasItem).modulate.a
      if alpha <= 0.005:
        return false
    node = node.get_parent()
    depth += 1
  return true

func _is_on_screen() -> bool:
  if dragging or snapped or age < 2.5:
    return true
  var xform := get_global_transform_with_canvas()
  if is_zero_approx(xform.determinant()):
    return false
  if maxf(xform.x.length(), xform.y.length()) < 0.01:
    return false
  var ext := Vector2(
    absf(xform.x.x) * bounds.x + absf(xform.y.x) * bounds.y,
    absf(xform.x.y) * bounds.x + absf(xform.y.y) * bounds.y
  )
  return get_viewport_rect().grow_individual(ext.x, ext.y, ext.x, ext.y).has_point(xform.origin)

func _process(delta: float) -> void:
  if not is_visible_in_tree() or not effect:
    last_on_screen = false
    return
  clock += delta
  age += delta
  if not _is_effectively_visible():
    last_on_screen = false
    return
  last_on_screen = _is_on_screen()
  if not last_on_screen:
    return
  if effect is Guilty:
    _present_guilty(delta)
    return
  if effect is Debris:
    effect.update(delta, dragging or not effect.in_hand or not read_focus.is_valid() or read_focus.call())
    return
  if effect is BadLuck:
    effect.update(clock, delta, read_focus.is_valid() and read_focus.call(),
      get_viewport().get_mouse_position())
    return
  if effect is Wither:
    _present_wither(delta)
    return
  if effect is Slimed:
    effect.pose_in_hand(clock, delta, age, dragging, snapped)
    return
  if effect is VoidFrame:
    effect.pose(clock, age if age < VoidFrame.DURATION else -1.0, true)
    return
  if effect is Toxic:
    effect.present(clock, delta, age, age if effect.clearing else -1.0, true)
    return
  if effect is Soot:
    effect.present(clock, delta, read_state.is_valid() and read_state.call() == 1, true)
    return
  if effect is Beckon:
    if dragging:
      var rise := drag_start_y - get_global_transform_with_canvas().origin.y
      effect.pull(clampf(rise / (get_viewport_rect().size.y * 0.16), 0.0, 1.0))
    effect.present(clock, delta, get_viewport().get_mouse_position(),
      read_state.is_valid() and read_state.call() == 1, true)
    return
  if effect is StatusFrame:
    effect.pose(clock, age, true)
    return
  if effect is AscendersBane:
    var aim := Vector2.ZERO
    if not is_zero_approx(global_transform.determinant()):
      aim = AscendersBane.aim_at(get_local_mouse_position())
    gaze = gaze.lerp(aim, 1.0 - exp(-delta * 7.0))
    effect.pose(clock, gaze, age, true)
    return
  until_sample -= delta
  if until_sample <= 0.0:
    var value: int = read_state.call()
    if effect is Escape:
      effect.sample_cost()
    if value != state:
      if state >= 0:
        age = 0.0
      state = value
    until_sample = 0.05
  if effect is Escape:
    effect.update(clock, delta, state)
  elif effect is Regret:
    var aim := Vector2.ZERO
    if not is_zero_approx(global_transform.determinant()):
      aim = Regret.aim_at(get_local_mouse_position())
    effect.pose(clock, delta, state, aim, true)
  else:
    effect.pose(clock, state, age)
