extends SceneTree

# Measure the exported overlay on the real card scene without starting a run.
# Advance animation in fixed steps but time actual rendered frames, not delta.
const CardPreview := preload("res://previewCode/shared/card_preview.gd")
const STEP := 1.0 / 60.0
const WARMUP := 30
const SAMPLES := 90
const CARDS := ["wither", "normality", "regret", "beckon", "slimed", "frantic_escape", "void", "burn", "dazed", "ascenders_bane", "toxic", "soot", "debris", "bad_luck", "guilty"]
const EVENTS := ["toxic_boil", "toxic_play", "bane_exhaust", "regret_tear", "soot_draw", "soot_hover", "soot_exhaust", "frantic_escape_drag", "frantic_escape_play", "debris_drag", "debris_exhaust", "bad_luck_hover", "bad_luck_shatter", "bad_luck_exhaust"]
const MIX := ["dazed", "dazed", "dazed", "dazed", "dazed", "slimed", "slimed", "burn", "burn", "void"]
const MIX_NEW := ["regret_tear", "regret", "toxic_boil", "toxic_play", "bane_exhaust", "ascenders_bane", "dazed", "burn", "slimed", "void"]

var stage := CardPreview.new()
var scene: PackedScene
var cards: Array[Control] = []
var frames: Array[Node2D] = []
var actions: Array[String] = []
var origins: Array[Vector2] = []
var hosts: Array[Node] = []
var wakes: Array[Node] = []
var carriers: Array[Node] = []
var results: Array[Dictionary] = []
var soot_focus := 0
var focus_active := false

func _initialize() -> void:
  run.call_deferred()

func run() -> void:
  root.add_child(stage)
  if DisplayServer.get_name() == "headless" or not stage.mount_game():
    push_error("Benchmark requires a real GPU and the installed game PCK.")
    quit(1)
    return
  if not ProjectSettings.load_resource_pack("res://dist/Sts2DynamicCards/Sts2DynamicCards.pck", true):
    push_error("Build the Mod before benchmarking.")
    quit(1)
    return
  scene = load("res://Sts2DynamicCards/frame.tscn")
  DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
  Engine.max_fps = 0
  await process_frame
  for count in [1, 2, 5, 10]:
    for kind in ["vanilla"] + CARDS + EVENTS:
      await measure(kind, count)
  await measure("mixed", 10)
  await measure("mixed_v04", 10)
  var summary := {
    "gpu": RenderingServer.get_video_adapter_name(),
    "driver": RenderingServer.get_current_rendering_driver_name(),
    "resolution": str(root.size),
    "warmup": WARMUP, "samples": SAMPLES, "results": results,
  }
  var file := FileAccess.open("res://dist/benchmark.json", FileAccess.WRITE)
  file.store_string(JSON.stringify(summary, "  "))
  file.close()
  print("BENCHMARK PASS ", results.size(), " cases on ", summary.gpu, " ", summary.resolution)
  quit()

func _card_id(kind: String) -> String:
  match kind:
    "vanilla": return "burn"
    "toxic_boil", "toxic_play": return "toxic"
    "bane_exhaust": return "ascenders_bane"
    "regret_tear": return "regret"
    "soot_draw", "soot_hover", "soot_exhaust": return "soot"
    "frantic_escape_drag", "frantic_escape_play": return "frantic_escape"
    "debris_drag", "debris_exhaust": return "debris"
    "bad_luck_hover", "bad_luck_shatter", "bad_luck_exhaust": return "bad_luck"
  return kind

func _state_sampler(id: String, kind: String) -> Callable:
  if id == "guilty":
    return func(): return 5
  if id == "soot":
    return func(): return soot_focus if kind == "soot_hover" else 0
  return func(): return 5 if id == "regret" else (1 if id == "frantic_escape" else 2)

func _focus_sampler(_id: String, kind: String) -> Callable:
  match kind:
    "bad_luck_hover":
      return func(): return focus_active
    _:
      return Callable()

