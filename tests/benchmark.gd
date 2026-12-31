extends SceneTree

# Measure the exported overlay on the real card scene without starting a run.
# Advance animation in fixed steps but time actual rendered frames, not delta.
const CardPreview := preload("res://previewCode/shared/card_preview.gd")
const STEP := 1.0 / 60.0
const WARMUP := 30
const SAMPLES := 90
const CARDS := ["wither", "normality", "regret", "beckon", "slimed", "frantic_escape", "void", "burn", "dazed", "ascenders_bane", "toxic", "soot"]
const EVENTS := ["toxic_boil", "toxic_play", "bane_exhaust", "regret_tear", "soot_draw", "soot_hover", "soot_exhaust", "frantic_escape_drag", "frantic_escape_play"]
const MIX := ["dazed", "dazed", "dazed", "dazed", "dazed", "slimed", "slimed", "burn", "burn", "void"]
const MIX_NEW := ["regret_tear", "regret", "toxic_boil", "toxic_play", "bane_exhaust", "ascenders_bane", "dazed", "burn", "slimed", "void"]

var stage := CardPreview.new()
var scene: PackedScene
var cards: Array[Control] = []
var frames: Array[Node2D] = []
var actions: Array[String] = []
var wakes: Array[Node] = []
var results: Array[Dictionary] = []
var soot_focus := 0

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

func spawn(kind: String, slot: int) -> void:
  var id := kind
  match kind:
    "vanilla": id = "burn"
    "toxic_boil", "toxic_play": id = "toxic"
    "bane_exhaust": id = "ascenders_bane"
    "regret_tear": id = "regret"
    "soot_draw", "soot_hover", "soot_exhaust": id = "soot"
    "frantic_escape_drag", "frantic_escape_play": id = "frantic_escape"
  var card := stage.make_card(stage, id)
  card.position = Vector2(196 + 382 * (slot % 5), 275 + 534 * floorf(slot / 5.0))
  card.scale = Vector2.ONE * 0.87
  cards.append(card)
  if kind == "vanilla":
    return
  var f = scene.instantiate()
  card.get_node("%OverlayContainer").add_child(f)
  var sample := func(): return 5 if id == "regret" else (1 if id == "frantic_escape" else 2)
  if id == "soot":
    sample = func(): return soot_focus if kind == "soot_hover" else 0
  f.bind_card(id, card.get_node("%Portrait"), sample)
  f.set_process(false)
  f._process(0.0)
  frames.append(f)
  actions.append(kind)
  if kind in ["frantic_escape_drag", "frantic_escape_play"]:
    card.position.y = root.size.y - 209.0
    f.begin_drag()
    card.position.y -= 155.0
    f._process(0.0)
  if kind == "soot_exhaust":
    var host := Control.new()
    card.get_node("%CardVfxContainer").add_child(host)
    f.exhaust_from_hand(host,card)
    f.effect.burn.set_process(false)
  if kind == "bane_exhaust":
    # Simulate the card-local wrapping phase. No game scripts or particles.
    var vfx := Control.new()
    card.get_node("%CardVfxContainer").add_child(vfx)
    f.exhaust_from_hand(vfx)
    var wake = f.effect.wake
    wake.set_process(false)
    wakes.append(wake)

func animate(tick: int) -> void:
  # Stress the two particle waves on all copies together.
  soot_focus = int(tick % 98 < 45)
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
    f._process(STEP)
  for wake in wakes:
    wake._process(STEP)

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
    card.free()
  cards.clear()
  frames.clear()
  actions.clear()
  wakes.clear()
  await process_frame
