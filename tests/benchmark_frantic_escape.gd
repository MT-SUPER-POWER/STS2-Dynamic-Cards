extends SceneTree

# Targeted scenario benchmark for Sandworm (TheInsatiable) + FranticEscape.
# Measures the unmodified released v0.7.2 overlay against real SlayTheSpire2.pck
# assets on D3D12 Forward+. Does not modify runtime mod files or game state.
const CardPreview := preload("res://previewCode/shared/card_preview.gd")
const STEP := 1.0 / 60.0
const WARMUP := 30
const SAMPLES := 90
const PLAY_CYCLE := 36
const LIFT_PX := 155.0
const HAND_SCALE := 0.87
const BG_SCENE := "res://scenes/backgrounds/the_insatiable_boss/the_insatiable_boss_background.tscn"
const BG_SCRIPTS := [
  "res://src/Core/Nodes/Rooms/NCombatBackground.cs",
  "res://src/Core/Nodes/Rooms/NCombatBackgroundLayer.cs",
  "res://src/Core/Debug/NBgLayerDebug.cs",
]

var stage := CardPreview.new()
var card_root := Control.new()
var scene: PackedScene
var cards: Array[Control] = []
var frames: Array[Node2D] = []
var results: Array[Dictionary] = []
var cold_start: Dictionary = {}
var lifecycle: Dictionary = {}
var part_e_status := "not_run"
var bg_node: Node = null
var active_sandpit := 4
var live_count := 4

func _initialize() -> void:
  run.call_deferred()