func _make_exhaust_host(card: Control, at: Vector2) -> Control:
  var vfx := Control.new()
  vfx.position = at
  stage.add_child(vfx)
  var output := SubViewportContainer.new()
  output.name = "SubViewportContainer"
  output.position = Vector2(-256.0, -256.0)
  output.size = Vector2(512.0, 512.0)
  var viewport := SubViewport.new()
  viewport.name = "SubViewport"
  viewport.size = Vector2i(512, 512)
  viewport.transparent_bg = true
  var dust := Node2D.new()
  dust.name = "vfx_container"
  vfx.add_child(output)
  output.add_child(viewport)
  vfx.add_child(dust)
  card.reparent(viewport, false)
  card.position = Vector2(256.0, 256.0)
  hosts.append(vfx)
  return vfx

func _prepare_action(kind: String, card: Control, f: Node2D, slot: int) -> void:
  match kind:
    "frantic_escape_drag", "frantic_escape_play":
      card.position.y = root.size.y - 209.0
      f.begin_drag()
      card.position.y -= 155.0
      f._process(0.0)
    "soot_exhaust":
      var host := Control.new()
      card.get_node("%CardVfxContainer").add_child(host)
      f.exhaust_from_hand(host, card)
      f.effect.burn.set_process(false)
    "bane_exhaust":
      # Simulate the card-local wrapping phase. No game scripts or particles.
      var vfx := Control.new()
      card.get_node("%CardVfxContainer").add_child(vfx)
      f.exhaust_from_hand(vfx)
      var wake = f.effect.wake
      wake.set_process(false)
      wakes.append(wake)
    "debris_drag":
      card.position.y -= 90.0
      origins[slot] = card.position
      f.begin_drag()
      f._process(0.0)
    "debris_exhaust":
      var rest := card.position
      f.begin_drag()
      card.position = rest + Vector2(56.0, -169.0)
      f.finish_play(true)
      f.debris_played()
      var vfx := _make_exhaust_host(card, rest)
      f.debris_exhaust(vfx, false)
      f.effect.burn.set_process(false)
    "bad_luck_exhaust":
      var vfx := Control.new()
      var mask := Control.new()
      mask.name = "card_mask"
      var puff := Node2D.new()
      puff.name = "vfx_particles"
      vfx.add_child(mask)
      vfx.add_child(puff)
      card.get_node("%CardVfxContainer").add_child(vfx)
      f.exhaust_from_hand(vfx, card, false)

func spawn(kind: String, slot: int) -> void:
  var id := _card_id(kind)
  var card := stage.make_card(stage, id)
  card.position = Vector2(196 + 382 * (slot % 5), 275 + 534 * floorf(slot / 5.0))
  card.scale = Vector2.ONE * 0.87
  cards.append(card)
  origins.append(card.position)
  if kind == "vanilla":
    return
  var f = scene.instantiate()
  card.get_node("%OverlayContainer").add_child(f)
  f.bind_card(id, card.get_node("%Portrait"), _state_sampler(id, kind), true, true, _focus_sampler(id, kind), card)
  f.set_process(false)
  f._process(0.0)
  frames.append(f)
  actions.append(kind)
  _prepare_action(kind, card, f, slot)