func run() -> void:
  root.add_child(stage)
  if DisplayServer.get_name() == "headless" or not stage.assets.mount(
    stage.assets.find_game_pack(),
    stage.CARD_SCRIPTS + BG_SCRIPTS
  ):
    push_error("Benchmark requires a real GPU and the installed game PCK.")
    quit(1)
    return
  stage.mounted = true
  stage.deck = load("res://scenes/cards/card.tscn")
  stage.strings = JSON.parse_string(FileAccess.get_file_as_string("res://localization/zhs/cards.json"))
  stage.keywords = JSON.parse_string(FileAccess.get_file_as_string("res://localization/zhs/card_keywords.json"))
  if not ProjectSettings.load_resource_pack("res://dist/Sts2DynamicCards/Sts2DynamicCards.pck", true):
    push_error("Build the Mod before benchmarking.")
    quit(1)
    return
  scene = load("res://Sts2DynamicCards/frame.tscn")
  card_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
  card_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
  stage.add_child(card_root)
  DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
  Engine.max_fps = 0
  await process_frame

  # Cold-start vs warm bind timing (must run before any frantic_escape instance).
  await measure_cold_start()

  # Part A: Vanilla & reference baseline (same D3D12 process).
  for n in [1, 3, 6, 10]:
    await measure("vanilla_x%d" % n, "A_baseline", n, {"kind": "frantic_escape", "vanilla": true, "layout": "grid"})
  for ref_id in ["dazed", "wither", "burn"]:
    for n in [6, 10]:
      await measure("ref_%s_x%d" % [ref_id, n], "A_reference", n, {"kind": ref_id, "layout": "grid"})

  # Part B: Sandpit countdown progression (4 -> 2 -> 1).
  for n in [1, 3, 6, 10]:
    await measure("sandpit_4_idle_x%d" % n, "B_countdown", n, {"kind": "frantic_escape", "sandpit": 4, "layout": "grid"})
  for n in [1, 3, 6, 10]:
    await measure("sandpit_2_quicksand_x%d" % n, "B_countdown", n, {"kind": "frantic_escape", "sandpit": 2, "layout": "grid"})
  for n in [1, 3, 6, 10]:
    await measure("sandpit_1_teeth_x%d" % n, "B_countdown", n, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid"})

  # Part C: Interactive last-turn sandworm combat scenarios (Sandpit = 1).
  await measure("sandpit_1_hand_idle_x1", "C_interactive", 1, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand"})
  await measure("sandpit_1_hand_idle_x3", "C_interactive", 3, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand"})
  await measure("sandpit_1_hand_idle_x6", "C_interactive", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand"})
  await measure("sandpit_1_hand_drag_1_of_1", "C_interactive", 1, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 1})
  await measure("sandpit_1_hand_drag_1_of_3", "C_interactive", 3, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 1})
  await measure("sandpit_1_hand_drag_1_of_6", "C_interactive", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 1})
  await measure("sandpit_1_drag_all_x3", "C_interactive", 3, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 3})
  await measure("sandpit_1_drag_all_x6", "C_interactive", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 6})
  await measure("sandpit_1_play_1_of_1", "C_interactive", 1, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 1})
  await measure("sandpit_1_play_1_of_3", "C_interactive", 3, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 1})
  await measure("sandpit_1_play_1_of_6", "C_interactive", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 1})
  await measure("sandpit_1_play_all_x6", "C_interactive", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 6})
  await measure("sandpit_1_pile_preview_x6", "C_interactive", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "pile"})

  # Part D: Layer & sub-component attribution (Sandpit = 1, x6).
  await measure("ablation_both_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid", "show_frame": true, "show_art": true})
  await measure("ablation_frame_only_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid", "show_frame": true, "show_art": false})
  await measure("ablation_art_only_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid", "show_frame": false, "show_art": true})
  await measure("ablation_art_only_drag_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "show_frame": false, "show_art": true, "drag_count": 6})
  await measure("ablation_no_dunes_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid", "show_frame": true, "show_art": false, "hide_dunes": true})
  await measure("ablation_no_grains_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid", "show_frame": true, "show_art": false, "hide_grains": true})
  await measure("ablation_no_socket_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "grid", "show_frame": true, "show_art": false, "hide_socket": true})
  await measure("ablation_drag_no_burrow_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 6, "hide_burrow": true, "hide_foreground": true})
  await measure("ablation_drag_no_pit_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 6, "hide_pit": true})
  await measure("ablation_drag_no_foreground_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 6, "hide_foreground": true})
  await measure("ablation_drag_no_burrow_body_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 6, "hide_burrow": true})
  await measure("ablation_play_no_cloud_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 6, "hide_cloud": true})
  await measure("ablation_play_no_burrow_x6", "D_ablation", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 6, "hide_burrow": true, "hide_foreground": true})

  # Part E: Vanilla Sandworm boss background stacking.
  await run_part_e()

  # Part F: Lifecycle, state-transition & leak / stuck-state verification.
  await run_part_f()

  var summary := {
    "gpu": RenderingServer.get_video_adapter_name(),
    "driver": RenderingServer.get_current_rendering_driver_name(),
    "resolution": str(root.size),
    "warmup": WARMUP,
    "samples": SAMPLES,
    "step_s": STEP,
    "cold_start": cold_start,
    "part_e_status": part_e_status,
    "lifecycle": lifecycle,
    "results": results,
  }
  var file := FileAccess.open("res://dist/benchmark-frantic-escape.json", FileAccess.WRITE)
  file.store_string(JSON.stringify(summary, "  "))
  file.close()
  print("BENCHMARK PASS ", results.size(), " cases on ", summary.gpu, " ", summary.resolution,
    " | cold_bind=", "%.2f" % cold_start.cold_bind_ms, "ms warm_bind=", "%.2f" % cold_start.warm_bind_ms,
    "ms | part_e=", part_e_status, " | lifecycle_ok=", lifecycle.ok)
  quit()

func measure_cold_start() -> void:
  var c1 := stage.make_card(card_root, "frantic_escape")
  c1.position = Vector2(960, 540)
  c1.scale = Vector2.ONE * HAND_SCALE
  var f1 = scene.instantiate()
  c1.get_node("%OverlayContainer").add_child(f1)
  var t0 := Time.get_ticks_usec()
  f1.bind_card("frantic_escape", c1.get_node("%Portrait"), func(): return 1, true, true)
  var t1 := Time.get_ticks_usec()
  f1.set_process(false)
  f1._process(0.0)
  await RenderingServer.frame_post_draw
  var t2 := Time.get_ticks_usec()

  var c2 := stage.make_card(card_root, "frantic_escape")
  c2.position = Vector2(1300, 540)
  c2.scale = Vector2.ONE * HAND_SCALE
  var f2 = scene.instantiate()
  c2.get_node("%OverlayContainer").add_child(f2)
  var t3 := Time.get_ticks_usec()
  f2.bind_card("frantic_escape", c2.get_node("%Portrait"), func(): return 1, true, true)
  var t4 := Time.get_ticks_usec()
  f2.set_process(false)
  f2._process(0.0)
  await RenderingServer.frame_post_draw
  var t5 := Time.get_ticks_usec()

  var worm_ok := false
  if f1.effect and f1.effect.worm:
    worm_ok = f1.effect.worm.lip != null and f1.effect.worm.teeth != null and f1.effect.worm.forearm != null and f1.effect.worm.finger != null
  cold_start = {
    "cold_bind_ms": (t1 - t0) / 1000.0,
    "cold_first_frame_ms": (t2 - t1) / 1000.0,
    "cold_total_ms": (t2 - t0) / 1000.0,
    "warm_bind_ms": (t4 - t3) / 1000.0,
    "warm_first_frame_ms": (t5 - t4) / 1000.0,
    "warm_total_ms": (t5 - t3) / 1000.0,
    "worm_textures_ok": worm_ok,
  }
  print("COLD_START bind=%.2fms first_frame=%.2fms total=%.2fms | WARM bind=%.2fms first_frame=%.2fms | worm_ok=%s" % [
    cold_start.cold_bind_ms, cold_start.cold_first_frame_ms, cold_start.cold_total_ms,
    cold_start.warm_bind_ms, cold_start.warm_first_frame_ms, str(worm_ok)
  ])
  for f in [f1, f2]:
    f.call("detach")
  for c in [c1, c2]:
    c.free()
  await process_frame

func layout_position(layout: String, slot: int, total: int) -> Vector2:
  var vp := root.size
  match layout:
    "hand":
      var x := vp.x * 0.5
      if total > 1:
        var span := minf(1350.0, 260.0 * (total - 1))
        x = (vp.x - span) * 0.5 + span * float(slot) / float(total - 1)
      return Vector2(x, vp.y - 209.0)
    "pile":
      # Clustered overlapping preview simulating LiquifyMove / pile inspect.
      var col := slot % 3
      var row := floori(slot / 3.0)
      return Vector2(vp.x * 0.5 + (col - 1) * 165.0, vp.y * 0.5 + (row - 0.5) * 210.0)
    _:
      return Vector2(196 + 382 * (slot % 5), 275 + 534 * floorf(slot / 5.0))

func spawn_case(count: int, cfg: Dictionary) -> Array[Vector2]:
  var kind: String = cfg.get("kind", "frantic_escape")
  var vanilla: bool = cfg.get("vanilla", false)
  var layout: String = cfg.get("layout", "grid")
  var show_frame: bool = cfg.get("show_frame", true)
  var show_art: bool = cfg.get("show_art", true)
  var card_scale := 0.80 if layout == "pile" else HAND_SCALE
  var rest_positions: Array[Vector2] = []
  active_sandpit = int(cfg.get("sandpit", 4))
  for i in count:
    var card := stage.make_card(card_root, kind)
    var pos := layout_position(layout, i, count)
    card.position = pos
    card.scale = Vector2.ONE * card_scale
    cards.append(card)
    rest_positions.append(pos)
    if vanilla:
      continue
    var f = scene.instantiate()
    card.get_node("%OverlayContainer").add_child(f)
    var sample := func(): return active_sandpit if kind == "frantic_escape" else 2
    f.bind_card(kind, card.get_node("%Portrait"), sample, show_frame, show_art)
    f.set_process(false)
    f._process(0.0)
    frames.append(f)
    apply_static_ablations(f, cfg)
  return rest_positions

func apply_static_ablations(f: Node2D, cfg: Dictionary) -> void:
  var eff = f.effect
  if not eff or not cfg.get("kind", "") == "frantic_escape":
    return
  if cfg.get("hide_dunes", false):
    for child in eff.get_children():
      if child is MeshInstance2D and child.material == eff.dunes:
        child.hide()
  if cfg.get("hide_grains", false) and is_instance_valid(eff.grains):
    eff.grains.hide()
  if cfg.get("hide_socket", false) and is_instance_valid(eff.socket):
    eff.socket.hide()
  if cfg.get("hide_pit", false) and is_instance_valid(eff.burrow):
    for child in eff.burrow.get_children():
      if child is ColorRect:
        child.hide()

func apply_dynamic_ablations(f: Node2D, cfg: Dictionary) -> void:
  var eff = f.effect
  if not eff:
    return
  if cfg.get("hide_burrow", false) and is_instance_valid(eff.burrow):
    eff.burrow.hide()
  if cfg.get("hide_foreground", false) and is_instance_valid(eff.burrow) and is_instance_valid(eff.burrow.foreground):
    eff.burrow.foreground.hide()
  if cfg.get("hide_cloud", false) and is_instance_valid(eff.cloud):
    eff.cloud.hide()

func clear_case() -> void:
  for f in frames:
    if is_instance_valid(f):
      f.call("detach")
  for card in cards:
    if is_instance_valid(card):
      card.free()
  cards.clear()
  frames.clear()

func measure(case_name: String, group: String, count: int, cfg: Dictionary) -> void:
  var kind: String = cfg.get("kind", "frantic_escape")
  var drag_count: int = cfg.get("drag_count", 0)
  var play_count: int = cfg.get("play_count", 0)
  var rest_positions := spawn_case(count, cfg)

  # Prime dragged cards into lifted position so anchor/edge match in-game drag.
  for i in mini(drag_count, frames.size()):
    frames[i].begin_drag()
    cards[i].position = rest_positions[i] + Vector2(0, -LIFT_PX)
    frames[i]._process(STEP)

  var costs := PackedFloat64Array()
  var counters := Vector3.ZERO
  var cpu_us := 0
  var sanity := {
    "burrow_visible_ticks": 0,
    "fg_visible_ticks": 0,
    "cloud_visible_ticks": 0,
    "max_burrow_strength": 0.0,
    "max_burrow_reach": 0.0,
    "pressure_at_start": -1.0,
  }
  var last := Time.get_ticks_usec()
  for tick in WARMUP + SAMPLES:
    var begin := Time.get_ticks_usec()
    for i in frames.size():
      var f = frames[i]
      if i < play_count:
        var phase_tick := tick % PLAY_CYCLE
        if phase_tick == 0:
          cards[i].position = rest_positions[i]
          f.begin_drag()
          cards[i].position = rest_positions[i] + Vector2(0, -LIFT_PX)
          if f.effect:
            f.effect.lift = 1.0
          f.escape_played()
          f.finish_play(true)
      elif kind in ["dazed", "burn"] and tick % 54 == 0:
        f.status_triggered()
      f._process(STEP)
      apply_dynamic_ablations(f, cfg)
    var cost := Time.get_ticks_usec() - begin
    if tick >= WARMUP and kind == "frantic_escape" and not frames.is_empty():
      var eff = frames[0].effect
      if eff:
        if tick == WARMUP:
          sanity.pressure_at_start = eff.danger
        if is_instance_valid(eff.burrow) and eff.burrow.visible:
          sanity.burrow_visible_ticks += 1
          sanity.max_burrow_strength = maxf(sanity.max_burrow_strength, eff.burrow.strength)
          sanity.max_burrow_reach = maxf(sanity.max_burrow_reach, eff.burrow.reach)
        if is_instance_valid(eff.burrow) and is_instance_valid(eff.burrow.foreground) and eff.burrow.foreground.visible:
          sanity.fg_visible_ticks += 1
        if is_instance_valid(eff.cloud) and eff.cloud.visible:
          sanity.cloud_visible_ticks += 1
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
  for c in costs:
    mean += c / SAMPLES
  counters /= SAMPLES
  var p95 := costs[ceili(SAMPLES * 0.95) - 1]
  var max_ms := costs[SAMPLES - 1]
  var median := costs[SAMPLES >> 1]

  # Assert active visual paths for unablated interactive cases.
  if drag_count > 0 and not cfg.get("hide_burrow", false) and not cfg.get("hide_foreground", false) and cfg.get("show_frame", true):
    if sanity.burrow_visible_ticks < SAMPLES or sanity.fg_visible_ticks < SAMPLES:
      push_error("ASSERT FAILED %s: burrow_vis=%d/%d fg_vis=%d/%d" % [
        case_name, sanity.burrow_visible_ticks, SAMPLES, sanity.fg_visible_ticks, SAMPLES
      ])
    if sanity.max_burrow_strength <= 0.9 or sanity.max_burrow_reach <= 0.9:
      push_error("ASSERT FAILED %s: strength=%.3f reach=%.3f" % [
        case_name, sanity.max_burrow_strength, sanity.max_burrow_reach
      ])
  if play_count > 0 and not cfg.get("hide_cloud", false) and cfg.get("show_frame", true):
    if sanity.cloud_visible_ticks == 0:
      push_error("ASSERT FAILED %s: cloud was never visible during play burst" % case_name)

  results.append({
    "case": case_name,
    "group": group,
    "count": count,
    "mean_ms": mean,
    "median_ms": median,
    "p95_ms": p95,
    "max_ms": max_ms,
    "fps": 1000.0 / mean,
    "cpu_us": float(cpu_us) / SAMPLES,
    "draw_calls": counters.x,
    "primitives": counters.y,
    "objects": counters.z,
    "sanity": sanity,
  })
  print("BENCH [%s] %s  mean=%.2fms med=%.2fms p95=%.2fms max=%.2fms  %.1fFPS  cpu=%.0fus  dc=%.0f prim=%.0f obj=%.0f" % [
    group, case_name, mean, median, p95, max_ms, 1000.0 / mean, float(cpu_us) / SAMPLES,
    counters.x, counters.y, counters.z
  ])
  clear_case()
  await process_frame

func run_part_e() -> void:
  if not ResourceLoader.exists(BG_SCENE):
    part_e_status = "skipped_missing_scene"
    print("PART_E skipped: missing ", BG_SCENE)
    return
  var packed := load(BG_SCENE) as PackedScene
  if not packed:
    part_e_status = "skipped_load_failed"
    print("PART_E skipped: failed to load ", BG_SCENE)
    return
  bg_node = packed.instantiate()
  if not bg_node:
    part_e_status = "skipped_instantiate_failed"
    print("PART_E skipped: failed to instantiate ", BG_SCENE)
    return
  stage.add_child(bg_node)
  stage.move_child(bg_node, 0)
  part_e_status = "ok"
  await process_frame
  await measure("boss_bg_only", "E_boss_bg", 0, {"kind": "frantic_escape", "vanilla": true})
  await measure("boss_bg_vanilla_x6", "E_boss_bg", 6, {"kind": "frantic_escape", "vanilla": true, "layout": "hand"})
  await measure("boss_bg_sandpit_4_x6", "E_boss_bg", 6, {"kind": "frantic_escape", "sandpit": 4, "layout": "hand"})
  await measure("boss_bg_sandpit_1_x6", "E_boss_bg", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand"})
  await measure("boss_bg_sandpit_1_drag_1_of_6", "E_boss_bg", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "drag_count": 1})
  await measure("boss_bg_sandpit_1_play_1_of_6", "E_boss_bg", 6, {"kind": "frantic_escape", "sandpit": 1, "layout": "hand", "play_count": 1})
  bg_node.free()
  bg_node = null
  await process_frame

func run_part_f() -> void:
  await process_frame
  var start_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
  var start_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
  var countdown_ok := true
  var cancel_stuck := 0
  var play_stuck := 0
  var cycles := 200

  for i in cycles:
    var card := stage.make_card(card_root, "frantic_escape")
    var rest := Vector2(root.size.x * 0.5, root.size.y - 209.0)
    card.position = rest
    card.scale = Vector2.ONE * HAND_SCALE
    live_count = 4
    var f = scene.instantiate()
    card.get_node("%OverlayContainer").add_child(f)
    f.bind_card("frantic_escape", card.get_node("%Portrait"), func(): return live_count, true, true)
    f.set_process(false)
    f._process(0.0)
    # 1. Sandpit countdown 4 -> 3 -> 2 -> 1 -> fallback 4.
    for c in [4, 3, 2, 1, 4]:
      live_count = c
      for s in 10:
        f._process(0.1)
    if absf(f.effect.danger - 0.0) > 0.05:
      countdown_ok = false
    # 2. Drag cancel -> burrow & foreground must hide after 30 frames.
    f.begin_drag()
    card.position = rest + Vector2(0, -LIFT_PX)
    f._process(STEP)
    f.finish_play(false)
    card.position = rest
    for s in 30:
      f._process(STEP)
    if f.effect.burrow.visible or f.effect.burrow.foreground.visible:
      cancel_stuck += 1
    # 3. Drag play -> burrow, foreground & cloud must hide after 70 frames.
    f.begin_drag()
    card.position = rest + Vector2(0, -LIFT_PX)
    f._process(STEP)
    f.escape_played()
    f.finish_play(true)
    for s in 70:
      f._process(STEP)
    if f.effect.burrow.visible or f.effect.burrow.foreground.visible or f.effect.cloud.visible:
      play_stuck += 1
    # 4. Detach & free.
    f.call("detach")
    card.free()
    if i % 20 == 19:
      await process_frame

  await process_frame
  await process_frame
  var end_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
  var end_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
  var delta_nodes := end_nodes - start_nodes
  var delta_orphans := end_orphans - start_orphans
  var ok := countdown_ok and cancel_stuck == 0 and play_stuck == 0 and delta_nodes == 0 and delta_orphans == 0
  lifecycle = {
    "cycles": cycles,
    "countdown_ok": countdown_ok,
    "cancel_stuck": cancel_stuck,
    "play_stuck": play_stuck,
    "delta_nodes": delta_nodes,
    "delta_orphans": delta_orphans,
    "ok": ok,
  }
  print("LIFECYCLE cycles=%d countdown_ok=%s cancel_stuck=%d play_stuck=%d delta_nodes=%d delta_orphans=%d ok=%s" % [
    cycles, str(countdown_ok), cancel_stuck, play_stuck, delta_nodes, delta_orphans, str(ok)
  ])