func animate(tick: int) -> void:
  # Stress the two particle waves on all copies together.
  soot_focus = int(tick % 98 < 45)
  focus_active = tick % 98 < 45
  for i in frames.size():
    var f = frames[i]
    match actions[i]:
      "soot_draw":
        if tick % 60 == 0: f.card_drawn()
      "soot_exhaust":
        # Cover the burn front, sparks and residual smoke in the sample.
        # The actual hand VFX freezes its viewport after ~0.2 seconds.
        f.effect.burn.advance(STEP * .55)
      "toxic_boil", "burn", "dazed":
        if tick % 54 == 0: f.status_triggered()
      "toxic_play":
        if tick % 24 == 0: f.toxic_played()
        if tick % 24 == 22: f.toxic_returned()
      "void":
        if tick % 60 == 0: f.card_drawn()
      "regret_tear":
        if tick % 48 == 0: f.status_triggered()
        if tick % 48 == 12: f.regret_strike()
        if tick % 48 == 44: f.regret_returned()
      "frantic_escape_play":
        if tick % 36 == 0:
          f.begin_drag()
          if f.effect:
            f.effect.lift = 1.0
          f.escape_played()
          f.finish_play(true)
      "debris_drag":
        # Shake lifted hand cards side-to-side to exercise inertia, springs,
        # pressure gauge spikes, heat glow and impact sparks.
        cards[i].position.x = origins[i].x + sin(tick * 0.38) * 52.0
      "debris_exhaust":
        # Cover peak ablation, rock peel and screw disintegration in the sample.
        f.effect.burn.advance(STEP * 0.5)
      "bad_luck_shatter":
        # Cycle turn-end lift recoil, crack spread, and 3D discard shatter flight.
        if tick % 78 == 0: f.status_triggered(0.25)
        if tick % 78 == 12: f.bad_luck_strike(false, false)
        if tick % 78 == 74: f.bad_luck_returned()
      "bad_luck_exhaust":
        # Anticipation runs during warmup (allowing MirrorCache to finish baking
        # before reparenting), then hands off falling 3D shards to ExhaustCarrier.
        if tick == 24:
          var carrier = f.effect._exhaust_carrier
          if is_instance_valid(carrier):
            var vfx := carrier.get_parent() as Control
            if is_instance_valid(vfx):
              vfx.reparent(stage, false)
              vfx.position = origins[i]
              vfx.scale = cards[i].scale
              cards[i].hide()
              hosts.append(vfx)
            carrier.set_process(false)
            carriers.append(carrier)
    f._process(STEP)
  for wake in wakes:
    wake._process(STEP)
  for carrier in carriers:
    if is_instance_valid(carrier):
      carrier._process(STEP * 0.35)

func measure(kind: String, count: int) -> void:
  for i in count:
    var item: String = MIX[i] if kind == "mixed" else (MIX_NEW[i] if kind == "mixed_v04" else kind)
    spawn(item, i)
  var costs := PackedFloat64Array()
  var counters := Vector3.ZERO
  var cpu_us := 0
  var last := Time.get_ticks_usec()
  for tick in WARMUP + SAMPLES:
    var begin := Time.get_ticks_usec()
    animate(tick)
    var cost := Time.get_ticks_usec() - begin
    await RenderingServer.frame_post_draw
    var now := Time.get_ticks_usec()
    if tick >= WARMUP:
      cpu_us += cost
      costs.append((now - last) / 1000.0)
      counters += Vector3(
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
    last = now
  costs.sort()
  var mean := 0.0
  for cost in costs:
    mean += cost / SAMPLES
  counters /= SAMPLES
  var p95 := costs[ceili(SAMPLES * 0.95) - 1]
  results.append({
    "case": kind, "count": count, "mean_ms": mean, "median_ms": costs[SAMPLES >> 1],
    "p95_ms": p95, "fps": 1000.0 / mean, "cpu_us": float(cpu_us) / SAMPLES,
    "draw_calls": counters.x, "primitives": counters.y, "objects": counters.z,
  })
  print("BENCH %s x%d   %.2f ms   P95 %.2f ms   %.1f FPS" % [kind, count, mean, p95, 1000.0 / mean])
  for f in frames:
    f.call("detach")
  for card in cards:
    if is_instance_valid(card):
      card.free()
  for host in hosts:
    if is_instance_valid(host):
      host.free()
  cards.clear()
  frames.clear()
  actions.clear()
  origins.clear()
  hosts.clear()
  wakes.clear()
  carriers.clear()
  await process_frame
