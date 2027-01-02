extends SceneTree

const CardPreview := preload("res://previewCode/shared/card_preview.gd")
const HandLock := preload("res://Sts2DynamicCardsCode/normality/hand_lock.gd")
const Soot := preload("res://Sts2DynamicCardsCode/soot/soot_frame.gd")
const EscapePreview := preload("res://previewCode/scenes/frantic_escape.gd")
const DebrisPreview := preload("res://previewCode/scenes/debris.gd")
const ToxicPreview := preload("res://previewCode/scenes/toxic.gd")
const SlimedPreview := preload("res://previewCode/scenes/slimed.gd")
const VoidPreview := preload("res://previewCode/scenes/void.gd")
const VoidFrame := VoidPreview.VoidFrame
const Burn := preload("res://Sts2DynamicCardsCode/burn/burn_frame.gd")
const Toxic := preload("res://Sts2DynamicCardsCode/toxic/toxic_frame.gd")
const Dazed := preload("res://Sts2DynamicCardsCode/dazed/dazed_frame.gd")
const Bane := preload("res://Sts2DynamicCardsCode/ascenders_bane/ascenders_bane_frame.gd")
const Beckon := preload("res://Sts2DynamicCardsCode/beckon/beckon_frame.gd")
const Regret := preload("res://Sts2DynamicCardsCode/regret/regret_frame.gd")
const BadLuck := preload("res://Sts2DynamicCardsCode/bad_luck/bad_luck_frame.gd")
const CARDS := ["wither", "normality", "regret", "ascenders_bane", "beckon", "slimed", "void", "burn", "toxic", "dazed", "frantic_escape", "soot", "debris", "bad_luck", "guilty"]
const STATUS_PEAK := {"burn": Burn.PEAK, "toxic": Toxic.PEAK, "dazed": Dazed.DURATION * 0.5}

var states := {"wither": 0, "normality": 0, "beckon": 0}
var frames := {}
var portraits := {}
var passed := false

func _initialize() -> void:
  create_timer(15.0).timeout.connect(func():
    if not passed:
      push_error("FAIL: test did not finish")
      quit(1))
  run.call_deferred()

func run() -> void:
  for id in CARDS:
    var demo = load("res://preview/%s.tscn" % id).instantiate()
    root.add_child(demo)
    demo.set_process(false)
    demo._process(0.0)
    check_preview(demo, id)
    demo.free()
  check_escape_comparison()
  check_escape_costs()
  check_escape_layers()
  check_escape_descent()
  await check_escape_discard()
  check_wither_comparison()
  check_beckon_styles()
  check_normality_preview()
  check_debris_combat_preview()

  # Test the exported frame separately from the standalone previews.
  var preview := CardPreview.new()
  root.add_child(preview)
  assert(preview.mount_game())
  assert(ProjectSettings.load_resource_pack("res://dist/Sts2DynamicCards/Sts2DynamicCards.pck", true))
  var scene := load("res://Sts2DynamicCards/frame.tscn") as PackedScene
  assert(scene)
  await check_layers(preview, scene)
  await check_guilty_runtime(preview, scene)
  await check_wither_runtime(preview, scene)
  await check_normality_hand(preview, scene)
  await check_soot(preview, scene)
  await check_soot_exhaust(preview, scene)
  check_debris_impact(preview)
  await check_debris_runtime(preview, scene)
  await check_bad_luck_runtime(preview, scene)
  await check_escape_runtime(preview, scene)
  await check_regret(preview, scene)
  check_regret_comparison()
  for id in states:
    var card := preview.make_card(preview, id)
    var portrait: TextureRect = card.get_node("%Portrait")
    portraits[id] = portrait
    var frame := scene.instantiate()
    card.get_node("%OverlayContainer").add_child(frame)
    frame.bind_card(id, portrait, func(): return states[id])
    frame.set_process(false)
    frames[id] = frame
  for turn in [[0,0,0], [1,1,1], [2,2,0], [38,3,1], [38,0,0], [0,0,0]]:
    states.wither = turn[0]
    states.normality = turn[1]
    states.beckon = turn[2]
    for frame in frames.values():
      frame._process(0.06)
      frame._process(0.16)
    await process_frame
    assert(frames.wither.effect.level == turn[0])
    var grip = frames.wither.effect.grip
    var stage := mini(turn[0], 2)
    assert(grip.stage == stage)
    assert(grip.portraits[stage].resource_path.ends_with("wither%d.png" % (stage + 1)))
    if stage > 0:
      assert(grip.uv_sets[stage] != grip.uv_sets[stage - 1])
    assert(frames.normality.effect.count == turn[1])
    assert(frames.beckon.effect.hovering == (turn[2] == 1))
    assert(frames.beckon.surface.material == frames.beckon.effect.eye)
    assert(frames.beckon.effect.action == Beckon.Action.WATCH)
  check_beckon(frames.beckon)
  var eye = frames.beckon.surface
  await check_runtime_status(preview, scene)
  await check_status_events(preview, scene)
  await check_bane(preview, scene)
  var sample_frame = frames.wither
  var sample_card: Node = sample_frame
  while sample_card.get_parent() != preview:
    sample_card = sample_card.get_parent()
  var sample_home: Vector2 = sample_card.position
  var sample_scale: Vector2 = sample_card.scale
  var sample_rot: float = sample_card.rotation
  var vp_end: Vector2 = sample_frame.get_viewport_rect().end
  sample_frame.age = 10.0
  sample_frame.dragging = false
  sample_frame.snapped = false
  sample_card.position = Vector2(200, 200)
  sample_frame._process(0.016)
  assert(sample_frame.last_on_screen)
  # Scaled-down grid card outside real half-height (285 * 0.45 = 128 < 220) is culled.
  sample_card.scale = Vector2.ONE * 0.45
  sample_card.position = Vector2(200, vp_end.y + 220.0)
  sample_frame._process(0.016)
  assert(not sample_frame.last_on_screen)
  # Full-scale card whose glow still overlaps viewport stays active.
  sample_card.scale = Vector2.ONE
  sample_card.position = Vector2(200, vp_end.y + 200.0)
  sample_frame._process(0.016)
  assert(sample_frame.last_on_screen)
  # Near-transparent and tiny-scale hidden cards skip updates cleanly.
  sample_card.position = Vector2(200, 200)
  sample_card.modulate.a = 0.0
  sample_frame._process(0.016)
  assert(not sample_frame.last_on_screen)
  sample_card.modulate.a = 1.0
  sample_card.scale = Vector2.ONE * 0.005
  sample_frame._process(0.016)
  assert(not sample_frame.last_on_screen)
  sample_card.scale = sample_scale
  sample_card.rotation = sample_rot
  sample_card.position = Vector2(0, 5000)
  sample_frame._process(0.016)
  assert(not sample_frame.last_on_screen)
  sample_card.position = sample_home
  sample_frame._process(0.016)
  assert(sample_frame.last_on_screen)
  for frame in frames.values():
    frame.detach()
    assert(not frame.visible and not frame.last_on_screen)
    frame.queue_free()
  await process_frame
  await process_frame
  assert(not is_instance_valid(eye))
  # Resolve the other entry points without running their _ready() methods.
  # In particular, the cover scene would overwrite workshop/image.png.
  for file in DirAccess.get_files_at("res://preview"):
    if file.ends_with(".tscn"):
      var entry := load("res://preview/" + file) as PackedScene
      assert(entry != null and entry.can_instantiate())
  passed = true
  print("PASS: %d packaged frames, separate artwork and frame settings, play/cancel, repeated draws, soot, independent copies, pool cleanup, single-card previews and Guilty removal" % CARDS.size())
  quit()

func grip_center(model, hand: int) -> Vector2:
  var center := Vector2.ZERO
  for k in 4:
    var pad: Vector4 = model.pads[4*hand+k]
    center += Vector2(pad.x,pad.y)*.25
  return center

func middle_finger_bend(actor: Skeleton3D) -> float:
  var a := actor.get_bone_global_pose(actor.find_bone("Middle_Proximal_L")).origin
  var b := actor.get_bone_global_pose(actor.find_bone("Middle_Intermediate_L")).origin
  var c := actor.get_bone_global_pose(actor.find_bone("Middle_Distal_L")).origin
  var d := actor.get_bone_global_pose(actor.find_bone("Middle_Tip_L")).origin
  return (b-a).angle_to(c-b)+(c-b).angle_to(d-c)

func check_guilty_traction(demo) -> void:
  var model = demo.edge.spectral
  # Derive each expected axis from the displayed grip, independently
  # of the rig's cached local axis. Include both mirrored hands.
  for i in 4:
    var at: float = model.ROUTES[i][0].x/demo.edge.HAND_RATE
    var pace: float = model.PACE[i]/demo.edge.HAND_RATE
    demo.pose(at-1.90*pace)
    var actor: Skeleton3D = model.actors[i]
    var wrist_id := actor.find_bone("Wrist_L")
    var wrist := actor.transform*actor.get_bone_global_pose(wrist_id).origin
    var start := grip_center(model,i)
    var axis := (Vector2(wrist.x,-wrist.y)*100.-start).normalized()
    var root: Vector3 = actor.transform.origin
    # Friction can arrest the pads but must never push the wrist back
    # toward the card, including during the last hold before breakaway.
    var previous := Vector2(wrist.x,-wrist.y)
    var staggered := false
    for frame in range(1,84):
      demo.pose(at+(-1.90+frame/30.)*pace)
      wrist = actor.transform*actor.get_bone_global_pose(wrist_id).origin
      var current := Vector2(wrist.x,-wrist.y)
      assert((current-previous).dot(axis)>=-.00001)
      previous = current
      if frame>=57:
        var free := false
        var planted := false
        for k in 4:
          var pad: Vector4 = model.pads[i*4+k]
          if pad.z==0.: free = true
          if pad.z>.9: planted = true
        if free and planted: staggered = true
    assert(staggered)
    demo.pose(at-.57*pace)
    var streak: Vector4 = demo.edge.toon_comp_mat.get_shader_parameter("scratches")[i*4+1]
    assert(Vector2(streak.z,streak.w).normalized().dot(axis)>.99)
    demo.pose(at+.54*pace)
    var bend := middle_finger_bend(actor)
    var braced := grip_center(model,i)
    var braced_root := actor.transform.origin
    var motion := braced_root-root
    assert(Vector2(motion.x,-motion.y).normalized().dot(axis)>.99)
    assert((braced-start).length()>12. and (braced-start).normalized().dot(axis)>.99)
    demo.pose(at+.77*pace)
    # The wrist follows the pulling axis. Released fingers can now fan
    # sideways, while the grip as a whole still clears the edge.
    var snap := actor.transform.origin-braced_root
    assert(Vector2(snap.x,-snap.y).normalized().dot(axis)>.99)
    assert((grip_center(model,i)-braced).dot(axis)>15.)
    # The fingers visibly uncurl outside the rail before they fade.
    demo.pose(at+.90*pace)
    assert(actor.visible and model.immersion[i]<.5 and middle_finger_bend(actor)<bend-.10)
    for k in 4:
      var pad: Vector4 = model.pads[i*4+k]
      assert(pad.z==0. and pad.w==0.)
      assert(absf(pad.x)>147. if i<2 else pad.y>209.)
    var cut: Vector4 = model.scratches[4*i+1]
    assert(Vector2(cut.x,cut.y).distance_to(Vector2(streak.x,streak.y))<.01)
    assert(model.scratch_strength[i]>.7)
    demo.pose(at+1.04*pace)
    assert(not actor.visible and demo.edge.toon_comp_mat.get_shader_parameter("scratch_strength")[i]>.1)
    demo.pose(at+1.14*pace)
    assert(model.scratch_strength[i]==0.)

func check_guilty_runtime(preview, scene: PackedScene) -> void:
  var first: Control = preview.make_card(preview,"guilty")
  var other: Control = preview.make_card(preview,"guilty")
  first.position = Vector2(560,500)
  other.position = Vector2(870,520)
  other.rotation = .1
  first.scale = Vector2.ONE*.72
  var portrait: TextureRect = first.get_node("%Portrait")
  var base := portrait.texture
  var banner: CanvasItem = first.get_node("%TitleBanner")
  var rim: CanvasItem = first.get_node("%Frame")
  var chrome := [banner.material,rim.material]
  var title: Label = first.get_node("%TitleLabel")
  var outline := title.get_theme_color("font_outline_color")
  var original := first.material
  var count := [5]
  var hover := [false]
  var a = scene.instantiate()
  var b = scene.instantiate()
  first.get_node("%OverlayContainer").add_child(a)
  other.get_node("%OverlayContainer").add_child(b)
  a.bind_card("guilty",portrait,func(): return count[0],true,true,func(): return hover[0],first)
  b.bind_card("guilty",other.get_node("%Portrait"),func(): return 2,true,true,Callable(),other)
  a.set_process(false)
  b.set_process(false)
  var fx = a.effect
  assert(fx.freedom==0. and b.effect.freedom==.75)
  assert(fx.spectral!=b.effect.spectral and fx.frame_mat!=b.effect.frame_mat)
  assert(fx.spectral.actors[0]!=b.effect.spectral.actors[0])
  assert(fx.painting.get_parent()==portrait and portrait.texture==base)
  a.guilty_neighbors(true,null,other)
  hover[0] = true
  a._process(.75)
  assert(fx.spectral.focus==1. and b.effect.spectral.focus==0.)
  assert(fx.frame_mat.get_shader_parameter("nestled")>.99)
  assert(fx.frame_mat.get_shader_parameter("left_card")==Vector4.ZERO)
  assert(fx.frame_mat.get_shader_parameter("right_card")!=Vector4.ZERO)
  hover[0] = false
  a.guilty_neighbors(false,null,null)
  for remaining in [4,3,2,1,0,5,1]:
    count[0] = remaining
    a._process(.18)
    assert(fx.freedom==(5.-maxi(remaining,1))*.25 and b.effect.freedom==.75)
    assert(fx.frame_mat.get_shader_parameter("freedom")==fx.freedom)
    assert(fx.light.get_shader_parameter("freedom")==fx.freedom)
    assert(fx.frame_mat.get_shader_parameter("right_card")==Vector4.ZERO)
    assert(fx.removal<0. and first.visible)
  assert(rim.material!=chrome[1] and banner.material!=chrome[0])
  rim.material = chrome[1]
  a.guilty_reloaded()
  a._process(.01)
  assert(rim.material!=chrome[1])
  # The vanilla removal preview stays invisible. Its own lifetime
  # and the combat clock must never trigger the map animation.
  first.modulate.a = .72
  a.guilty_defer()
  assert(a.guilty_waiting())
  a._process(2.8)
  assert(fx.removal<0. and first.material==original and first.modulate.a==0.)
  var art = fx.painting
  a.detach()
  a.queue_free()
  assert(first.visible and first.material==original and not art.visible)
  assert(is_equal_approx(first.modulate.a,.72))
  assert(rim.material==chrome[1] and banner.material==chrome[0])
  assert(title.get_theme_color("font_outline_color")==outline)
  first.hide()
  await process_frame
  assert(not is_instance_valid(art) and portrait.texture==base)
  first.queue_free()
  b.detach()
  b.queue_free()
  other.queue_free()
  await process_frame

  # Only a new, non-interactive card hosted by the map plays the sweep.
  for cancel in [true,false]:
    var stage := Control.new()
    preview.add_child(stage)
    var display: Control = preview.make_card(stage,"guilty")
    var base_material := display.material
    var frame = scene.instantiate()
    display.get_node("%OverlayContainer").add_child(frame)
    frame.bind_card("guilty",display.get_node("%Portrait"),func(): return 1,true,true,Callable(),display)
    assert(not frame.guilty_on_map(preview))
    var timeline: Tween = frame.guilty_on_map(stage)
    assert(timeline and not frame.is_processing())
    timeline.pause()
    var light = frame.effect.redemption
    assert(light.get_parent()==stage and stage.scale.x<.01)
    timeline.custom_step(.64)
    assert(stage.scale==Vector2.ONE and display.material==base_material)
    timeline.custom_step(.32)
    assert(display.material==light.dissolve and light.dissolve.get_shader_parameter("sweep")>.45)
    if not cancel:
      timeline.custom_step(.33)
      assert(display.modulate.a==0. and light.hand.is_visible_in_tree() and display.material==base_material)
      timeline.custom_step(1.6)
      assert(not light.visible)
    timeline.kill()
    frame.detach()
    assert(display.material==base_material and display.modulate.a==1.)
    assert(not light.visible)
    stage.queue_free()
    await process_frame
    assert(not is_instance_valid(light))

func check_guilty_comparison(demo) -> void:
  var main = demo.edge
  demo.set_remaining(3)
  demo.pose(5.82)
  var pads: PackedVector4Array = main.spectral.pads.duplicate()
  var sheet: MeshInstance2D = main.frame_sheet
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._unhandled_key_input(key_event(KEY_G))
  var row = demo.comparison
  assert(demo.paused and row.samples.size()==5 and demo.row.cards.is_empty())
  assert(row.samples[2].card==demo.card and row.samples[2].effect==main)
  var materials := {}
  for classic in [false,true,false]:
    if classic!=main.classic: demo._unhandled_key_input(key_event(KEY_C))
    for i in 5:
      var sample = row.samples[i]
      var fx = sample.effect
      assert(fx.freedom==i*.25 and fx.classic==classic)
      assert(fx.frame_mat.shader==(fx.GuiltyFrameShader if classic else fx.Weave))
      assert(fx.frame_mat.get_shader_parameter("silhouettes")==fx.spectral.get_texture())
      assert(fx.frame_mat.get_shader_parameter("vapour")==fx.toon_comp_mat.get_shader_parameter("vapour"))
      assert(fx.frame_mat.get_shader_parameter("cycle")==main.frame_mat.get_shader_parameter("cycle"))
      assert(row.pick(sample.card.position)==5-i)
      var skin: MeshInstance3D = fx.spectral.actors[0].get_node("mesh_Hand_L")
      assert(skin.material_override.shader==(fx.SpectralHands.PAINT if classic else fx.HandInk))
      if not classic:
        assert(fx.frame_mat.get_shader_parameter("grip_cycle")==fx.light.get_shader_parameter("grip_cycle"))
        assert(fx.frame_mat.get_shader_parameter("hand_opacity")==fx.toon_comp_mat.get_shader_parameter("opacity"))
      materials[fx.frame_mat] = true
    assert(materials.size()==5 and sheet==main.frame_sheet)
    assert(main.spectral.flowing!=classic)
    if not classic: assert(main.spectral.pads==pads)
  var click := InputEventMouseButton.new()
  click.pressed = true
  click.button_index = MOUSE_BUTTON_LEFT
  click.position = demo.get_global_transform_with_canvas()*row.samples[4].card.position
  demo._input(click)
  assert(demo.comparison==null and row.is_queued_for_deletion() and not row.visible)
  assert(demo.remaining==1 and demo.paused and demo.card.visible)
  demo._unhandled_key_input(key_event(KEY_G))
  demo._unhandled_key_input(key_event(KEY_TAB))
  assert(demo.comparison==null and demo.row.cards.size()==5)
  demo._unhandled_key_input(key_event(KEY_G))
  assert(demo.comparison!=null and demo.row.cards.is_empty())
  demo._unhandled_key_input(key_event(KEY_D))
  assert(demo.comparison==null and demo.remaining==5 and not demo.paused)
  demo._unhandled_key_input(key_event(KEY_R))

func check_guilty_reach(demo) -> void:
  # Compare the same landing, including its wrist, joints and contact
  # shadow. The last hand and the loaded pull must stay frame-identical.
  var hands = demo.edge.spectral
  var stock = demo.edge.SpectralHands.new()
  demo.add_child(stock)
  stock.setup()
  for focus in [0.,1.]:
    hands.focus = focus
    stock.focus = focus
    for stage in 5:
      var freedom := stage*.25
      for i in mini(4,5-stage):
        var at: float = hands.ROUTES[i][0].x
        var pace: float = hands.PACE[i]
        var pad := 4*i+1
        var start := Vector4.ZERO
        var spread := 0.
        for part in [-.5,.2,.84,1.42,1.78,2.32,2.68]:
          var t: float = fposmod(at+part*pace,hands.ROUTE_LENGTH)
          hands.pose(t,freedom,0.)
          stock.pose(t,freedom,0.)
          if stage==4 or part<hands.HIDDEN or part>=2.68:
            assert(hands.roots[i]==stock.roots[i] and hands.pads[pad]==stock.pads[pad])
            assert(hands.scratches[pad]==stock.scratches[pad])
            if stage!=4 and part>=2.68:
              var contact := 0.
              for k in 4: contact = maxf(contact,hands.pads[4*i+k].z)
              assert(contact>.6)
            continue
          if part==1.42:
            start = hands.roots[i]
            spread = middle_finger_bend(hands.actors[i])
          if part==1.78:
            assert(hands.pads[pad].z==0. and hands.wakes[i].y==0.)
            assert(hands.roots[i].y<start.y-10.)
          if part==2.32:
            assert(middle_finger_bend(hands.actors[i])>spread+.10)
  stock.free()
  hands.reset_aim()
  demo.pose(0.)

func check_guilty_preview(demo) -> void:
  var edge = demo.edge
  var original: Material = demo.card.material
  assert(is_equal_approx(edge.ROUTE_LENGTH,60.))
  # The fog still takes ten seconds to loop. The hands take fifteen.
  demo.pose(7.5)
  assert(is_equal_approx(edge.frame_mat.get_shader_parameter("cycle"),.75))
  assert(is_equal_approx(edge.light.get_shader_parameter("cycle"),.75))
  assert(is_equal_approx(edge.light.get_shader_parameter("grip_cycle"),.5))
  demo.pose(0.)
  var cloud: Texture2D = edge.frame_mat.get_shader_parameter("vapour")
  var sky: Texture2D = edge.light.get_shader_parameter("sky_ink")
  assert(cloud != null and cloud.get_image().has_mipmaps())
  assert(edge.toon_comp_mat.get_shader_parameter("vapour") == cloud)
  assert(edge.light.get_shader_parameter("vapour") == cloud)
  assert(sky != null and sky != edge.painting.texture and sky.get_image().has_mipmaps())
  assert(edge.light.get_shader_parameter("art").resource_path.ends_with("/curse/guilty.png"))
  check_guilty_comparison(demo)
  check_guilty_reach(demo)
  # A single XR Tools mesh supports four independent poses.
  var model = edge.spectral
  assert(model.actors.size()==4 and edge.frame_mat.get_shader_parameter("silhouettes")==model.get_texture())
  var left: Skeleton3D = model.actors[0]
  var skin: MeshInstance3D = left.get_node("mesh_Hand_L")
  for actor in model.actors:
    assert(actor.get_node("mesh_Hand_L").mesh == skin.mesh)
    assert(actor.find_bone("Thumb_Metacarpal_L")>=0 and actor.find_bone("Index_Tip_L")>=0)
  assert(model.actors[1] != left and model.actors[1].transform != left.transform)
  var before: PackedVector4Array = model.pads.duplicate()
  demo.pose(5.82)
  assert(model.pads[0].z<.05 and model.pads[1].z>.8)
  assert(not before[0].is_equal_approx(model.pads[0]))
  var pads: PackedVector4Array = model.pads.duplicate()
  # The next pass uses a different landing. Rewinding a full route
  # restores both the pose and the contact shadow.
  demo.pose(20.82)
  assert(absf(model.pads[1].y-pads[1].y)>40.)
  demo.pose(5.82+edge.ROUTE_LENGTH)
  assert(model.pads[0].is_equal_approx(pads[0]))
  check_guilty_traction(demo)
  # The palm keeps creeping outward even when the pads catch.
  demo.pose(0.63)
  var loaded: Vector3 = left.transform.origin
  var stopped: Vector4 = model.pads[1]
  demo.pose(0.84)
  var anchored: Vector4 = model.pads[1]
  assert(left.transform.origin.x<loaded.x and left.transform.origin.y<loaded.y)
  assert(Vector2(stopped.x-anchored.x,stopped.y-anchored.y).length()<.01)
  assert(anchored.z>.99 and model.scratch_strength.x>0.)
  var first_cut: Vector4 = model.scratches[1]
  demo.pose(1.32)
  assert(model.scratches[1].w>first_cut.w+6. and model.pads[1].w>.95)
  # A long hold under tension, then a breakaway in under .3 s.
  demo.pose(2.85)
  var braced_pad: Vector4 = model.pads[1]
  demo.pose(3.)
  var caught: Vector4 = model.pads[1]
  assert(braced_pad.w>.90 and Vector2(caught.x-braced_pad.x,caught.y-braced_pad.y).length()<.1)
  demo.pose(3.285)
  var lost: Vector4 = model.pads[1]
  assert(lost.x<caught.x-9. and lost.y>caught.y+15. and lost.w<.12)
  demo.pose(3.66)
  assert(model.pads[1].z==0. and model.wakes[0].y==0. and model.scratch_strength.x>0.)
  var departing: Vector4 = model.roots[0]
  assert(not left.visible and model.immersion.x>.99)
  assert(edge.toon_comp_mat.get_shader_parameter("opacity").x==0.)
  assert(edge.frame_mat.get_shader_parameter("immersion").x>.99)
  model.aim(true,.5)
  demo.pose(3.66)
  assert(not left.visible and model.pads[1].z==0.)
  model.reset_aim()
  demo.pose(3.825)
  assert(not left.visible and absf(model.roots[0].y-departing.y)>50.)
  assert(edge.toon_comp_mat.get_shader_parameter("opacity").x==0.)
  # The classic catch still seats immediately. The new one floats up
  # with an open hand, then closes onto exactly the same contact.
  demo._unhandled_key_input(key_event(KEY_C))
  demo.pose(4.44)
  var reaching: Vector3 = left.transform.origin
  assert(model.pads[1].z<.05)
  demo.pose(4.83)
  var start_grip: Vector3 = left.transform*left.get_bone_global_pose(left.find_bone("Middle_Tip_L")).origin
  var wrist_start: Vector3 = left.transform.origin
  var finger_pad: Vector4 = model.pads[1]
  assert(wrist_start.x>reaching.x+.09 and wrist_start.y>reaching.y+.14)
  assert(finger_pad.z>.99 and finger_pad.w>.99)
  demo.pose(5.775)
  var clamped: Vector3 = left.transform*left.get_bone_global_pose(left.find_bone("Middle_Tip_L")).origin
  assert(start_grip.distance_to(clamped)<.00005)
  assert(wrist_start.distance_to(left.transform.origin)>.008)
  assert(model.pads[1].w>.95 and model.pads[0].z<.15)
  var held: Vector4 = edge.toon_comp_mat.get_shader_parameter("pads")[1]
  assert(Vector2(held.x,held.y).distance_to(Vector2(clamped.x,-clamped.y)*100.)<.01)
  demo._unhandled_key_input(key_event(KEY_C))
  demo.pose(4.83)
  assert(model.pads[1].z==0. and model.wakes[0].y==0.)
  assert(model.pads[1].y<finger_pad.y-14.)
  demo.pose(5.55)
  var seated: Vector4 = model.pads[1]
  assert(seated.z>.99 and seated.w>.9)
  assert(Vector2(seated.x,seated.y).distance_to(Vector2(held.x,held.y))<.01)
  demo.pose(6.45)
  var right_grip: Vector4 = model.pads[5]
  demo.pose(7.53)
  var rake_delta := Vector2(model.pads[5].x-right_grip.x,model.pads[5].y-right_grip.y)
  assert(rake_delta.x>rake_delta.y and rake_delta.y>0. and absf(rake_delta.length()-4.5)<.01)
  # Inspection changes grip pressure, never the route. Every stage with
  # a grasp must still drag, disappear and catch at the next landing.
  var cursor := InputEventMouseMotion.new()
  cursor.position = demo.get_global_transform_with_canvas()*demo.card.position
  demo._input(cursor)
  for remaining in [5,4,3,2]:
    model.reset_aim()
    demo.set_remaining(remaining)
    demo.pose(0.)
    demo._process(.50)
    assert(model.focus>.5 and model.focus<1.)
    demo._process(.18)
    assert(model.focus==1.)
    var point: Vector4 = model.pads[1]
    demo._process(1.9)
    assert(model.pads[1].x<point.x-8. and model.pads[1].y>point.y+12.)
    demo._process(1.08)
    assert(not left.visible and model.immersion.x>.99)
    demo._process(1.17)
    assert(left.visible and model.pads[1].z==0. and model.pads[1].y<point.y-30.)
    demo._process(.99)
    assert(model.pads[1].z>.6 and model.pads[1].y<point.y-30.)
  # The last hand misses, even on a fresh draw with its clock at zero.
  demo.set_remaining(1)
  demo.pose(0.)
  var resting: Vector4 = model.pads[1]
  var relaxed := middle_finger_bend(left)
  demo._process(1.9)
  assert(model.pads[1].y<resting.y-10. and model.pads[1].z==0.)
  demo._process(.85)
  assert(middle_finger_bend(left)>relaxed+.15 and model.pads[1].w==0.)
  cursor.position = Vector2(-640.,-640.)
  demo._input(cursor)
  demo._process(.90)
  assert(model.focus==0.)
  demo._unhandled_key_input(key_event(KEY_R))
  var disappearances := Vector4i.ZERO
  var previous := Vector4.ZERO
  for step in 480:
    demo.pose(step*edge.ROUTE_LENGTH/480.)
    var opacity: Vector4 = edge.toon_comp_mat.get_shader_parameter("opacity")
    var visible_count := 0
    for i in 4:
      if opacity[i]==0.:
        assert(model.immersion[i]>=.99 and model.wakes[i].y==0.)
        if previous[i]>0.: disappearances[i]+=1
      else:
        visible_count+=1
      if i<2: assert(absf(model.roots[i].x)<model.FIELD.end.x-8.)
      for k in 4:
        var nail_pos: Vector4 = model.pads[i*4+k]
        assert(absf(nail_pos.x)>93. or nail_pos.y<53. or nail_pos.y>150.)
        if opacity[i]==0.: assert(nail_pos.z==0.)
    assert(visible_count>=2)
    previous = opacity
  for i in 4: assert(disappearances[i]==model.ROUTES[i].size())
  demo.pose(3.66)
  demo._unhandled_key_input(key_event(KEY_P))
  assert(left.visible and model.immersion==Vector4.ZERO)
  assert(model.scratch_strength==Vector4.ZERO)
  demo._unhandled_key_input(key_event(KEY_P))
  assert(not left.visible)
  demo._unhandled_key_input(key_event(KEY_B))
  assert(not skin.material_override.get_shader_parameter("painted"))
  assert(not edge.toon_comp_mat.get_shader_parameter("illustrated"))
  demo._unhandled_key_input(key_event(KEY_B))
  assert(skin.material_override.get_shader_parameter("painted"))
  assert(edge.frame_sheet.get_index() > edge.toon_hand_rect.get_index())
  demo._unhandled_key_input(key_event(KEY_F))
  assert(model.render_target_update_mode == SubViewport.UPDATE_DISABLED)
  assert(edge.frame_sheet.visible and not edge.frame_mat.get_shader_parameter("wandering"))
  demo._unhandled_key_input(key_event(KEY_M))
  assert(edge.painting.visible and not edge.frame_sheet.visible)
  demo._unhandled_key_input(key_event(KEY_M))
  assert(edge.frame_sheet.visible and edge.toon_hand_rect.visible)
  assert(edge.toon_hand_rect.texture == model.get_texture())
  demo._unhandled_key_input(key_event(KEY_R))
  assert(model.wandering and model.painted)
  assert(edge.painting.material == edge.light and edge.frame_sheet.visible)
  demo._unhandled_key_input(key_event(KEY_D))
  assert(is_equal_approx(demo.lead_in,14.25) and demo.END==2.5)
  demo.seek(2.4)
  demo.pose(demo.clock)
  var passage: float = edge.freedom
  demo._unhandled_key_input(key_event(KEY_P))
  demo._unhandled_key_input(key_event(KEY_P))
  assert(is_equal_approx(demo.elapsed,2.4) and is_equal_approx(edge.freedom,passage))
  for stage in 5:
    demo.seek(stage * demo.STAGE + .2)
    demo.pose(demo.clock)
    assert(demo.remaining == 5-stage and is_equal_approx(edge.freedom,.25*stage))
    assert(demo.card.visible and edge.removal < 0.)
    for i in 4:
      assert(model.actors[i].visible==(i<5-stage and model.immersion[i]<.99))
  assert(model.pads[0].z == 0.)
  assert(edge.redemption.light.is_visible_in_tree() and demo.card.get_node("%DescriptionLabel").text.contains("1"))
  demo._unhandled_key_input(key_event(KEY_DOWN))
  demo._process(.68)
  assert(demo.card.material == edge.redemption.dissolve and demo.card.visible)
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(.5)
  assert(is_equal_approx(edge.removal,.68))
  demo._unhandled_key_input(key_event(KEY_LEFT))
  assert(edge.removal < .68)
  demo._unhandled_key_input(key_event(KEY_RIGHT))
  assert(is_equal_approx(edge.removal,.68))
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(.26)
  assert(not demo.card.visible and edge.redemption.hand.is_visible_in_tree())
  assert(demo.card.material == original)
  demo._process(2.)
  assert(not edge.redemption.visible and demo.paused)
  demo.seek(.62)
  demo.pose(demo.clock)
  assert(demo.card.visible and demo.card.material == edge.redemption.dissolve)
  demo._unhandled_key_input(key_event(KEY_R))
  assert(demo.card.material == original and demo.remaining == 5 and not edge.redemption.visible)
  for count in [5,10]:
    demo._unhandled_key_input(key_event(KEY_TAB))
    assert(demo.row.cards.size() == count and demo.row.cards[demo.row.slot] == demo.card)
  var slow := key_event(KEY_ENTER)
  slow.shift_pressed = true
  demo._unhandled_key_input(slow)
  demo._process(1.)
  assert(demo.row.cards.is_empty() and edge.removal > 0. and edge.removal < .5)
  demo._unhandled_key_input(key_event(KEY_V))
  assert(demo.card.visible and not edge.painting.visible and not edge.redemption.visible)

func check_beckon_styles() -> void:
  var paths := {"a2": "vfx_heal_osty/spirit_asset.png", "b4": "fire/flame_paricle_tex.png"}
  for style in paths:
    var demo = load("res://preview/beckon.tscn").instantiate()
    demo.style = style
    root.add_child(demo)
    demo.set_process(false)
    assert(demo.frame.sprite.resource_path.ends_with(paths[style]))
    assert(demo.get_window().title.contains(style.to_upper()))
    assert(demo.find_children("OverlayContainer", "", true, false).size() == 1)
    demo.sync_demo(3.0, 0.0)
    demo._process(0.0)
    assert(demo.action == Beckon.Action.WATCH)
    check_beckon_rim(demo.frame)
    demo.sync_demo(5.02, 0.0)
    demo._process(0.0)
    assert(demo.frame.drift_out > 0.4 and demo.frame.presence > 0.5)
    var positions: PackedVector2Array = demo.frame._head_positions.duplicate()
    demo.frame.drift_out = 0.0
    for i in positions.size():
      var origin: Vector2 = demo.frame._soul_pos(i)
      if origin.y < 140.0:
        assert(positions[i].y < origin.y)
      if absf(origin.x) > 130.0:
        assert(absf(positions[i].x) > absf(origin.x))
    demo._process(0.45)
    assert(demo.frame.presence == 0.0)
    demo.free()

func check_beckon_rim(fx) -> void:
  for head in fx._head_positions:
    assert(absf(head.x) > 120.0 or absf(head.y) > 170.0)

func check_beckon(frame) -> void:
  var fx = frame.effect
  assert(fx.sprite.resource_path == "res://images/vfx/fire/flame_paricle_tex.png")
  frame.beckon_revealed()
  frame._process(0.09)
  assert(fx.aperture < 0.05 and fx.wave > 0.0 and fx.flare == 0.0)
  frame._process(0.48)
  assert(fx.aperture == 1.0 and fx.action == Beckon.Action.WATCH)
  frame.card_drawn()
  frame._process(Beckon.SETTLE_TIME)
  assert(fx.inhale_age == 0.0 and fx.draw_in == 0.0)
  frame._process(0.56)
  assert(fx.draw_in > 0.9 and fx.focus.is_zero_approx() and fx.flare == 0.0)
  assert(fx._head_positions[0].distance_to(fx.pupil) < 12.0)
  frame._process(0.1)
  assert(fx.glimmer > 0.95 and fx.tide.get_shader_parameter("warmth") == 0.0)
  frame._process(0.4)
  assert(fx.presence == 1.0 and fx.draw_in == 0.0 and fx.inhale_age < 0)
  for head in fx._head_positions:
    assert(head.distance_to(fx.pupil) > 65.0)
  frame.status_triggered()
  frame._process(0.09)
  assert(fx.warmth > 0.0 and fx.warmth < 1.0 and fx.flare == 0.0)
  frame._process(0.11)
  assert(fx.action == Beckon.Action.LIFT and fx.focus.is_zero_approx() and fx.wave < 0.0)
  var before_strike: float = fx.rim_offset
  assert(fx.warmth == 1.0 and fx.aperture < 0.75)
  frame.beckon_strike()
  assert(fx.flare == Beckon.EYE_ACCENT and fx.aperture == 1.0 and fx.wave < 0.0)
  frame._process(0.01)
  assert(fx.rim_offset > before_strike and fx.draw_in == 0.0)
  assert(fx.tide.get_shader_parameter("warmth") == 1.0)
  for tick in 16:
    frame._process(1.0 / 30.0)
    assert(fx.eye.get_shader_parameter("wave") < 0.0 and fx.tide.get_shader_parameter("wave") < 0.0)
    assert(fx.drift_out == 0.0 and fx.glimmer == 0.0)
    check_beckon_rim(fx)
  assert(fx.action == Beckon.Action.WATCH and fx.flare == 0.0 and fx.warmth == 0.0)
  var settled: float = fx.rim_offset
  frame._process(0.1)
  assert(fx.rim_offset == settled)
  # Direct addition, immediate play, then the same view returning to hand.
  frame.card_drawn()
  frame._process(0.3)
  frame.beckon_played()
  frame._process(Beckon.PLAY_TIME)
  assert(fx.aperture == 0.0 and fx.release == 1.0 and fx.inhale_age < 0)
  frame.card_drawn()
  frame._process(0.47)
  assert(fx.release == 0.0 and fx.draw_in > 0.0 and fx.aperture == 1.0)
  var rest: Vector2 = frame.position
  frame.begin_drag()
  frame._process(0.1)
  assert(fx.tide.get_shader_parameter("hand_lift") == 0.0)
  frame.position.y -= frame.get_viewport_rect().size.y * 0.08
  frame._process(0.2)
  var halfway: float = fx.tide.get_shader_parameter("hand_lift")
  assert(absf(halfway - 0.5) < 0.01)
  frame._process(0.4)
  assert(is_equal_approx(fx.tide.get_shader_parameter("hand_lift"), halfway))
  frame.position = rest
  frame.position.y -= frame.get_viewport_rect().size.y * 0.22
  frame._process(0.42)
  assert(fx.action == Beckon.Action.WATCH and fx.grip == 1.0)
  assert(fx.tide.get_shader_parameter("hand_lift") == 1.0)
  assert(fx.aperture < 0.6 and fx.release == 0.0)
  check_beckon_rim(fx)
  frame.position.y = rest.y - frame.get_viewport_rect().size.y * 0.08
  frame._process(0.2)
  assert(is_equal_approx(fx.tide.get_shader_parameter("hand_lift"), halfway))
  frame.finish_play(false)
  frame.position = rest
  frame._process(0.46)
  assert(fx.grip == 0.0 and fx.release == 0.0)
  assert(fx.tide.get_shader_parameter("hand_lift") == 0.0)
  # Hovering during entry still returns every wisp to the rim.
  var original_sample: Callable = frame.read_state
  frame.read_state = func(): return 1
  frame.card_drawn()
  for tick in 38:
    frame._process(1.0 / 30.0)
  assert(fx.action == Beckon.Action.WATCH and fx.hovering)
  assert(fx.tide.get_shader_parameter("hand_lift") == 0.0)
  check_beckon_rim(fx)
  frame.read_state = original_sample
  frame._process(0.45)
  check_beckon_rim(fx)
  for travel in [0.25, 0.10, 0.01]:
    frame.begin_drag()
    frame.position.y -= frame.get_viewport_rect().size.y * 0.08
    frame._process(0.2)
    frame.finish_play(true)
    frame.beckon_played(travel)
    assert(is_equal_approx(fx.tide.get_shader_parameter("hand_lift"), halfway))
    if travel == 0.01:
      assert(fx.aperture == 0.0)
    frame._process(travel)
    assert(fx.aperture == 0 and fx.release >= 0.4)
    assert(is_equal_approx(fx.tide.get_shader_parameter("hand_lift"), halfway))
    frame.position = rest
    frame.card_drawn()
    frame._process(Beckon.DRAW_TIME)
    assert(fx.tide.get_shader_parameter("hand_lift") == 0.0)
    frame.status_triggered(travel)
    frame._process(travel)
    assert(fx.aperture < 0.7)
    frame.beckon_strike(travel)
    frame._process(maxf(0.05, travel))
    assert(fx.wave < 0.0 and fx.warmth > 0.0 and fx.aperture == 1.0)
    frame._process(0.5)

func check_soot(preview: CardPreview, scene: PackedScene) -> void:
  var a := preview.make_card(preview, "soot")
  var b := preview.make_card(preview, "soot")
  var f = attach_status(a, scene, "soot")
  var g = attach_status(b, scene, "soot")
  var soot: Soot = f.effect
  a.position = Vector2(800,570)
  a.rotation = .16
  a.scale = Vector2.ONE * .84
  b.position = a.position
  assert(not f.is_processing_input() and not g.is_processing_input())
  assert(soot.lift == 0.0 and not soot.focused)
  # A real draw stirs one copy. It never ignites the hover flame, and a
  # reload or a return to hand without a draw stays quiet.
  f.soot_returned()
  f._process(.3)
  assert(soot.draw_age == Soot.DRAW_TIME)
  f.card_drawn()
  f._process(.30)
  g._process(.30)
  var impact: Vector2 = soot.portrait_fx.get_shader_parameter("arrival")
  assert(impact.y > .99 and soot.flame == 0.0 and soot.lift == 0.0)
  assert(soot.rim.get_shader_parameter("arrival") == impact)
  assert(soot.ash.get_shader_parameter("arrival") == impact)
  assert(soot.flakes.multimesh.visible_instance_count == Soot.DRAW_FLAKES)
  assert(g.effect.draw_age == Soot.DRAW_TIME and g.effect.ash.get_shader_parameter("arrival").y == 0.0)
  f._process(.21)
  assert(soot.rim.get_shader_parameter("arrival").y > .8)
  f._process(.59)
  assert(soot.rim.get_shader_parameter("arrival").y == 0.0)
  assert(soot.flakes.multimesh.visible_instance_count == Soot.FLOATERS)
  f.card_drawn()
  f._process(.24)
  # The game's holder is the only source of focus, even with overlapping
  # cards or a stationary pointer. One entry, one puff, then a steady flame.
  var hand := {"focus": a}
  f.read_state = func(): return int(hand.focus == a)
  g.read_state = func(): return int(hand.focus == b)
  f._process(.18)
  g._process(.18)
  assert(soot.focused and soot.flame == 1.0 and soot.lift < 1.0)
  assert(soot.draw_age == Soot.DRAW_TIME)
  assert(soot.portrait_fx.get_shader_parameter("air").y > .9)
  assert(soot.portrait_fx.get_shader_parameter("air") == soot.rim.get_shader_parameter("air"))
  assert(soot.flakes.multimesh.visible_instance_count == Soot.CAPACITY)
  assert(not g.effect.focused and g.effect.lift == 0.0)
  f._process(2.0)
  assert(soot.lift == 1.0 and soot.gust_age == 2.0)
  assert(soot.flakes.multimesh.visible_instance_count == Soot.FLOATERS)
  hand.focus = b
  f._process(.21)
  g._process(.21)
  assert(soot.flame == 0.0 and soot.lift > .5 and soot.snuff_age < .3)
  assert(g.effect.focused and g.effect.flame == 1.0)
  hand.focus = a
  f._process(.1)
  assert(soot.gust_age == 2.0 and soot.snuff_age == 2.0)
  hand.focus = null
  f._process(Soot.SETTLE)
  assert(soot.lift == 0.0 and not soot.focused)
  hand.focus = a
  f._process(.03)
  hand.focus = null
  f._process(.04)
  assert(soot.gust_age == 2.0 and soot.snuff_age == 2.0)
  hand.focus = a
  f._process(.4)
  f.exhaust_status()
  f._process(.08)
  assert(soot.ignited and not soot.focused and soot.burn_age > .07 and soot.flakes.visible)
  assert(soot.flakes.multimesh.visible_instance_count == Soot.CAPACITY)
  assert(soot.portrait_fx.get_shader_parameter("air").z > 0.0)
  f.exhaust_status()
  f._process(.7)
  assert(not soot.flakes.visible and soot.portrait_fx.get_shader_parameter("air").z == 0.0)
  hand.focus = null
  f.soot_returned()
  f._process(.01)
  assert(soot.lift == 0.0 and soot.flame == 0.0 and not soot.ignited)
  assert(soot.flakes.multimesh.visible_instance_count == Soot.FLOATERS)
  f.detach()
  g.detach()
  assert(not f.is_processing_input() and not g.is_processing_input())
  a.queue_free()
  b.queue_free()
  await process_frame

func check_soot_exhaust(preview: CardPreview, scene: PackedScene) -> void:
  var card := preview.make_card(preview, "soot")
  var body := card.get_node("%CardContainer")
  var f = attach_status(card, scene, "soot")
  var source: Soot = f.effect
  var quick := Control.new()
  card.get_node("%CardVfxContainer").add_child(quick)
  var mask := Control.new()
  mask.name = "card_mask"
  quick.add_child(mask)
  var puff := Node2D.new()
  puff.name = "vfx_particles"
  quick.add_child(puff)
  f.card_drawn()
  f._process(.25)
  f.exhaust_from_hand(quick,card)
  assert(source.draw_age == Soot.DRAW_TIME)
  var sheet := source.burn
  sheet.set_process(false)
  f._process(.10)
  sheet.advance(.10)
  assert(not mask.visible and not puff.visible and not source.flakes.visible)
  assert(sheet.get_parent() == quick and body.get_parent() == card)
  assert(sheet.capture.transparent_bg and sheet.capture.gui_disable_input)
  assert(sheet.sheet.texture == sheet.capture.get_texture())
  assert(sheet.sheet.material.get_shader_parameter("elapsed") == sheet.elapsed)
  assert(sheet.embers.material.get_shader_parameter("elapsed") == sheet.elapsed)
  assert(sheet.sheet.material.get_shader_parameter("variant") == sheet.embers.material.get_shader_parameter("variant"))
  f.exhaust_from_hand(quick,card)
  assert(source.burn == sheet)
  f.soot_returned()
  assert(mask.visible and puff.visible and not sheet.visible)
  await process_frame
  assert(not is_instance_valid(sheet))
  f.exhaust_from_hand(quick,card)
  sheet = source.burn
  sheet.set_process(false)
  sheet.advance(.2)
  quick.reparent(preview,false)
  assert(sheet.released and sheet.capture.render_target_update_mode == SubViewport.UPDATE_DISABLED)
  f.detach()
  card.queue_free()
  await process_frame
  assert(sheet.visible and not is_instance_valid(card))
  sheet.advance(.24)
  assert(sheet.elapsed > .42)
  # After the paper has gone the smoke is still moving on the same sheet.
  sheet.advance(.4)
  assert(sheet.visible and sheet.sheet.material.get_shader_parameter("elapsed") > .8)
  sheet.advance(.6)
  await process_frame
  assert(not is_instance_valid(sheet))
  quick.queue_free()

  # Outside the hand, Create has already placed the view in a viewport.
  # The host adds its VFX to the tree only after returning from Create.
  var host := Control.new()
  var native := SubViewportContainer.new()
  native.name = "SubViewportContainer"
  host.add_child(native)
  var viewport := SubViewport.new()
  viewport.name = "SubViewport"
  viewport.size = Vector2i(512,512)
  native.add_child(viewport)
  card = preview.make_card(preview, "soot")
  f = attach_status(card, scene, "soot")
  card.reparent(viewport,false)
  f.exhaust_status(card,host,true)
  preview.add_child(host)
  sheet = f.effect.burn
  assert(sheet.capture == null and sheet.sheet.texture == viewport.get_texture())
  assert(native.modulate.a == 0.0)
  sheet.advance(.25)
  assert(sheet.elapsed > .66)
  f.detach()
  assert(native.modulate == Color.WHITE and not sheet.visible)
  host.queue_free()
  await process_frame
  assert(not is_instance_valid(sheet))

func check_escape_comparison() -> void:
  var demo: EscapePreview = load("res://preview/frantic_escape.tscn").instantiate()
  demo.compare = true
  root.add_child(demo)
  demo.set_process(false)
  assert(demo.samples.size() == 4 and demo.burrow.visible)
  assert(demo.samples[3].view == demo.card and demo.samples[3].fx == demo.frame)
  var anchor := demo.burrow.position
  var lifted := demo.card.position
  var home := demo.samples[0].view.position
  var previous := 0.0
  for i in demo.samples.size():
    var sample := demo.samples[i]
    assert(sample.view.position.x > previous)
    previous = sample.view.position.x
    assert(sample.view.get_node("%EnergyLabel").text == "1")
    assert(sample.label.text == demo.TITLES[i])
    assert((sample.fx.gape > 0.0) == (i > 0))
    assert((sample.fx.fangs > 0.0) == (i >= 2))
    # Equal cost, different Sandpit counts. Only the socket changes.
    assert(sample.fx.wind_level == demo.frame.wind_level)
    assert(sample.fx.wind_time == demo.frame.wind_time)
    assert((sample.fx.tension > 0.0) == (i == 3))
    if i < 3:
      assert(sample.view.position.y == home.y and sample.fx.socket != demo.frame.socket)
  assert(lifted.y < home.y and demo.burrow.reach == 1.0)
  demo._process(1.42)
  assert(demo.burrow.snap == 1. and demo.frame.cloud.visible)
  assert(demo.card.get_node("%EnergyLabel").text == "2")
  assert(demo.samples[2].view.get_node("%EnergyLabel").text == "1")
  demo._process(.56)
  assert(demo.frame.fangs == 0. and demo.frame.gape > 0.)
  assert(demo.samples[2].fx.fangs == 1.)
  demo._process(2.95-1.42-.56)
  assert(not demo.burrow.visible and demo.card.position.y == home.y)
  assert(demo.samples[0].view.position == home and demo.burrow.position == anchor)
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(1.0)
  assert(is_equal_approx(demo.clock, 2.95))
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(demo.COMPARE_PERIOD - 2.95)
  assert(demo.card.position.is_equal_approx(lifted) and demo.burrow.visible)
  assert(demo.frame.scatter == 0 and not demo.frame.cloud.visible)
  demo._process(1.42)
  assert(demo.burrow.snap == 0. and demo.burrow.visible and not demo.frame.cloud.visible)
  assert(demo.card.get_node("%EnergyLabel").text == "1")
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(0)
  assert(demo.clock == 0.0 and demo.card.position.is_equal_approx(lifted))
  demo.free()

func check_escape_costs() -> void:
  var demo: EscapePreview = load("res://preview/frantic_escape.tscn").instantiate()
  demo.costs = true
  root.add_child(demo)
  demo.set_process(false)
  assert(demo.compare and demo.samples.size() == 3 and demo.count == 2)
  demo._process(.6)
  var calm := demo.samples[0].fx
  var breeze := demo.samples[1].fx
  var gale := demo.samples[2].fx
  for i in 3:
    var sample := demo.samples[i]
    assert(sample.view.get_node("%EnergyLabel").text == str(i+1))
    assert(sample.fx.gape == calm.gape and sample.fx.fangs == 0.)
    assert(sample.fx.wind_level == sample.fx.strength_for_cost(i+1))
    assert(sample.fx.socket.material.get_shader_parameter("warning") == calm.socket.material.get_shader_parameter("warning"))
  assert(calm.wind_time < breeze.wind_time and breeze.wind_time < gale.wind_time)
  assert(calm.wind_level < breeze.wind_level and breeze.wind_level < gale.wind_level)
  # A stepped cost transition and a single long frame travel the same distance.
  var stepped := EscapePreview.Sand.new()
  var direct := EscapePreview.Sand.new()
  for wind in [stepped,direct]:
    wind.advance_wind(0.,1)
  direct.advance_wind(1.,3)
  for i in 60:
    stepped.advance_wind((i+1)/60.,3)
  assert(is_equal_approx(stepped.wind_time,direct.wind_time))
  stepped.free()
  direct.free()
  assert(gale.strength_for_cost(4) > gale.wind_level and gale.strength_for_cost(99) == 1.)
  demo._unhandled_key_input(key_event(KEY_1))
  demo._process(0.)
  assert(calm.fangs == 1. and gale.fangs == 1.)
  var state: Vector2 = gale.foreground_wind.material.get_shader_parameter("storm")
  demo._unhandled_key_input(key_event(KEY_4))
  demo._process(0.)
  assert(gale.fangs == 0. and gale.gape == 0.)
  assert(gale.foreground_wind.material.get_shader_parameter("storm") == state)
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(0.)
  assert(demo.count == 2 and gale.wind_time == 0.)
  demo.free()

func check_escape_layers() -> void:
  var demo: EscapePreview = load("res://preview/frantic_escape.tscn").instantiate()
  demo.layers = true
  root.add_child(demo)
  demo.set_process(false)
  assert(demo.samples.size() == 3)
  demo._unhandled_key_input(key_event(KEY_B))
  assert(demo.arena.visible and demo.arena.get_index() < demo.card.get_index())
  demo._unhandled_key_input(key_event(KEY_B))
  assert(not demo.arena.visible and demo.clock == 0.)
  var art := demo.samples[0]
  var trim := demo.samples[1]
  var both := demo.samples[2]
  assert(art.fx.grains == null and art.pit == null and art.fx.artwork != null)
  assert(trim.fx.artwork == null and trim.pit != null and not trim.view.get_node("%Portrait").material)
  assert(both.fx.grains.material.get_shader_parameter("join_art"))
  assert(not trim.fx.grains.material.get_shader_parameter("join_art"))
  demo._process(.25)
  assert(trim.fx.pulse == both.fx.pulse and both.fx.pulse.z > .95)
  assert(trim.fx.pulse.x == 0. and trim.fx.pulse.y > 0.)
  assert(art.fx.wind.get_shader_parameter("stride_cue") == both.fx.wind.get_shader_parameter("stride_cue"))
  demo._process(3.25)
  assert(art.view.position.y == both.view.position.y and trim.pit.visible and both.pit.visible)
  assert(trim.fx.gusts.passes == both.fx.gusts.passes)
  assert(trim.fx.foreground_wind.material.get_shader_parameter("has_wood"))
  assert(not trim.fx.foreground_wind.material.get_shader_parameter("join_art"))
  assert(both.fx.foreground_wind.material.get_shader_parameter("join_art"))
  assert(art.fx.wind_level == trim.fx.wind_level and trim.fx.wind_level == both.fx.wind_level)
  assert(trim.fx.lean == both.fx.lean and not is_zero_approx(both.fx.lean))
  demo._process(1.55)
  assert(trim.fx.cloud.visible and both.fx.cloud.visible and art.fx.cloud == null)
  assert(both.fx.pulse.x == both.fx.CONTACT.x and both.fx.pulse.z > .95)
  assert(art.fx.wind.extension > .8 and trim.fx.wind.extension == 0.)
  demo._process(1.79)
  assert(both.fx.from_draw and both.fx.pulse.x < 0. and not both.pit.visible)
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(0.)
  assert(not both.fx.from_draw and both.fx.arrival_start == 0.)
  demo.free()

func check_escape_descent() -> void:
  var demo: EscapePreview = load("res://preview/frantic_escape.tscn").instantiate()
  root.add_child(demo)
  demo.set_process(false)
  var pit := demo.burrow
  # A high drag in a full hand leaves the neighbouring titles exposed.
  var hand := Vector2(36., -300.)
  pit.pose(2., 1., 1., hand, true)
  var ground := pit.radius
  var open := pit.face_size
  for skin in [pit.front_skin, pit.rear_skin]:
    var tips: Vector4 = skin.get_shader_parameter("wrists")
    assert(tips.y > -130. and tips.w > -130.)
  var anchor := pit.global_position
  pit.pose(2.16, 1., .16, hand, true)
  var closed := pit.face_size
  assert(pit.snap == 1. and closed.y > open.y and closed.y > closed.x*.4)
  # Let the teeth snap shut without pulling the rim into a small disk.
  assert(open.x < ground.x and closed.x >= ground.x*.80 and closed.x < open.x)
  var height := pit.centre.y
  var fill := pit.collapse
  # Simulate the holder disappearing. The jaw keeps its volume and
  # slides behind the foreground at the original viewport position.
  for t: float in [.20,.24,.28,.32,.36,.40]:
    pit.pose(2.+t, 0., t, Vector2.ZERO, true)
    assert(pit.visible and pit.foreground.visible)
    assert(pit.global_position == anchor and pit.radius == ground)
    assert(pit.face_size.is_equal_approx(closed))
    assert(pit.centre.y > height and pit.collapse > fill)
    for mat in [pit.bed,pit.mouth]:
      assert(mat.get_shader_parameter("radius") == ground)
      assert(is_equal_approx(mat.get_shader_parameter("collapse"), pit.collapse))
    height = pit.centre.y
    fill = pit.collapse
  assert(pit.centre.y > closed.y and pit.collapse > .9)
  pit.pose(2.49, 0., .49, Vector2.ZERO, true)
  assert(not pit.visible and not pit.foreground.visible)
  pit.pose(3., .5, 1., hand, true)
  assert(pit.visible and pit.radius != ground and pit.snap == 0. and pit.collapse == 0.)
  pit.pose(3.1, 0., 1., Vector2.ZERO, true)
  assert(not pit.visible and not pit.foreground.visible)
  demo.free()

func check_escape_discard() -> void:
  var demo: EscapePreview = load("res://preview/frantic_escape.tscn").instantiate()
  root.add_child(demo)
  demo.set_process(false)
  var body := demo.card.get_node("%CardContainer") as CanvasItem
  var grid: MultiMesh
  for interrupt in [true, false]:
    if not interrupt:
      demo._unhandled_key_input(key_event(KEY_1))
    demo._unhandled_key_input(key_event(KEY_P))
    demo._process(.80)
    assert(demo.sand_demo and demo.pile.visible and demo.discard == null)
    var anchor := demo.burrow.position
    demo._process(.13)
    var flight := demo.discard
    assert(flight and flight.rerouted.size() == 3 and body.get_parent() == demo.card)
    assert(demo.frame.burst_mesh.get_parent() == demo.frame)
    assert(demo.cost == 2 and demo.count == (5 if interrupt else 2))
    var before := demo.frame.wind_level
    if grid:
      assert(grid == flight.stream.multimesh)
    grid = flight.stream.multimesh
    demo._process(.105)
    assert(demo.burrow.position == anchor and flight.sheet.visible and not flight.frozen)
    var axis: Vector2 = flight.sheet.material.get_shader_parameter("kick_axis")
    assert(axis.x > 0. and axis.y > 0. and axis.is_normalized())
    assert(axis == flight.stream.material.get_shader_parameter("kick_axis"))
    demo._unhandled_key_input(key_event(KEY_SPACE))
    demo._process(.4)
    assert(is_equal_approx(flight.elapsed, .105))
    demo._unhandled_key_input(key_event(KEY_SPACE))
    demo._process(.18)
    assert(demo.frame.wind_level > before)
    assert(flight.frozen and flight.capture.render_target_update_mode == SubViewport.UPDATE_DISABLED)
    assert(flight.sheet.material.get_shader_parameter("age") == flight.stream.material.get_shader_parameter("age"))
    if interrupt:
      demo._unhandled_key_input(key_event(KEY_R))
      demo._process(0.)
      assert(demo.cost == 1 and demo.count == 4)
    else:
      demo._process(.49)
      assert(not flight.sheet.visible and flight.stream.visible)
      var dest: Vector2 = flight.stream.material.get_shader_parameter("target")
      assert((flight.transform * dest).is_equal_approx(demo.pile.position))
      demo._process(.16)
      assert(demo.pile.scale.x*demo.pile.texture.get_width() > 95.)
      demo._process(.33)
      assert(not flight.visible and demo.card.modulate.a < 1.)
      demo._process(.27)
    assert(not demo.sand_demo and demo.discard == null and not demo.pile.visible)
    assert(flight.rerouted.is_empty() and demo.card.modulate.a == 1.)
    await process_frame
    assert(not is_instance_valid(flight))
  demo._unhandled_key_input(key_event(KEY_D))
  demo._process(1.)
  assert(not demo.sand_demo and not demo.discard and demo.release == 0.)
  demo.free()

func check_escape_gusts() -> void:
  # An exposed bank only moves downwind. Return to the starting side
  # happens offscreen, with a quiet interval before the next gust.
  var air := EscapePreview.Sand.Gusts.new(1535)
  var other := EscapePreview.Sand.Gusts.new(73)
  air.sample(0.)
  var start := air.passes.duplicate()
  var fast := EscapePreview.Sand.Gusts.new(79)
  fast.sample(0.)
  var crossings := [0,0,0]
  var quiet := [0,0,0]
  for i in range(1,1201):
    var previous := air.passes.duplicate()
    var rapid := fast.passes.duplicate()
    air.sample(i/30.)
    fast.sample(i*2.03/30.)
    for j in air.passes.size():
      var gust := air.passes[j]
      assert(gust.z > 0. and gust.w >= 0. and gust.w <= 1.)
      if gust.x < previous[j].x:
        assert(gust.w == 0. and previous[j].w == 0.)
      if fast.passes[j].x < rapid[j].x:
        assert(fast.passes[j].w == 0. and rapid[j].w == 0.)
      if gust.w == 0.:
        quiet[j] += 1
      if previous[j].x < 0. and gust.x >= 0.:
        assert(gust.w > .5)
        crossings[j] += 1
  for j in crossings.size():
    assert(crossings[j] >= 8 and quiet[j] > 0)
  var direct := EscapePreview.Sand.Gusts.new(1535)
  direct.sample(40.)
  other.sample(40.)
  assert(air.passes == direct.passes and air.passes != other.passes)
  air.sample(0.)
  assert(air.passes == start)

func check_escape_preview(demo: EscapePreview) -> void:
  check_escape_gusts()
  var frame := demo.frame
  var art := frame.artwork
  var energy: Label = demo.card.get_node("%EnergyLabel")
  var icon: TextureRect = demo.card.get_node("%EnergyIcon")
  assert(frame.socket.get_parent() == icon and frame.socket.get_index() < energy.get_index())
  assert(frame.socket.position.is_equal_approx(icon.size * 0.5))
  assert(frame.pit.is_equal_approx(frame.to_local(frame.socket.global_position)))
  assert(frame.grains.multimesh.instance_count == frame.STREAM_COUNT)
  assert(frame.foreground_wind.material.get_shader_parameter("has_wood"))
  assert(not frame.background_wind.material.get_shader_parameter("has_wood"))
  assert(frame.foreground_wind.mesh == frame.background_wind.mesh)
  assert(frame.foreground_wind.material != frame.background_wind.material)
  assert(frame.background_wind.show_behind_parent and frame.background_wind.get_parent() == demo.card.get_node("%Frame"))
  assert(frame.background_wind.global_transform.is_equal_approx(frame.foreground_wind.global_transform))
  assert(frame.background_wind.material.get_shader_parameter("back"))
  assert(not frame.foreground_wind.material.get_shader_parameter("back"))
  assert(frame.grains.material.get_shader_parameter("medallion").is_equal_approx(frame.pit))
  assert(frame.worm.lip.get_size() == Vector2(316, 419))
  assert(frame.worm.teeth.get_size() == Vector2(219, 146))
  assert(frame.worm.forearm != null and frame.worm.finger != null)
  assert(frame.worm.shut.get_size() == Vector2(235,161))
  assert(frame.worm.body.get_size() == Vector2(388,442))
  assert(demo.burrow.mouth.get_shader_parameter("rim") == frame.worm.lip)
  assert(demo.burrow.mouth.get_shader_parameter("shut") == frame.worm.shut)
  assert(demo.burrow.front_skin.get_shader_parameter("finger") == frame.worm.finger)
  assert(demo.burrow.rear_skin.get_shader_parameter("forearm") == frame.worm.forearm)
  assert(demo.burrow.worm == frame.worm and not demo.burrow.visible)
  assert(demo.find_children("OverlayContainer", "", true, false).size() == 1)
  assert(demo.card.get_node("%EnergyIcon").visible and energy.text == "1")
  assert(demo.card.get_node("%TitleLabel").text == demo.strings["FRANTIC_ESCAPE.title"])
  assert(art.get_size() == Vector2(1000, 760))
  assert(art.resource_path == "res://images/packed/card_portraits/status/frantic_escape.png")
  assert(demo.surface.texture == art and demo.detail.texture == art)
  assert(frame.wind.get_shader_parameter("source") == art)
  # Six independently tumbling pieces and one brief foreground pass.
  # Snapshot the packed array before the next frame reuses its storage.
  var start: PackedVector4Array = frame.wind.get_shader_parameter("stones").duplicate()
  var original_gusts := frame.gusts.passes.duplicate()
  var initial: Vector2 = frame.foreground_wind.material.get_shader_parameter("storm")
  assert(initial == frame.background_wind.material.get_shader_parameter("storm"))
  assert(start.size() == 7 and start[6].x > 1000)
  demo._process(1.9)
  var moving: PackedVector4Array = frame.wind.get_shader_parameter("stones").duplicate()
  var rolled: Vector2 = frame.foreground_wind.material.get_shader_parameter("storm")
  assert(rolled != initial and rolled == frame.background_wind.material.get_shader_parameter("storm"))
  assert(rolled == Vector2(frame.wind_time,frame.wind_level))
  assert(frame.foreground_wind.material.get_shader_parameter("phase") == frame.phase)
  assert(moving[6].x > 0 and moving[6].x < 1000)
  for i in 6:
    assert(start[i].z == moving[i].z and start[i].w != moving[i].w)
    assert(Vector2(start[i].x, start[i].y) != Vector2(moving[i].x, moving[i].y))
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(0.7)
  assert(frame.wind.get_shader_parameter("stones") == moving)
  assert(frame.foreground_wind.material.get_shader_parameter("storm") == rolled)
  assert(is_equal_approx(frame.grains.material.get_shader_parameter("phase"), 1.9))
  for mat in [frame.dunes,frame.grains.material,frame.foreground_wind.material,frame.background_wind.material]:
    assert(mat.get_shader_parameter("gusts") == frame.gusts.passes)
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(0)
  assert(frame.wind.get_shader_parameter("stones") == start)
  assert(frame.foreground_wind.material.get_shader_parameter("storm") == initial)
  assert(frame.gusts.passes == original_gusts)
  demo._process(8.0)
  assert(demo.count == 4 and frame.scatter == 0.0 and frame.tension == 0.0)
  assert(frame.wind.get_shader_parameter("flight") == 0.0)
  for key in [KEY_3, KEY_2, KEY_1, KEY_4]:
    demo._unhandled_key_input(key_event(key))
    demo._process(1)
    assert(demo.count == key - KEY_1 + 1)
    assert(is_equal_approx(frame.grains.material.get_shader_parameter("storm").y, frame.strength_for_cost(1)))
    assert((frame.gape > 0.1) == (demo.count <= 2))
    assert((frame.fangs > 0.0) == (demo.count == 1))
  for i in 4:
    demo._unhandled_key_input(key_event(KEY_DOWN))
  demo._process(1.0)
  assert(demo.count == 1 and frame.danger == 1.0)
  demo._unhandled_key_input(key_event(KEY_RIGHT))
  demo._process(.4)
  assert(demo.cost == 2 and energy.text == "2" and frame.fangs == 1.)
  assert(frame.wind_level == frame.strength_for_cost(2))
  demo._unhandled_key_input(key_event(KEY_LEFT))
  demo._process(.4)
  assert(demo.cost == 1 and frame.wind_level == frame.strength_for_cost(1))
  demo._unhandled_key_input(key_event(KEY_G))
  demo._process(.27)
  assert(frame.pulse.x == 0. and frame.pulse.z > .99)
  demo._unhandled_key_input(key_event(KEY_J))
  demo._process(.21)
  assert(frame.pulse.x < 0. and frame.pulse.z > .99)
  demo._process(.8)
  assert(frame.pulse.z == 0. and demo.cost == 1 and demo.count == 1)
  var home := demo.card.position
  var motion := InputEventMouseMotion.new()
  # Moving the pointer around an idle card must not push the rim away.
  var anchor := demo.burrow.position
  var idle_time := frame.phase
  for local in [Vector2.ZERO, Vector2(146, 55), Vector2(-140, 201), Vector2(0, -210)]:
    motion.position = demo.card.get_global_transform_with_canvas() * local
    demo._input(motion)
    demo._process(0)
    assert(frame.phase == idle_time and demo.card.position == home)
    assert(not demo.burrow.visible and not frame.cloud.visible and frame.tension == 0)
  var low := home + Vector2(66, -demo.LIFT * 0.5)
  click(demo, home, true)
  motion.button_mask = MOUSE_BUTTON_MASK_LEFT
  motion.position = demo.get_global_transform_with_canvas() * low
  demo._input(motion)
  demo._process(0.1)
  assert(demo.burrow.position == anchor and demo.burrow.visible)
  assert(demo.burrow.bottom.x > 30 and demo.card.position.x > home.x)
  assert(not frame.cloud.visible and frame.scatter == 0)
  click(demo, low, false)
  demo._process(0.3)
  assert(not demo.burrow.visible and not demo.burrow.foreground.visible)
  assert(demo.count == 1 and demo.card.position == home)
  for cancel in [true, false]:
    click(demo, home, true)
    motion.button_mask = MOUSE_BUTTON_MASK_LEFT
    var point := home - Vector2(0, demo.LIFT)
    motion.position = demo.get_global_transform_with_canvas() * point
    demo._input(motion)
    demo._process(0.05)
    assert(demo.dragging and frame.tension > 0.99 and demo.count == 1)
    assert(demo.burrow.position == anchor and demo.burrow.reach > 0.95)
    assert(demo.burrow.bottom.y < -90 and not frame.cloud.visible)
    # Holding the pose slows only the portrait, not the surrounding sand.
    var held := frame.wind.clock
    var rim := frame.phase
    demo._process(0.25)
    assert(is_equal_approx(frame.wind.clock - held, 0.01))
    assert(is_equal_approx(frame.phase - rim, 0.25))
    assert(frame.wind.compression > 0.99 and frame.wind.extension == 0)
    assert(frame.scatter == 0 and not frame.cloud.visible)
    var centre := demo.card.position
    var launch := frame.wind.clock
    var opening := demo.burrow.radius
    assert(opening == Vector2(115, 35) and demo.burrow.snap == 0.0)
    if cancel:
      demo._unhandled_key_input(key_event(KEY_ESCAPE))
    click(demo, point, false)
    assert(not demo.dragging)
    if cancel:
      demo._process(0.2)
      assert(demo.burrow.snap == 0 and demo.burrow.collapse == 0)
      assert(frame.wind.compression < 0.05 and frame.wind.extension == 0)
      assert(frame.wind.clock - launch < 0.2 and frame.wind.recovery == 0)
      assert(demo.count == 1 and frame.scatter == 0 and energy.text == "1")
      assert(frame.bite == 0 and frame.fangs == 1)
      assert(not frame.cloud.visible)
    else:
      # The sole loads before the strike. Dust and shards follow the boot.
      var poised := frame.wind.stones.duplicate()
      demo._process(0.02)
      assert(demo.burrow.radius == opening)
      var poised_height := demo.burrow.rise
      var open_lip := demo.burrow.face_size
      assert(frame.wind.compression > 1.0 and frame.wind.extension == 0)
      assert(not frame.cloud.visible and frame.scatter == 0)
      demo._process(0.08)
      var closing := demo.burrow.radius
      var lunge := demo.burrow.rise
      assert(lunge > poised_height + 10.)
      assert(demo.burrow.snap > 0. and demo.burrow.snap < 1.)
      assert(closing == opening and demo.burrow.face_size.y > open_lip.y)
      assert(frame.wind.extension > 0.99 and frame.cloud.visible)
      var contact := frame.cloud.position + frame.cloud.size * 0.5
      assert(contact.is_equal_approx(frame.trail * frame.CONTACT))
      demo._process(0.10)
      assert(demo.burrow.rise < lunge and demo.burrow.descent > 0.)
      assert(demo.burrow.mouth.get_shader_parameter("snap") == 1.)
      assert(demo.burrow.face_size.x < open_lip.x and demo.burrow.face_size.y > open_lip.y)
      assert(demo.burrow.radius == opening and demo.burrow.position == anchor)
      assert(demo.burrow.bed.get_shader_parameter("radius") == demo.burrow.radius)
      assert(frame.wind.clock - launch > 0.9 and frame.wind.recovery > 0.99)
      for i in 6:
        assert(frame.wind.stones[i].x > poised[i].x + 100)
      assert(demo.count == 2 and frame.scatter > 0.9 and energy.text == "2")
      assert(frame.wind.get_shader_parameter("flight") > 0.0)
      assert(frame.bite == 1 and frame.fangs == 1)
      assert(frame.cloud.visible and demo.burrow.collapse > 0)
      assert(frame.to_global(frame.trail.origin).is_equal_approx(centre))
      demo._process(0.29)
      assert(not demo.burrow.visible and frame.cloud.visible)
      assert(frame.to_global(frame.trail.origin).is_equal_approx(centre))
    demo._process(1.0)
    assert(frame.scatter == 0 and demo.card.position == home)
    assert(frame.bite == 0 and frame.vanish == 0)
  assert(frame.fangs == 0 and frame.gape > 0.1)
  demo._unhandled_key_input(key_event(KEY_TAB))
  demo._process(0)
  assert(demo.detail.visible and not demo.card.visible and demo.detail.material == frame.wind)
  demo._unhandled_key_input(key_event(KEY_H))
  demo._process(0)
  assert(demo.card.scale.is_equal_approx(Vector2.ONE * 0.8))
  assert(demo.card.position.y == demo.size.y - 50)
  assert(frame.socket.global_position.y < demo.size.y and demo.card.position.y + 160 > demo.size.y)
  motion.button_mask = 0
  motion.position = demo.card.get_global_transform_with_canvas() * Vector2(0, -95)
  demo._input(motion)
  demo._process(0.2)
  assert(demo.card.position.y == demo.size.y - 209 and demo.card.scale == Vector2.ONE)
  motion.position = Vector2.ZERO
  demo._input(motion)
  demo._process(0.2)
  assert(demo.card.position.y == demo.size.y - 50)
  demo._unhandled_key_input(key_event(KEY_V))
  demo._process(0)
  assert(not frame.socket.visible and not frame.background_wind.visible)
  assert(demo.card.visible and demo.card.scale.x < 1 and not frame.visible)
  assert(demo.surface.texture == art and not demo.surface.material and not demo.detail.material)
  demo._unhandled_key_input(key_event(KEY_R))
  demo._unhandled_key_input(key_event(KEY_S))
  demo._unhandled_key_input(key_event(KEY_D))
  demo._process(1.0)
  assert(demo.clock == 0.25 and demo.count == 4 and frame.tension > 0)
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(1.0)
  assert(demo.clock == 0.25 and demo.count == 4)
  demo._unhandled_key_input(key_event(KEY_SPACE))
  demo._process(2.8)
  assert(demo.count == 5 and energy.text == "2")
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(0)
  assert(frame.visible and demo.surface.material == frame.wind and demo.count == 4)
  assert(energy.text == "1" and frame.tension == 0 and frame.scatter == 0)
  assert(frame.wind.clock == 0 and frame.wind.stones == start)
  demo._unhandled_key_input(key_event(KEY_1))
  demo._unhandled_key_input(key_event(KEY_D))
  demo._process(0.9)
  assert(frame.fangs == 1 and demo.count == 1)
  demo._process(0.03)
  demo._process(0.2)
  assert(frame.bite == 1 and frame.fangs == 1 and demo.count == 2)

func check_escape_runtime(preview: CardPreview, scene: PackedScene) -> void:
  var sand := [1]
  var copies := []
  var cards := []
  for i in 2:
    var card := preview.make_card(preview, "frantic_escape")
    card.position = Vector2(445 + i*265, root.get_visible_rect().size.y - 50)
    var frame = scene.instantiate()
    card.get_node("%OverlayContainer").add_child(frame)
    frame.bind_card("frantic_escape", card.get_node("%Portrait"), func(): return sand[0])
    frame.set_process(false)
    frame._process(0.05)
    copies.append(frame)
    cards.append(card)
  var first = copies[0]
  var other = copies[1].effect
  var fx = first.effect
  assert(fx.worm == other.worm and fx.socket != other.socket and fx.cloud != other.cloud)
  assert(fx.grains.multimesh == other.grains.multimesh)
  assert(fx.grains.material != other.grains.material)
  assert(fx.dunes != other.dunes and fx.gusts.passes != other.gusts.passes)
  assert(fx.gusts != other.gusts)
  assert(fx.wind != other.wind)
  var idle: PackedVector4Array = other.wind.get_shader_parameter("stones").duplicate()
  assert(fx.fangs == 1 and other.fangs == 1)
  var wood = fx.foreground_wind.material.get_shader_parameter("wood")
  assert(wood.resource_path == fx.Crosswind.WOOD)
  assert(wood == other.foreground_wind.material.get_shader_parameter("wood"))
  for mat in [fx.foreground_wind.material,fx.background_wind.material]:
    assert(mat.get_shader_parameter("has_sand"))
    assert(mat.get_shader_parameter("clouds").resource_path == fx.Crosswind.CLOUD)
    assert(mat.get_shader_parameter("sand").resource_path == fx.Crosswind.SAND)
  # Simulate two copies, a cost increase, a discount and a hidden value.
  var energy := cards[0].get_node("%EnergyLabel") as Label
  var calm: float = other.wind_level
  var origin: float = fx.wind_time
  energy.text = "3"
  first._process(.06)
  assert(fx.displayed_cost == 3 and fx.wind_level > calm and fx.wind_level < fx.strength_for_cost(3))
  assert(fx.wind_time > origin and fx.wind_time-origin < .13)
  first._process(.45)
  assert(fx.wind_level == fx.strength_for_cost(3) and other.wind_level == calm)
  assert(fx.fangs == 1. and other.fangs == 1.)
  energy.text = "0"
  first._process(.6)
  assert(fx.displayed_cost == 0 and fx.wind_level == 0.)
  for unknown in ["?", "X", "", "-1"]:
    energy.text = unknown
    first._process(.3)
    assert(fx.displayed_cost == 1 and fx.wind_level == calm)
  energy.text = "1"
  first.escape_generated(.12)
  first._process(.06)
  assert(fx.pulse.z == 0.)
  first._process(.31)
  assert(fx.pulse.x == 0. and fx.pulse.z > .99 and other.pulse.z == 0.)
  for mat in [fx.dunes, fx.grains.material, fx.foreground_wind.material, fx.background_wind.material]:
    assert(mat.get_shader_parameter("pulse") == fx.pulse)
    assert(mat.get_shader_parameter("storm") == Vector2(fx.wind_time,fx.wind_level))
  first.card_drawn()
  first._process(.18)
  assert(fx.pulse.x < 0. and fx.pulse.z > .99 and not fx.cloud.visible)
  first._process(.59)
  assert(fx.pulse.z == 0.)
  first.begin_drag()
  cards[0].position.y -= 315
  first._process(0.15)
  assert(is_equal_approx(fx.grains.material.get_shader_parameter("phase"), fx.phase))
  assert(is_equal_approx(other.grains.material.get_shader_parameter("phase"), other.phase))
  assert(fx.phase > other.phase)
  assert(fx.foreground_wind.mesh == other.foreground_wind.mesh)
  assert(fx.foreground_wind.material != other.foreground_wind.material)
  assert(fx.foreground_wind.material.get_shader_parameter("storm") != other.foreground_wind.material.get_shader_parameter("storm"))
  assert(fx.burrow.mouth != other.burrow.mouth)
  assert(fx.burrow.mouth.get_shader_parameter("shut") == other.worm.shut)
  assert(fx.wind_time > other.wind_time)
  assert(fx.wind.get_shader_parameter("stones") != idle)
  assert(other.wind.get_shader_parameter("stones") == idle)
  var anchor: Vector2 = fx.burrow.get_global_transform_with_canvas().origin
  cards[0].position.x += 97
  cards[0].rotation = 0.1
  first._process(0.05)
  assert(fx.burrow.visible and not other.burrow.visible)
  assert(fx.lean > .4 and other.lean == 0.)
  assert(is_equal_approx(fx.dunes.get_shader_parameter("pull").y, fx.lean))
  assert(is_equal_approx(fx.wind.get_shader_parameter("stride_cue").z, fx.lean))
  first.hide()
  assert(not fx.socket.visible and not fx.background_wind.visible and not fx.burrow.visible)
  first.show()
  assert(fx.socket.visible and fx.background_wind.visible and fx.burrow.visible)
  assert(fx.background_wind.global_transform.is_equal_approx(fx.foreground_wind.global_transform))
  assert(fx.burrow.foot_axis.is_equal_approx(fx.get_global_transform_with_canvas().x))
  assert(fx.burrow.front_skin.get_shader_parameter("wrists") != fx.burrow.rear_skin.get_shader_parameter("wrists"))
  assert(fx.burrow.get_global_transform_with_canvas().origin.is_equal_approx(anchor))
  first.finish_play(false)
  first._process(0.3)
  assert(not fx.burrow.visible and not fx.cloud.visible)
  assert(fx.lean == 0. and fx.pulse.z == 0. and fx.wind_level == calm)
  first.begin_drag()
  first._process(0.05)
  var landing: Vector2 = fx.burrow.get_global_transform_with_canvas().origin
  first.finish_play(true)
  first.escape_played()
  cards[0].position.y -= 190
  first._process(0.12)
  assert(fx.cloud.visible and not other.cloud.visible)
  assert(fx.pulse.x == fx.CONTACT.x and fx.pulse.z > .95 and other.pulse.z == 0.)
  assert(fx.scatter > .9 and other.scatter == 0.)
  energy.text = "2"
  assert(fx.wind.extension > 0.9 and fx.wind.recovery > 0)
  assert(other.wind.extension == 0 and other.wind.stones == idle)
  assert(fx.trail == Transform2D.IDENTITY)
  # The last dust must stay put while the game turns the card into discard.
  first._process(0.12)
  assert(fx.wind_level > calm and other.wind_level == calm)
  var dust: Transform2D = fx.cloud.get_global_transform_with_canvas()
  cards[0].rotation += 0.9
  cards[0].scale *= 0.6
  cards[0].position += Vector2(165, 83)
  first._process(0.1)
  assert(fx.cloud.visible and fx.cloud.get_global_transform_with_canvas().is_equal_approx(dust))
  assert(fx.lift == 0. and fx.burrow.visible and fx.burrow.collapse > .6)
  assert(fx.burrow.get_global_transform_with_canvas().origin.is_equal_approx(landing))
  assert((fx.get_global_transform_with_canvas() * fx.trail).is_equal_approx(fx.launch))
  sand[0] = 2
  for tick in 65:
    for frame in copies:
      frame._process(1.0 / 60.0)
  for frame in copies:
    assert(frame.effect.fangs == 0 and not frame.effect.cloud.visible)
    assert(frame.effect.wind_level == frame.effect.strength_for_cost(2 if frame == first else 1))
    assert(not frame.effect.burrow.visible and not frame.effect.burrow.foreground.visible)
    var socket = frame.effect.socket
    var floor_fx = frame.effect.burrow
    var back = frame.effect.background_wind
    var grains = frame.effect.grains
    frame.detach()
    assert(not back.visible)
    assert(not socket.visible and not floor_fx.visible and not grains.is_visible_in_tree())
    frame.queue_free()
    await process_frame
    assert(not is_instance_valid(back))
    assert(not is_instance_valid(socket) and not is_instance_valid(floor_fx) and not is_instance_valid(grains))
  for card in cards:
    card.queue_free()

func check_wither_runtime(preview: Node, scene: PackedScene) -> void:
  var cards := []
  var views := []
  var levels := [0, 1, 38]
  var selected := [-1]
  for i in levels.size():
    var card: Control = preview.make_card(preview, "wither")
    card.position = Vector2(270+i*365, 344)
    var view = scene.instantiate()
    card.get_node("%OverlayContainer").add_child(view)
    view.bind_card("wither", card.get_node("%Portrait"), func(): return levels[i],
      true, true, func(): return selected[0] == i)
    view.set_process(false)
    cards.append(card)
    views.append(view)
    var fx = view.effect
    assert(fx.level == levels[i] and fx.grip.stage == i and fx.art.stage == i)
    assert(fx.art == view.surface and fx.art.scale.is_equal_approx(Vector2(.25,.25)))
    assert(not fx.art.ink.get_shader_parameter("changing") and view.age > 1.)
    assert(fx.strike == fx.RESOLVE and fx.draw_age == fx.DRAW_TIME)
    assert(fx.pressure.copies.is_empty() and not fx.pressure.visible)
    if i:
      assert(fx.grip.mesh == views[0].effect.grip.mesh and fx.art.mesh == views[0].effect.art.mesh)
      assert(fx.grip.ink != views[0].effect.grip.ink and fx.art.ink != views[0].effect.art.ink)
  var first = views[0]
  var next = views[1]
  var high = views[2]
  first.card_drawn()
  selected[0] = 1
  for view in views:
    view._process(.32)
  assert(is_equal_approx(first.effect.draw_age,.32) and next.effect.draw_age == next.effect.DRAW_TIME)
  assert(first.effect.focus == 0. and next.effect.focus > .9 and high.effect.focus == 0.)
  assert(next.age > 1. and next.effect.level == 1)
  levels[0] = 1
  first._process(.06)
  assert(first.age == 0. and first.effect.grip.ink.get_shader_parameter("previous") == 0)
  assert(first.effect.art.ink.get_shader_parameter("changing"))
  assert(first.effect.art.ink.get_shader_parameter("before") == first.effect.grip.portraits[0])
  levels[2] = 39
  high._process(.06)
  assert(high.age == 0. and high.effect.level == 39 and high.effect.art.stage == 2)
  assert(not high.effect.art.ink.get_shader_parameter("changing"))
  assert(high.effect.grip.ink.get_shader_parameter("previous") == 2)
  # Only this copy winds up. Never start an impact on a timer if the game
  # has yet to invoke the damage wrapper for this card.
  selected[0] = -1
  for travel in [.25,.10,.01]:
    next.status_triggered(travel)
    next._process(travel*.5)
    assert(is_equal_approx(next.effect.strike, next.effect.WINDUP*.5))
    next._process(.6)
    assert(next.effect.strike == next.effect.WINDUP and not next.effect.pressure.visible)
    next.wither_strike()
    assert(is_equal_approx(next.effect.strike,next.effect.CONTACT))
    assert(next.effect.pressure.visible and next.effect.pressure.form == 1)
    assert(next.effect.art.ink.get_shader_parameter("strike") == next.effect.grip.ink.get_shader_parameter("strike"))
    assert(first.effect.strike == first.effect.RESOLVE and not high.effect.pressure.visible)
    next.wither_returned()
    assert(next.effect.strike == next.effect.RESOLVE and not next.effect.pressure.visible)
  # The instant path can reach damage without an observed play-pile tween.
  high.wither_strike()
  assert(high.effect.pressure.form == 2 and high.effect.pressure.visible)
  high._process(.9)
  assert(not high.effect.pressure.visible)
  high.wither_strike()
  var pressure = high.effect.pressure
  var overlay = high.surface
  for view in views:
    view.detach()
    view.queue_free()
  assert(not pressure.is_visible_in_tree() and not overlay.visible)
  await process_frame
  assert(not is_instance_valid(overlay) and not is_instance_valid(pressure))
  for card in cards:
    assert(card.get_node("%Portrait").get_child_count() == 0)
    card.queue_free()

func check_layers(preview: Node, scene: PackedScene) -> void:
  for id in CARDS:
    var card: Control = preview.make_card(preview, id)
    var portrait: TextureRect = card.get_node("%Portrait")
    var other := TextureRect.new()
    portrait.add_child(other)
    var count := portrait.get_child_count()
    var texture := portrait.texture
    var material := portrait.material
    for frame_only in [true, false]:
      var layer = scene.instantiate()
      card.get_node("%OverlayContainer").add_child(layer)
      layer.bind_card(id, portrait, func(): return 4 if id == "regret" else 3, frame_only, not frame_only, Callable(), card)
      layer.set_process(false)
      layer._process(0.05)
      layer._process(0.5)
      if id == "wither":
        layer.card_drawn()
        layer.status_triggered()
        layer.wither_strike()
        if frame_only:
          assert(layer.effect.art == null and layer.effect.pressure.visible)
          assert(layer.effect.pressure.ink.get_shader_parameter("frame_only"))
        else:
          assert(layer.effect.grip == null and layer.effect.pressure == null)
          assert(layer.effect.mist == null and layer.effect.get_child_count() == 0)
          assert(layer.surface == layer.effect.art and layer.surface.stage == 2)
          assert(is_equal_approx(layer.surface.ink.get_shader_parameter("strike"), layer.effect.CONTACT))
      if id == "beckon":
        layer.card_drawn()
        layer._process(0.88)
        if frame_only:
          assert(layer.effect.eye == null and layer.effect.tide != null)
          for head in layer.effect._head_positions:
            assert(absf(head.x) > 125.0)
          assert(layer.effect.tide.get_shader_parameter("pull") > 0.95)
        else:
          assert(layer.effect.tide == null and layer.effect.eye != null and layer.effect.get_child_count() == 0)
          assert(layer.surface.material.get_shader_parameter("glimmer") > 0.8)
        # Instant mode may skip the anticipation entirely.
        layer.beckon_strike()
        if frame_only:
          assert(layer.effect.tide.get_shader_parameter("warmth") == 1.0)
        else:
          assert(is_equal_approx(layer.surface.material.get_shader_parameter("flare"), Beckon.EYE_ACCENT))
      if id == "void":
        if frame_only:
          assert(layer.effect.vortex == null and layer.effect.rim != null and layer.effect.shards_fx != null)
        else:
          assert(layer.effect.rim == null and layer.effect.shards_fx == null and layer.effect.get_child_count() == 0)
      if id == "soot":
        layer.card_drawn()
        layer._process(.3)
        var active = layer.effect.rim if frame_only else layer.effect.portrait_fx
        assert(active.get_shader_parameter("arrival").y > .99)
        layer.read_state = func(): return 1
        layer._process(.18)
        assert(active.get_shader_parameter("air").y > .9)
        assert(layer.effect.flakes.is_visible_in_tree())
        assert(layer.effect.flakes.get_parent() == (layer.effect if frame_only else layer.surface))
        var quick := Control.new()
        card.get_node("%CardVfxContainer").add_child(quick)
        layer.exhaust_from_hand(quick,card)
        layer._process(.05)
        assert(layer.effect.burn == null and quick.get_child_count() == 0)
        quick.queue_free()
        assert(layer.effect.flakes.is_visible_in_tree())
        assert(layer.effect.ash.get_shader_parameter("art_only") != frame_only)
        assert(layer.effect.ash.get_shader_parameter("frame_only") == frame_only)
      if id == "frantic_escape":
        # A play can arrive directly on the table without a local drag.
        layer.escape_played()
        layer._process(0.1)
        if frame_only:
          assert(layer.effect.cloud.visible and layer.effect.artwork == null)
          assert(layer.effect.grains.is_visible_in_tree())
          assert(layer.effect.wind.extension == 0)
        else:
          assert(layer.effect.cloud == null and layer.effect.burrow == null)
          assert(layer.effect.grains == null)
          assert(layer.effect.foreground_wind == null and layer.effect.background_wind == null)
          assert(layer.surface.material == layer.effect.wind)
          assert(layer.effect.wind.extension > 0.99)
      if id == "regret":
        layer.status_triggered()
        layer._process(Regret.GATHER)
        assert(layer.effect.lifting and layer.effect.impact == 0.0)
        layer.regret_strike()
        layer._process(Regret.PEAK)
        var fx = layer.effect
        assert(fx.impact == 1.0 and fx.shadows.is_visible_in_tree())
        if frame_only:
          assert(fx.shadows.get_parent() == fx and fx.shadows.ink.get_shader_parameter("frame_only"))
          assert(fx.artwork == null and fx.rim != null and fx.fragments == null)
        else:
          assert(fx.shadows.get_parent() == layer.surface and fx.shadows.ink.get_shader_parameter("art_only"))
          assert(fx.rim == null and fx.artwork.resource_path.ends_with("/curse/regret.png"))
          assert(fx.fragments.get_parent() == layer.surface and fx.fragments.spray.get_shader_parameter("art_only"))
          assert(fx.fragments.is_visible_in_tree() and not fx.fragments.top_level)
      if id == "toxic":
        layer.status_triggered()
        layer._process(Toxic.PEAK)
        if frame_only:
          assert(layer.effect.rim.get_shader_parameter("surge") > 0.99)
          assert(layer.effect.artwork == null)
          assert(layer.effect.foam == null)
          assert(layer.effect.overflow.is_visible_in_tree())
          assert(layer.effect.surge_fx.get_shader_parameter("frame_only"))
          assert(layer.effect.wash.material.get_shader_parameter("frame_only"))
        else:
          assert(layer.surface.material.get_shader_parameter("surge") > 0.99)
          assert(layer.surface.texture.resource_path.ends_with("/toxic.png"))
          assert(layer.effect.foam.get_parent() == layer.surface and layer.effect.foam.is_visible_in_tree())
          assert(layer.effect.plume.visible and layer.effect.overflow == null)
        layer.toxic_played()
        layer._process(0.12)
        assert(layer.effect.clearing and layer.effect.surge == 0.0)
        if frame_only:
          assert(layer.effect.wake.get_shader_parameter("drain") > 0.4)
          assert(layer.surface == null and layer.effect.plume == null)
          assert(not layer.effect.overflow.visible and not layer.effect.wash.visible)
        else:
          assert(layer.effect.portrait_fx.get_shader_parameter("drain") > 0.4)
          assert(not layer.effect.plume.visible and not layer.effect.visible)
        layer.toxic_returned()
        layer._process(0.02)
        assert(not layer.effect.clearing and layer.effect.speed == 1.0)
      if id in ["dazed", "burn", "toxic", "soot"]:
        if frame_only:
          assert(layer.effect.portrait_fx == null and layer.effect.rim != null)
        else:
          assert(layer.effect.rim == null and layer.effect.portrait_fx != null)
          assert(layer.effect.get_child_count() == 0)
      if id == "dazed":
        assert(not layer.effect.uses_custom_draw)
        if frame_only:
          var glows: MultiMeshInstance2D = layer.effect.get_child(1)
          assert(glows.multimesh.instance_count == 2)
        else:
          assert(layer.effect.glows_fx == null and layer.effect.flock_fx == null)
      if id == "guilty":
        assert(layer.effect.animate_art != frame_only)
        layer.guilty_defer()
        assert(not layer.guilty_waiting() and not layer.guilty_on_map(preview))
        if frame_only:
          assert(layer.surface==null and portrait.get_child_count()==count)
          assert(layer.effect.spectral and layer.effect.frame_sheet.visible)
        else:
          assert(not layer.effect.frame_sheet and not layer.effect.spectral)
          assert(layer.surface.get_parent()==portrait and layer.surface.visible)
      elif id == "debris":
        assert(layer.effect.show_art != frame_only and layer.effect.show_frame == frame_only)
        assert(portrait.get_child_count() == count)
        if frame_only:
          assert(not layer.effect.art and not layer.effect.sky)
          assert(layer.effect.hardware and layer.effect.edge)
        else:
          assert(not layer.effect.edge and not layer.effect.hardware)
          assert(layer.surface.get_parent()==card.get_node("%PortraitCanvasGroup"))
      elif id == "bad_luck":
        assert(layer.effect.show_art != frame_only and layer.effect.show_frame == frame_only)
        assert(layer.surface == null and portrait.get_child_count() == count)
        assert(layer.effect.stage == null)
        if frame_only:
          assert(layer.effect.sheet == null and layer.effect.surface == null and layer.effect.faults == null)
          assert(layer.effect.chips.size() == 2)
          assert(card.get_node("%PortraitCanvasGroup").visible and card.get_node("%Frame").visible)
        else:
          assert(layer.effect.sheet != null and layer.effect.surface != null and layer.effect.faults != null)
          assert(layer.effect.chips.is_empty())
          assert(not card.get_node("%PortraitCanvasGroup").visible)
      elif id == "normality":
        assert(layer.effect.stamp.visible == (not frame_only))
        assert(layer.effect.queen.border.is_visible_in_tree() == frame_only)
      elif frame_only:
        assert(layer.surface == null and layer.effect.visible)
        assert(portrait.get_child_count() == count)
      else:
        assert(layer.surface.get_parent() == portrait and layer.surface.material)
        assert(not layer.effect.visible and layer.surface.visible)
      if id == "ascenders_bane":
        var vfx := Control.new()
        card.get_node("%CardVfxContainer").add_child(vfx)
        layer.exhaust_from_hand(vfx)
        if frame_only:
          assert(layer.effect.rim.get_shader_parameter("frame_only"))
          assert(layer.effect.wake.material.shader == Bane.Wake.Shroud)
          assert(layer.effect.visible and layer.effect.wake.get_child_count() == 0)
        else:
          assert(vfx.get_child_count() == 0)
        vfx.queue_free()
      assert(portrait.texture == texture and portrait.material == material)
      layer.detach()
      if id == "bad_luck":
        assert(card.get_node("%PortraitCanvasGroup").visible and card.get_node("%Frame").visible)
      layer.queue_free()
      await process_frame
      assert(portrait.get_child_count() == count and other.get_parent() == portrait)
    card.queue_free()

func check_normality_preview() -> void:
  var preview = load("res://preview/normality.tscn").instantiate()
  root.add_child(preview)
  preview.set_process(false)
  assert(preview.taut and preview.frame.taut)
  preview._input(key_event(KEY_B))
  preview._input(key_event(KEY_TAB))
  assert(preview.hand and preview.neighbors.size() == 4)
  for count in [1, 2]:
    preview._input(key_event(KEY_RIGHT))
    preview._process(.6)
    assert(preview.frame.count == count and preview.locks.is_empty())
  preview._input(key_event(KEY_RIGHT))
  preview._process(.21)
  assert(preview.locks.size() == 4)
  var left: HandLock = preview.locks[0]
  var far: HandLock = preview.locks[2]
  assert(left.cast.origin == preview.frame and far.cast.origin == left)
  assert(left.cast.visible and not far.cast.visible and left.progress == Vector3.ZERO)
  assert(left.corners.modulate.a == 0.0 and far.corners.modulate.a == 0.0)
  preview._process(.16)
  assert(left.progress.x > 0.0 and far.progress == Vector3.ZERO and far.cast.visible)
  assert(left.corners.modulate.a > 0.0 and far.corners.modulate.a == 0.0)
  preview._process(.63)
  assert(not left.cast and not far.cast and far.progress == Vector3.ONE)
  assert(left.corners.visible and not left.corners.taut)
  # The long Burn description must sit above its lower run. Both passes
  # share one continuous strand and the same sealed tint as Normality.
  var source = preview.frame.queen
  assert(far.corners.lower and far.corners.lower.material == far.corners.strands.material)
  assert(far.corners.metal.get_shader_parameter("split_body"))
  for seal in preview.locks:
    assert(seal.corners.strands.texture == source.strands.texture)
    assert(seal.corners.metal.shader == source.metal.shader)
    # The lock stops ticking after impact. Its free ends still have
    # a shader clock, including the pass behind long descriptions.
    assert(seal.corners.metal.get_shader_parameter("hand_phase") >= 0.0)
    assert(seal.corners.border.self_modulate.is_equal_approx(source.border.self_modulate))
    assert(seal.corners.glow.self_modulate.is_equal_approx(source.glow.self_modulate))
    assert(not seal.is_processing())
  preview._input(key_event(KEY_Q))
  preview._process(.01)
  assert(preview.bindings.size() == 2 and not preview.frame.queen.visible)
  assert(preview.frame.stamp.visible and preview.frame.stamp.clasp.get_shader_parameter("soulbound"))
  assert(left == preview.locks[0] and left.clasp.get_shader_parameter("soulbound"))
  assert(not left.corners.visible and far.corners.visible)
  assert(not preview.locks[1].clasp.get_shader_parameter("soulbound"))
  var stock: Control = preview.bindings[1]
  preview._input(key_event(KEY_D))
  preview._process(.12)
  assert(preview.frame.departed and preview.locks.size() == 5)
  assert(preview.locks[0].motion == HandLock.Motion.FALLING)
  assert(not far.corners.strands.visible and not far.corners.lower.visible)
  assert(far.corners.tint.modulate.a > 0.0 and far.corners.tint.modulate.a < .5)
  assert(preview.locks[-1].clasp.get_shader_parameter("soulbound"))
  assert(stock.is_visible_in_tree() and stock.get_parent() == preview.neighbors[0].get_node("%OverlayContainer"))
  preview._process(1.0)
  assert(not preview.frame.departed and preview.locks.size() == 4)
  assert(not preview.frame.queen.visible and preview.locks[0].clasp.get_shader_parameter("soulbound"))
  preview._input(key_event(KEY_Q))
  assert(preview.frame.queen.visible and not preview.locks[0].clasp.get_shader_parameter("soulbound"))
  preview._input(key_event(KEY_S))
  preview._input(key_event(KEY_X))
  preview._process(.2)
  assert(preview.locks[0].motion == HandLock.Motion.SHATTERING)
  assert(is_equal_approx(preview.locks[0].elapsed, .05))
  preview._unhandled_key_input(key_event(KEY_R))
  preview._process(.01)
  assert(preview.locks.is_empty() and not preview.frame.departed and not preview.slow)
  preview._input(key_event(KEY_B))
  preview._process(.17)
  var before: Vector4 = preview.frame.drive
  preview._process(.35)
  assert(preview.frame.drive.y - before.y > 30.0)
  assert(preview.frame.queen.visible and preview.frame.queen.metal.get_shader_parameter("taut"))
  preview._input(key_event(KEY_3))
  preview._process(.5)
  var caught: Vector4 = preview.frame.drive
  preview._process(1.3)
  assert(is_equal_approx(caught.x, preview.frame.drive.x) and is_equal_approx(caught.y, preview.frame.drive.y))
  assert(preview.locks[2].corners.taut)
  assert(preview.locks[2].corners.border.self_modulate.is_equal_approx(source.border.self_modulate))
  preview._input(key_event(KEY_Q))
  assert(not preview.frame.queen.visible and not preview.locks[0].corners.visible)
  preview._unhandled_key_input(key_event(KEY_R))
  preview._input(key_event(KEY_X))
  preview._process(.6)
  assert(preview.plays == 3 and preview.locks.size() == 4)
  preview._process(.31)
  assert(preview.leaving == preview.Exit.EXHAUST)
  preview._unhandled_key_input(key_event(KEY_V))
  preview._process(.01)
  assert(not preview.frame.visible and not preview.locks[0].visible)
  preview.free()

func check_normality_hand(preview: CardPreview, scene: PackedScene) -> void:
  var packed := load("res://Sts2DynamicCards/normality/hand_lock.tscn") as PackedScene
  var hand := Control.new()
  preview.add_child(hand)
  var source := preview.make_card(hand, "normality")
  source.position = Vector2(315, 307)
  source.rotation = .12
  var frame := scene.instantiate()
  source.get_node("%OverlayContainer").add_child(frame)
  frame.bind_card("normality", source.get_node("%Portrait"), func(): return 3)
  frame.set_process(false)
  frame._process(.07)
  assert(frame.effect.taut and frame.effect.count == 3 and frame.effect.stamp.visible)
  frame.normality_bound(true)
  assert(not frame.effect.queen.visible and frame.effect.stamp.clasp.get_shader_parameter("soulbound"))
  frame.normality_bound(false)
  assert(frame.effect.queen.visible and not frame.effect.stamp.clasp.get_shader_parameter("soulbound"))
  # An early reset or discard must not conjure a second strand or a lock.
  frame.effect.pose(1.0, 1, .7)
  frame.effect.pose(1.05, 0, .05)
  assert(frame.effect.stamp.progress == Vector3.RIGHT)
  frame.effect.pose(1.5, 1, .7)
  frame.normality_left(hand, false)
  var partial := hand.get_child(-1) as HandLock
  assert(partial.progress == Vector3.RIGHT and not frame.effect.queen.visible)
  partial._process(.6)
  frame.normality_returned()
  frame._process(.07)
  assert(frame.effect.stamp.progress == Vector3.ONE and frame.effect.queen.visible)
  var seals: Array[HandLock] = []
  for i in 3:
    var view := preview.make_card(hand, "slimed")
    var portrait := view.get_node("%Portrait") as TextureRect
    var children := portrait.get_child_count()
    var seal := packed.instantiate() as HandLock
    view.get_node("%OverlayContainer").add_child(seal)
    seals.append(seal)
    seal.catch_hand(i != 1, i != 0, .02 * i)
    assert(seal.progress == Vector3.ZERO)
    seal._process(.045)
    assert(seal.progress.x > 0.0 and seal.progress.z == 0.0)
    seal._process(.5)
    assert(seal.progress == Vector3.ONE and not seal.is_processing())
    assert(seal.clasp.get_shader_parameter("rim") == (i != 1))
    assert(seal.clasp.get_shader_parameter("art") == (i != 0))
    assert(portrait.get_child_count() == children)
  assert(seals[0].mesh == seals[1].mesh and seals[0].clasp != seals[1].clasp)
  seals[0].release(false)
  seals[1].release(true)
  seals[2].release(false, true)
  for seal in seals:
    seal._process(.1)
  assert(seals[0].motion == HandLock.Motion.FALLING and not seals[0].clasp.get_shader_parameter("shatter"))
  assert(seals[1].motion == HandLock.Motion.SHATTERING and seals[1].clasp.get_shader_parameter("shatter"))
  assert(seals[2].motion == HandLock.Motion.RETURNING)
  assert(seals[2].clasp.get_shader_parameter("catch_amount").z < 1.0)
  # A departing source can be pooled before the broken halves finish.
  var start: Transform2D = frame.global_transform
  frame.normality_left(hand, true)
  var remains := hand.get_child(-1) as HandLock
  assert(remains.global_transform.is_equal_approx(start) and not frame.effect.stamp.visible)
  source.position = Vector2.ZERO
  frame.normality_returned()
  frame._process(.06)
  assert(frame.effect.stamp.visible and remains.global_transform.is_equal_approx(start))
  frame.detach()
  source.queue_free()
  for seal in seals:
    seal._process(.34)
  assert(seals[1].is_queued_for_deletion() and seals[2].is_queued_for_deletion())
  assert(not seals[0].is_queued_for_deletion())
  seals[0]._process(.2)
  remains._process(.5)
  await process_frame
  await process_frame
  for seal in seals:
    assert(not is_instance_valid(seal))
  assert(not is_instance_valid(remains))
  hand.free()

func check_regret(preview: CardPreview, scene: PackedScene) -> void:
  assert(Regret.aim_at(Vector2.ZERO).is_zero_approx())
  assert(Regret.aim_at(Vector2(-150,0)) == Vector2.LEFT)
  assert(Regret.aim_at(Vector2(0,211)) == Vector2.DOWN)
  assert(Regret.aim_at(Vector2(0,320)).is_zero_approx())
  var hand := [1]
  var copies := []
  for i in 2:
    var card := preview.make_card(preview, "regret")
    var layer = scene.instantiate()
    card.get_node("%OverlayContainer").add_child(layer)
    layer.bind_card("regret", card.get_node("%Portrait"), func(): return hand[0])
    layer.set_process(false)
    layer._process(0.05)
    copies.append(layer)
  var first = copies[0].effect
  var other = copies[1].effect
  assert(first.shadows.mesh == other.shadows.mesh and first.shadows.ink != other.shadows.ink)
  assert(first.fragments.mesh == other.fragments.mesh and first.fragments.spray != other.fragments.spray)
  assert(not first.fragments.visible and first.shadows.visible)
  assert(first.tension == 0.0 and first.cards == 1)
  var previous := 0.0
  for size in range(2, 11):
    hand[0] = size
    copies[0]._process(1.0)
    assert(first.cards == size and first.tension > previous and first.tension < 1.0)
    previous = first.tension
  hand[0] = 4
  copies[0]._process(0.06)
  assert(first.tension > Regret.pressure_for(4) and first.tension < previous)
  for layer in copies:
    layer._process(1.2)
    assert(layer.effect.tension == Regret.pressure_for(4))
  # The final draw and lift can fit inside a single 50 ms sampling interval.
  hand[0] = 5
  copies[0].status_triggered()
  copies[0]._process(Regret.GATHER)
  assert(first.lifting and first.cards == 5 and first.impact == 0.0)
  assert(not first.fragments.visible and first.withdrawal == 0.0)
  assert(first.shadows.ink.get_shader_parameter("motion").y == 1.0)
  hand[0] = 0
  copies[0].regret_strike()
  copies[0]._process(Regret.PEAK)
  assert(first.cards == 5 and first.impact == 1.0 and other.impact == 0.0)
  var motion: Vector4 = first.shadows.ink.get_shader_parameter("motion")
  assert(motion.y == 1.0 and motion.z > 8.0 and motion.w == 1.0)
  assert(first.portrait_fx.get_shader_parameter("motion") == motion)
  assert(first.rim.get_shader_parameter("motion") == motion)
  assert(first.fragments.visible and first.fragments.top_level and not other.fragments.visible)
  var origin: Transform2D = first.fragments.global_transform
  assert(origin.is_equal_approx(first.global_transform))
  # The grips pull back while the fragments keep flying from the impact
  # point. They must never rotate or shrink with the departing card.
  copies[0]._process(0.06)
  assert(first.withdrawal > 0.0 and first.withdrawal < 1.0)
  assert(is_equal_approx(first.shadows.ink.get_shader_parameter("withdraw"), first.withdrawal))
  copies[0]._process(Regret.RELEASE - first.elapsed + .001)
  assert(first.withdrawal == 1.0 and not first.shadows.visible and first.fragments.visible)
  copies[0].position += Vector2(120,-75)
  copies[0].rotation = .63
  copies[0].scale = Vector2.ONE * .42
  copies[0]._process(.07)
  assert(first.fragments.global_transform.is_equal_approx(origin))
  assert(not first.global_transform.is_equal_approx(origin))
  assert(not first.shadows.visible and first.fragments.visible)
  copies[1].status_triggered()
  copies[1]._process(0.01)
  assert(other.lifting and other.impact == 0.0)
  copies[1].regret_strike()
  copies[1]._process(Regret.PEAK)
  assert(other.cards == 4) # Fall back to the last hand if the snapshot is unavailable.
  hand[0] = 1
  copies[0].regret_returned()
  copies[0]._process(0.01)
  assert(not first.resolving and first.tension == 0.0 and other.impact == 1.0)
  assert(not first.fragments.visible and first.shadows.visible and first.withdrawal == 0.0)
  copies[1]._process(Regret.DURATION)
  assert(other.impact == 0.0 and not other.resolving)
  assert(not other.shadows.visible and not other.fragments.visible)
  # Change the number at lift-off before the next state poll, then
  # simulate the hand emptying while this copy travels to the centre.
  for count in [4, 3, 1, 2, 10]:
    var layer = copies[1]
    hand[0] = count
    layer.status_triggered()
    layer._process(Regret.GATHER)
    hand[0] = 0
    layer.regret_strike()
    layer._process(Regret.PEAK)
    var pose: Vector4 = other.shadows.ink.get_shader_parameter("motion")
    var tug: Vector2 = other.shadows.ink.get_shader_parameter("tug")
    assert(other.cards == count and other.portrait_fx.get_shader_parameter("tug") == tug)
    assert(other.fragments.visible == (count >= 4))
    if count == 1:
      assert(other.grip == Regret.Grip.ANKLE and pose.y == 0.0 and tug == Vector2.RIGHT)
    elif count <= 3:
      assert(other.grip == Regret.Grip.BIND and pose.y == 0.5 and tug.x == 0.0)
      assert(is_equal_approx(tug.y, .76 if count == 2 else 1.0))
    else:
      assert(other.grip == Regret.Grip.TEAR and pose.y == 1.0 and tug == Vector2.ZERO)
    assert(pose.w == (1.0 if count >= 4 else 0.0))
    layer._process(Regret.RELEASE)
    assert(not other.shadows.visible)
    layer.regret_returned()
  hand[0] = 1
  # A cancelled lift never tears. An instant hit may arrive without a lift.
  copies[0].status_triggered()
  copies[0]._process(Regret.DURATION)
  assert(first.impact == 0.0 and not first.resolving)
  assert(first.shadows.visible and not first.fragments.visible)
  hand[0] = 6
  copies[0].regret_strike()
  copies[0]._process(Regret.PEAK)
  assert(first.impact == 1.0 and first.cards == 6)
  copies[0].regret_returned()
  copies[0].get_parent().get_owner().scale = Vector2.ZERO
  copies[0]._process(.02)
  assert(first.reach.is_finite() and first.impact == 0.0)
  var shadow = first.shadows
  var burst = other.fragments
  hand[0] = 4
  copies[1].regret_strike()
  copies[1]._process(Regret.PEAK)
  assert(burst.visible)
  for layer in copies:
    layer.detach()
    assert(not layer.surface.visible and not layer.read_state.is_valid())
    layer.get_parent().get_owner().queue_free()
  assert(not burst.visible)
  await process_frame
  assert(not is_instance_valid(shadow) and not is_instance_valid(burst))

func check_wither_comparison() -> void:
  var demo = load("res://preview/wither.tscn").instantiate()
  demo.compare = true
  root.add_child(demo)
  demo.set_process(false)
  demo._process(.1)
  assert(demo.samples.size() == 3)
  for i in 3:
    var sample = demo.samples[i]
    assert(sample.level == i and sample.frame.level == i and sample.art.stage == i)
    assert(sample.art.mesh == demo.samples[0].art.mesh)
    assert(sample.frame.grip.mesh == demo.samples[0].frame.grip.mesh)
    assert(sample.frame.grip.visible and not sample.frame.legacy)
    assert(sample.frame.grip.ink.get_shader_parameter("form_index") == i)
    assert(sample.frame.grip.ink.get_shader_parameter("previous") == i)
    assert(sample.art.ink.get_shader_parameter("artwork") == sample.frame.grip.portraits[i])
    assert(not sample.art.ink.get_shader_parameter("changing"))
    if i:
      assert(sample.art.ink != demo.samples[0].art.ink)
      assert(sample.frame.grip.ink != demo.samples[0].frame.grip.ink)
      assert(sample.card.position.x > demo.samples[i-1].card.position.x)
  # B changes only the frame. Both renditions share the same time and portrait.
  var before = demo.samples[2].art.ink.get_shader_parameter("phase")
  demo._input(key_event(KEY_B))
  demo._process(0.)
  assert(not demo.refined and demo.automatic)
  assert(demo.samples[2].art.ink.get_shader_parameter("phase") == before)
  for sample in demo.samples:
    assert(not sample.frame.grip.visible and sample.frame.legacy.visible)
    assert(sample.frame.legacy.stage == sample.level and sample.art.visible)
  demo._input(key_event(KEY_B))
  demo._input(key_event(KEY_D))
  demo._process(.32)
  assert(not demo.automatic and demo.refined)
  for sample in demo.samples:
    assert(is_equal_approx(sample.frame.grip.ink.get_shader_parameter("draw_age"),.32))
    assert(not sample.frame.pressure.visible)
  demo._input(key_event(KEY_ENTER))
  demo._process(.27)
  assert(not demo.frame.pressure.visible)
  demo._process(.15)
  for sample in demo.samples:
    assert(is_equal_approx(sample.frame.grip.ink.get_shader_parameter("strike"),.42))
    assert(sample.frame.grip.ink.get_shader_parameter("strike") == sample.art.ink.get_shader_parameter("strike"))
    var stamp = sample.frame.pressure
    assert(stamp.is_visible_in_tree() and stamp.form == sample.level)
    assert(stamp.ink.get_shader_parameter("form_index") == sample.level)
    assert(stamp.copies.size() == 2)
    for copy in stamp.copies:
      assert(copy.copy_mode == BackBufferCopy.COPY_MODE_RECT)
  # A squeeze imprints one location. Changing focus cannot drag that
  # location around. Changing the card scale must move the screen reads.
  var middle = demo.samples[1]
  var imprint = middle.frame.pressure
  var stamp_time = imprint.start_time
  var band = imprint.copies[0].rect
  demo.pointer = middle.area.get_center()
  demo._unhandled_key_input(key_event(KEY_H))
  demo._process(.26)
  assert(middle.focus > .8 and imprint.ink.get_shader_parameter("focus") == 0.)
  assert(is_equal_approx(imprint.start_time, stamp_time))
  assert(imprint.copies[0].rect.size.x < band.size.x)
  demo._input(key_event(KEY_B))
  demo._process(0.)
  assert(not imprint.visible)
  demo._input(key_event(KEY_B))
  demo._process(.08)
  assert(imprint.visible)
  assert(imprint.ink.get_shader_parameter("focus") == 0.)
  demo._process(.42)
  assert(not imprint.visible)
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(.1)
  click(demo, Vector2.ZERO, true)
  assert(demo.automatic)
  demo._input(key_event(KEY_TAB))
  demo._process(.05)
  var move := InputEventMouseMotion.new()
  move.position = demo.get_global_transform_with_canvas() * demo.samples[1].area.get_center()
  demo._input(move)
  click(demo, demo.samples[2].area.get_center(), true)
  demo._process(1.25)
  assert(not demo.automatic and demo.slow and is_equal_approx(demo.strike, .4))
  assert(demo.samples[0].focus == 0.0 and demo.samples[1].focus > .9)
  for sample in demo.samples:
    assert(not sample.card.visible and sample.art.get_parent() == demo)
    assert(is_equal_approx(sample.art.ink.get_shader_parameter("strike"), .4))
    assert(not sample.frame.pressure.is_visible_in_tree())
  demo._unhandled_key_input(key_event(KEY_V))
  demo._process(.1)
  assert(not demo.samples[0].art.ink.get_shader_parameter("animated"))
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(.1)
  assert(demo.automatic and not demo.close_up and demo.strike == demo.RESOLVE)
  for sample in demo.samples:
    assert(sample.card.visible and sample.art.get_parent() == sample.surface)
    assert(sample.art.ink.get_shader_parameter("animated"))
  demo.free()

func check_regret_comparison() -> void:
  var demo = load("res://preview/regret.tscn").instantiate()
  demo.compare = true
  root.add_child(demo)
  demo.set_process(false)
  demo._process(.1)
  assert(demo.samples.size() == 3)
  var previous_cover := -1.0
  var home_x := []
  for sample in demo.samples:
    home_x.append(sample.card.position.x)
    assert(sample.fx.current == demo.frame.current)
    var orbit: Vector4 = sample.fx.shadows.ink.get_shader_parameter("motion")
    assert(orbit.y > previous_cover)
    previous_cover = orbit.y
    var mist: Texture2D = sample.fx.portrait_fx.get_shader_parameter("mist")
    assert(mist.resource_path.ends_with("/noise_cloud_seamless.png"))
  click(demo, demo.samples[1].card.position, true)
  demo._process(.5)
  assert(not demo.automatic and demo.slow)
  for sample in demo.samples:
    assert(sample.fx.lifting and sample.fx.impact == 0.0)
  demo._process(.64)
  for i in 3:
    var sample = demo.samples[i]
    assert(sample.fx.cards == [1,3,4][i] and sample.fx.grip == i)
    assert(sample.fx.current == demo.frame.current)
    assert(sample.fx.impact == 1.0 and sample.fx.fragments.visible == (i == 2))
    if i > 0:
      assert(sample.card.position.x > demo.samples[i-1].card.position.x)
  demo._process(.45)
  for i in 3:
    var sample = demo.samples[i]
    assert(not sample.fx.shadows.visible)
    assert(is_equal_approx(sample.card.position.x, home_x[i]))
    assert(sample.card.rotation == 0.0 and sample.card.modulate.a == 1.0)
  demo._process(2.0)
  for sample in demo.samples:
    assert(sample.fx.shadows.visible and not sample.fx.fragments.visible)
  demo._unhandled_key_input(key_event(KEY_R))
  demo._process(.1)
  for sample in demo.samples:
    assert(sample.fx.shadows.visible and not sample.fx.fragments.visible)
  demo.free()

func attach_status(card: Control, scene: PackedScene, kind: String):
  var portrait: TextureRect = card.get_node("%Portrait")
  var texture := portrait.texture
  var material := portrait.material
  var frame = scene.instantiate()
  card.get_node("%OverlayContainer").add_child(frame)
  frame.bind_card(kind, portrait, Callable())
  frame.set_process(false)
  frame._process(0.016)
  assert(frame.surface.get_parent() == portrait)
  assert(frame.surface.mouse_filter == Control.MOUSE_FILTER_IGNORE)
  assert(frame.surface.material != null and frame.surface.texture == frame.effect.artwork)
  assert(portrait.texture == texture and portrait.material == material)
  return frame

func ground_point(frame) -> Vector2:
  return frame.effect.get_global_transform_with_canvas() * frame.effect.gel.get_shader_parameter("foot")

func check_runtime_status(preview: CardPreview, scene: PackedScene) -> void:
  var card := preview.make_card(preview, "slimed")
  var other := preview.make_card(preview, "slimed")
  var portrait: TextureRect = card.get_node("%Portrait")
  portrait.material = CanvasItemMaterial.new()
  var texture := portrait.texture
  var material := portrait.material
  var first = attach_status(card, scene, "slimed")
  var second = attach_status(other, scene, "slimed")
  card.scale = Vector2(0.8,0.8)
  var bottom := Vector2(320, card.get_viewport_rect().end.y - 3.0)
  card.position = bottom - SlimedPreview.SlimedFrame.REST * card.scale
  first._process(0.05)
  assert(first.effect.tip_lag.is_zero_approx())
  first.begin_drag()
  card.position += Vector2(36,-48)
  var dragged := card.get_global_transform()
  first._process(0.03)
  second._process(0.03)
  assert(first.effect.last_card.is_equal_approx(Vector2(45,-60)))
  assert(first.effect.tip_lag.x < 0.0 and first.effect.tip_lag.y > 0.0)
  assert(first.effect.gel.get_shader_parameter("foot").is_equal_approx(Vector2(-45,277)))
  assert(second.effect.tip_lag.is_zero_approx() and not second.dragging)
  assert(card.get_global_transform() == dragged)
  # Measure along the diagonal in card units, independently of game scale.
  var gel: ShaderMaterial = first.effect.gel
  var home := bottom - SlimedPreview.SlimedFrame.REST * card.scale
  var diagonal := Vector2(0.6,-0.8)
  card.position = home + diagonal * 179.0 * card.scale
  first._process(0.05)
  assert(ground_point(first).is_equal_approx(bottom))
  assert(gel.get_shader_parameter("snap") < 0.0)
  card.position = home + diagonal * 181.0 * card.scale
  first._process(0.02)
  assert(first.dragging and not first.snapped)
  assert(gel.get_shader_parameter("snap") >= 0.0)
  assert(ground_point(first).is_equal_approx(bottom))
  # Reversing direction and holding still never rejoin the strands.
  card.position = home + Vector2(12,-63)
  first._process(0.07)
  assert(gel.get_shader_parameter("snap") > 0.1)
  first._process(0.25)
  assert(gel.get_shader_parameter("tether") == 0.0)
  card.position += Vector2(-116,-90)
  first._process(0.03)
  assert(first.dragging and not first.snapped and first.effect.tip_lag.length() > 1.0)
  assert(gel.get_shader_parameter("tether") == 0.0)
  first.finish_play(false)
  first._process(0.02)
  assert(not first.snapped and gel.get_shader_parameter("tether") == 0.0)
  assert(second.effect.gel.get_shader_parameter("snap") < 0.0)

  # A new, short drag can still return intact.
  card.position = home
  first.begin_drag()
  card.position += Vector2(-24,-54)
  card.rotation = 0.10
  first._process(0.05)
  assert(ground_point(first).is_equal_approx(bottom))
  assert(gel.get_shader_parameter("tether") == 1.0)
  first.finish_play(false)
  first._process(0.18)
  assert(first.effect.gel.get_shader_parameter("snap") < 0.0)
  assert(first.effect.gel.get_shader_parameter("lift") < 0.65)
  assert(ground_point(first).is_equal_approx(bottom))
  first._process(2.0)
  assert(first.effect.last_card.is_zero_approx())
  assert(gel.get_shader_parameter("foot") == SlimedPreview.SlimedFrame.REST)
  assert(gel.get_shader_parameter("tether") == 0.0)
  # A single large motion must skip the long tether and keep tracking.
  card.rotation = 0.0
  card.position = home
  first.begin_drag()
  card.position.y -= 42.0
  first._process(0.02)
  assert(gel.get_shader_parameter("tether") == 1.0)
  card.position += Vector2(-310,-500)
  first.effect.force_update_transform()
  assert(gel.get_shader_parameter("tether") == 0.0)
  first._process(0.05)
  assert(first.dragging and not first.snapped and gel.get_shader_parameter("lift") == 1.0)
  assert(gel.get_shader_parameter("tether") == 0.0)
  var previous_tear: float = gel.get_shader_parameter("snap")
  first.finish_play(true)
  first._process(0.02)
  assert(first.snapped and gel.get_shader_parameter("snap") >= previous_tear)
  assert(gel.get_shader_parameter("tether") == 0.0)

  # Playing before the stretch limit still triggers a snap.
  card.scale = Vector2(0.65,0.65)
  bottom.x += 280.0
  card.position = bottom - SlimedPreview.SlimedFrame.REST * card.scale
  first.begin_drag()
  card.position.y -= 8.0
  first._process(0.02)
  assert(ground_point(first).is_equal_approx(bottom))
  first.finish_play(true)
  # Play-queue animation changes the parent transform before the snap ends.
  card.position += Vector2(40,-58)
  card.scale = Vector2(0.7,0.7)
  first._process(0.19)
  assert(ground_point(first).is_equal_approx(bottom))
  # A tween can still move the card after the overlay has processed.
  var lag: Vector2 = first.effect.tip_lag
  card.position += Vector2(-52,-29)
  card.scale = Vector2(0.77,0.77)
  first.effect.force_update_transform()
  assert(ground_point(first).is_equal_approx(bottom))
  assert(first.effect.tip_lag == lag)
  assert(first.effect.gel.get_shader_parameter("snap") > 0.0)
  assert(first.effect.gel.get_shader_parameter("lift") == 1.0)
  assert(second.effect.gel.get_shader_parameter("snap") < 0.0)
  first._process(0.3)
  assert(gel.get_shader_parameter("tether") == 0.0)
  assert(gel.get_shader_parameter("foot") == SlimedPreview.SlimedFrame.REST)
  # Auto-play can enter the play pile without any drag event.
  second.finish_play(true)
  second._process(0.1)
  assert(not second.dragging and second.effect.gel.get_shader_parameter("snap") > 0.0)
  assert(second.effect.gel.get_shader_parameter("foot") == SlimedPreview.SlimedFrame.REST)
  assert(second.effect.gel.get_shader_parameter("tether") == 0.0)
  card.position = bottom - SlimedPreview.SlimedFrame.REST * card.scale
  first.begin_drag()
  card.position.y -= 70.0
  first._process(0.05)
  first.finish_play(false)
  first.finish_play(true)
  first._process(0.05)
  assert(gel.get_shader_parameter("tether") == 0.0)
  assert(not first.effect.is_transform_notification_enabled())

  # A fast exhaust can move the card into a small render target mid-snap.
  var exhaust := SubViewport.new()
  exhaust.size = Vector2i(512,512)
  preview.add_child(exhaust)
  card.position = bottom - SlimedPreview.SlimedFrame.REST * card.scale
  first.begin_drag()
  card.position.y -= 80.0
  first._process(0.02)
  first.finish_play(true)
  assert(gel.get_shader_parameter("tether") == 1.0)
  card.reparent(exhaust, false)
  card.position = Vector2(256,230)
  first._process(0.04)
  assert(gel.get_shader_parameter("tether") == 0.0)
  assert(gel.get_shader_parameter("foot") == SlimedPreview.SlimedFrame.REST)
  card.reparent(preview, false)
  exhaust.queue_free()

  # Rebind the same node before the queued frees run, as during a model swap.
  var old_layer = first.surface
  first.detach()
  assert(not old_layer.visible and not first.visible)
  first.queue_free()
  second.detach()
  second.queue_free()
  var drawn = attach_status(card, scene, "void")
  var untouched = attach_status(other, scene, "void")
  assert(drawn.effect.elapsed < 0.0 and untouched.effect.elapsed < 0.0)
  drawn.card_drawn()
  drawn._process(VoidFrame.IMPACT)
  assert(drawn.effect.pull > 0.99)
  drawn._process(VoidFrame.PEAK - VoidFrame.IMPACT)
  assert(drawn.effect.flash > 0.99)
  untouched._process(VoidFrame.PEAK)
  assert(untouched.effect.flash == 0.0 and untouched.effect.elapsed < 0.0)
  drawn.card_drawn()
  drawn._process(0.1)
  assert(is_equal_approx(drawn.effect.elapsed, 0.1) and drawn.effect.flash == 0.0)
  # Two real draws can overlap. Each card has its own orbit and pulse.
  var stagger := 31.0 / 60.0
  drawn._process(stagger - 0.1)
  untouched.card_drawn()
  drawn._process(VoidFrame.PEAK - stagger)
  untouched._process(VoidFrame.PEAK - stagger)
  assert(drawn.effect.flash > 0.99 and untouched.effect.flash == 0.0)
  assert(untouched.effect.pull > 0.5)
  drawn._process(stagger)
  untouched._process(stagger)
  assert(drawn.effect.flash < 0.05 and untouched.effect.flash > 0.99)
  drawn._process(VoidFrame.DURATION)
  untouched._process(VoidFrame.DURATION)
  assert(drawn.effect.elapsed < 0.0 and untouched.effect.elapsed < 0.0)
  await process_frame
  await process_frame
  assert(not is_instance_valid(old_layer))
  assert(portrait.get_child_count() == 1)
  for frame in [drawn, untouched]:
    frame.detach()
    frame.queue_free()
  await process_frame
  await process_frame
  assert(portrait.get_child_count() == 0)
  assert(portrait.texture == texture and portrait.material == material)
  card.queue_free()
  other.queue_free()

func check_status_events(preview: CardPreview, scene: PackedScene) -> void:
  var card := preview.make_card(preview, "burn")
  var other := preview.make_card(preview, "burn")
  var portrait: TextureRect = card.get_node("%Portrait")
  var texture := portrait.texture
  # Replace the model on both cards before the old surfaces have been freed.
  for kind in STATUS_PEAK:
    var active = attach_status(card, scene, kind)
    var idle = attach_status(other, scene, kind)
    var peak: float = STATUS_PEAK[kind]
    assert(active.effect.artwork.resource_path.ends_with("/%s.png" % kind))
    assert(active.effect.surge == 0.0 and active.effect.rim != idle.effect.rim)
    assert(active.effect.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE)
    active.card_drawn()
    active._process(peak)
    assert(active.effect.surge == 0.0)
    if kind == "toxic":
      # Playing Toxic for one energy, or cancelling a drag, must never boil it.
      active.begin_drag()
      active.finish_play(false)
      active._process(peak)
      assert(active.effect.surge == 0.0)
      active.finish_play(true)
      active._process(peak)
      assert(active.effect.surge == 0.0)
    active.status_triggered()
    if kind == "toxic":
      # The tween callback can arrive after _process. No extra frame of latency.
      assert(active.effect.plume.visible and active.effect.speed > 6.0)
      assert(active.effect.overflow.is_visible_in_tree() and not idle.effect.overflow.visible)
      assert(active.effect.surge_fx != idle.effect.surge_fx)
      assert(active.effect.overflow.multimesh == idle.effect.overflow.multimesh)
      assert(active.effect.surge_fx.get_shader_parameter("age") == 0.0)
      assert(active.effect.froth.get_shader_parameter("progress") == 0.0)
      assert(active.effect.froth != idle.effect.froth)
      assert(active.effect.foam.multimesh == idle.effect.foam.multimesh)
      assert(active.effect.plume.multimesh == idle.effect.plume.multimesh)
      assert(active.effect.bubbles != idle.effect.bubbles)
      assert(not idle.effect.plume.visible and not idle.effect.clearing)
    active._process(peak)
    idle._process(peak)
    assert(active.effect.surge > 0.99 and idle.effect.surge == 0.0)
    for shader in [active.effect.portrait_fx, active.effect.rim]:
      assert(shader.get_shader_parameter("surge") > 0.99)
    if kind == "burn":
      var burn = active.effect
      assert(not burn.uses_custom_draw)
      var a_glows: MultiMeshInstance2D = burn.get_child(1)
      var i_glows: MultiMeshInstance2D = idle.effect.get_child(1)
      var a_diamonds: MeshInstance2D = burn.get_child(2)
      var i_diamonds: MeshInstance2D = idle.effect.get_child(2)
      assert(a_glows.multimesh == i_glows.multimesh and a_glows.multimesh.instance_count == 65)
      assert(a_diamonds.mesh == i_diamonds.mesh)
      assert(burn.glows_fx != idle.effect.glows_fx and burn.diamonds_fx != idle.effect.diamonds_fx)
      assert(burn.rim.get_shader_parameter("smoke") is Texture2D)
      assert(burn.portrait_fx.get_shader_parameter("beats") == burn.beats)
      assert(is_equal_approx(burn.rim.get_shader_parameter("phase"), burn.time))
      # The edge settles while the blisters and rising sparks keep moving.
      var beats: Vector2 = burn.beats
      active._process(Burn.DURATION)
      assert(burn.rim.get_shader_parameter("surge") == 0.0)
      assert(burn.beats.x > beats.x and burn.beats.y > beats.y)
      assert(burn.portrait_fx.get_shader_parameter("beats") == burn.beats)
      assert(idle.effect.rim.get_shader_parameter("surge") == 0.0)
    elif kind == "toxic":
      assert(active.effect.speed > 8.9)
      assert(is_equal_approx(active.effect.wake.get_shader_parameter("phase"), active.effect.flow_clock))
      assert(is_equal_approx(active.effect.rim.get_shader_parameter("phase"), active.effect.flow_clock))
      for shader in [active.effect.portrait_fx, active.effect.bubbles]:
        assert(is_equal_approx(shader.get_shader_parameter("phase"), active.clock))
      # The second copy can pop while the first is still cooling down.
      var fade := (Toxic.DURATION - peak) * 0.5
      active._process(fade)
      idle.status_triggered()
      idle._process(1.0 / 60.0)
      assert(idle.effect.surge > 0.5 and active.effect.surge > 0.0)
      active._process(fade)
      assert(not active.effect.plume.visible and idle.effect.plume.visible)
      assert(not active.effect.overflow.visible and idle.effect.overflow.visible)
      assert(active.effect.speed == 1.0 and idle.effect.speed > 6.0)
      active.toxic_played()
      active._process(0.10)
      assert(active.effect.clearing and active.effect.foam.material == active.effect.pop)
      assert(not idle.effect.clearing and idle.effect.foam.material == idle.effect.bubbles)
      assert(active.effect.surge == 0.0 and active.effect.wake.get_shader_parameter("heat") == 0.0)
      var drain: float = active.effect.portrait_fx.get_shader_parameter("drain")
      assert(drain > 0.0 and drain < 1.0)
      active.toxic_played()
      active._process(0.02)
      assert(active.effect.portrait_fx.get_shader_parameter("drain") > drain)
      active._process(Toxic.CLEAR_TIME)
      assert(not active.effect.foam.visible and active.effect.modulate.a == 0.0)
      assert(active.effect.portrait_fx.get_shader_parameter("drain") == 1.0)
      active.toxic_returned()
      assert(active.effect.speed == 1.0 and active.effect.surge == 0.0 and active.effect.foam.visible)
      assert(active.effect.modulate.a == 1.0 and active.effect.portrait_fx.shader == Toxic.Liquid)
    elif kind == "dazed":
      assert(is_equal_approx(active.effect.turn, PI))
      assert(not active.effect.uses_custom_draw)
      var a_glows: MultiMeshInstance2D = active.effect.get_child(1)
      var i_glows: MultiMeshInstance2D = idle.effect.get_child(1)
      var a_flock: MeshInstance2D = active.effect.get_child(2)
      var i_flock: MeshInstance2D = idle.effect.get_child(2)
      assert(a_glows.multimesh == i_glows.multimesh and a_glows.multimesh.instance_count == 37)
      assert(a_flock.mesh == i_flock.mesh)
      assert(active.effect.glows_fx != idle.effect.glows_fx and active.effect.flock_fx != idle.effect.flock_fx)
      # The helmet and the arcs crossing the bevel share motion even at peak tilt.
      for key in ["tilt", "bob", "flow"]:
        var motion: float = active.effect.portrait_fx.get_shader_parameter(key)
        assert(not is_zero_approx(motion))
        assert(is_equal_approx(active.effect.rim.get_shader_parameter(key), motion))
    active._process(2.0)
    assert(active.effect.surge == 0.0)
    active.status_triggered()
    active._process(peak)
    assert(active.effect.surge > 0.99)
    for frame in [active, idle]:
      frame.detach()
      assert(not frame.surface.visible and not frame.visible)
      frame.queue_free()
  await process_frame
  await process_frame
  assert(portrait.get_child_count() == 0 and portrait.texture == texture)
  card.queue_free()
  other.queue_free()

func check_bane(preview: CardPreview, scene: PackedScene) -> void:
  assert(Bane.aim_at(Vector2(150,0)) == Vector2.RIGHT)
  assert(Bane.aim_at(Vector2(-150,0)) == Vector2.LEFT)
  assert(Bane.aim_at(Vector2(0,440)).is_zero_approx())
  var card := preview.make_card(preview, "ascenders_bane")
  var other := preview.make_card(preview, "ascenders_bane")
  var first = attach_status(card, scene, "ascenders_bane")
  var second = attach_status(other, scene, "ascenders_bane")
  assert(first.effect.artwork.resource_path.ends_with("/curse/ascenders_bane.png"))
  assert(first.effect.rim != second.effect.rim and first.effect.settling == 0.0)
  first.status_triggered()
  first._process(0.1)
  assert(first.effect.settling > 0.9 and second.effect.settling == 0.0)
  first._process(Bane.SETTLE_TIME - 0.1)
  assert(first.effect.settling == 0.0)
  assert(first.effect.rim.get_shader_parameter("gaze") == first.effect.portrait_fx.get_shader_parameter("gaze"))
  var rim_time: float = first.effect.rim.get_shader_parameter("phase")
  var sky_time: float = first.effect.portrait_fx.get_shader_parameter("phase")
  assert(sky_time > 0.0 and sky_time < rim_time and is_equal_approx(sky_time, rim_time * Bane.SKY_SPEED))
  assert(first.effect.rim.get_shader_parameter("smoke") is Texture2D)
  card.scale = Vector2.ZERO
  first._process(0.08)
  assert(first.gaze.is_finite())
  card.scale = Vector2.ONE

  # The quick VFX starts inside CardVfxContainer and leaves it just
  # before the game frees the card. The second card never leaves hand.
  var vfx := Control.new()
  card.get_node("%CardVfxContainer").add_child(vfx)
  # QuickVfx starts after the vanilla holder has already let go.
  var native_pose := card.get_global_transform()
  first.effect.pose(2.5, Vector2(0.4, -0.3), 0.6, true)
  first.exhaust_from_hand(vfx)
  first.exhaust_from_hand(vfx)
  var wake: Bane.Wake = first.effect.wake
  assert(vfx.get_child_count() == 1 and not wake.released and not second.effect.wake)
  assert(wake.mouse_filter == Control.MOUSE_FILTER_IGNORE)
  assert(wake.material != first.effect.rim)
  assert(first.effect.rim.get_shader_parameter("wrapping"))
  assert(is_equal_approx(wake.material.get_shader_parameter("phase"), 2.5))
  var start_pose: Vector3 = wake.material.get_shader_parameter("start_pose")
  assert(start_pose.is_equal_approx(Vector3(0.4, -0.3, 0.5)))
  assert(wake.size == wake.material.get_shader_parameter("bounds"))
  assert(wake.size == first.effect.get_child(0).size and wake.position == -wake.size * 0.5)
  assert(wake.material.get_shader_parameter("smoke") == first.effect.rim.get_shader_parameter("smoke"))
  wake._process(0.1)
  assert(wake.visible and not wake.released and first.effect.visible)
  assert(is_equal_approx(wake.material.get_shader_parameter("phase"), 2.6))
  assert(is_equal_approx(wake.material.get_shader_parameter("cover"), 0.5))
  assert(card.get_global_transform().is_equal_approx(native_pose))
  assert(wake.get_child_count() == 0) # No replacement face to outlive the card.
  wake._process(0.1)
  assert(wake.material.get_shader_parameter("cover") == 1.0)
  assert(not wake.material.get_shader_parameter("released"))
  assert(wake.material.get_shader_parameter("dissolve") == 0.0)
  wake.set_process(false)
  var center := wake.get_global_transform() * wake.pivot_offset
  vfx.reparent(preview)
  assert(wake.released and wake.visible)
  assert(wake.material.get_shader_parameter("released"))
  assert((wake.get_global_transform() * wake.pivot_offset).is_equal_approx(center))
  assert(is_zero_approx(wake.rotation))
  first.detach()
  card.free()
  wake._process(Bane.Wake.DURATION * 0.5)
  assert(is_equal_approx(wake.material.get_shader_parameter("dissolve"), 0.5))
  assert(not wake.is_queued_for_deletion())
  wake._process(Bane.Wake.DURATION * 0.5)
  assert(wake.is_queued_for_deletion())

  var cancelled := Control.new()
  other.get_node("%CardVfxContainer").add_child(cancelled)
  second.exhaust_from_hand(cancelled)
  var pending: Bane.Wake = second.effect.wake
  second.detach()
  assert(pending.is_queued_for_deletion() and not pending.visible)
  await process_frame
  await process_frame
  assert(not is_instance_valid(wake) and not is_instance_valid(pending))
  assert(vfx.get_child_count() == 0 and cancelled.get_child_count() == 0)
  # Instant mode can move the quick VFX without an anticipation frame.
  var immediate = attach_status(other, scene, "ascenders_bane")
  immediate.exhaust_from_hand(cancelled)
  var fast: Bane.Wake = immediate.effect.wake
  cancelled.reparent(preview)
  assert(fast.released and fast.material.get_shader_parameter("cover") == 0.0)
  fast._process(1.0 / 60.0)
  assert(fast.material.get_shader_parameter("cover") == 0.0)
  assert(fast.material.get_shader_parameter("dissolve") > 0.0)
  immediate.detach()
  cancelled.queue_free()
  # A delayed transfer must not open a hole onto a live card.
  var late = attach_status(other, scene, "ascenders_bane")
  var delayed := Control.new()
  other.get_node("%CardVfxContainer").add_child(delayed)
  late.exhaust_from_hand(delayed)
  late.effect.wake._process(0.5)
  assert(late.effect.wake.material.get_shader_parameter("cover") == 1.0)
  assert(late.effect.wake.material.get_shader_parameter("dissolve") == 0.0)
  late.detach()
  other.queue_free()
  vfx.queue_free()

func click(preview, point: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
  var event := InputEventMouseButton.new()
  event.button_index = button
  event.pressed = pressed
  event.position = preview.get_global_transform_with_canvas() * point
  preview._input(event)

func key_event(code: Key) -> InputEventKey:
  var event := InputEventKey.new()
  event.pressed = true
  event.keycode = code
  return event

func check_bad_luck_layers(preview) -> void:
  var frame = preview.frame
  assert(frame.hand.get_parent() == frame and frame.hand.get_index() > frame.falling.get_index())
  assert(frame.chips.size() == 2 and frame.chips[0].mesh == frame.chips[1].mesh)
  var mesh_data: Array = frame.chips[0].mesh.surface_get_arrays(0)
  var marks: PackedVector2Array = mesh_data[Mesh.ARRAY_TEX_UV]
  var chips := {}
  var reflections := {}
  var glints := {}
  for point in marks:
    if point.y == frame.LooseGlass.FACE:
      chips[point.x] = true
    elif point.y == frame.LooseGlass.REFLECTION:
      reflections[point.x] = true
    elif point.y == frame.LooseGlass.GLINT:
      glints[point.x] = true
  assert(chips.size() == 24 and reflections == chips)
  assert(not glints.is_empty() and glints.size() < chips.size())
  assert(frame.chips[0].get_index() < frame.front.get_index())
  assert(frame.chips[1].get_index() > frame.hand.get_index())
  for layer in frame.chips:
    assert(layer.visible and layer.material.get_shader_parameter("surface") == frame.front.texture)
  assert(frame.chips[0].material.get_shader_parameter("rear"))
  assert(not frame.chips[1].material.get_shader_parameter("rear"))
  var before: Vector4 = frame.surface.get_shader_parameter("motion")
  preview._input(key_event(KEY_B))
  preview._process(.0)
  assert(not frame.chips[0].visible and not frame.chips[1].visible and frame.hand.visible)
  preview._input(key_event(KEY_B))
  preview._process(.0)
  assert(frame.chips[0].visible and frame.chips[1].visible)
  assert(frame.chips[1].material.get_shader_parameter("motion") == before)

  # Only the explicit combat view adds neighbouring cards.
  var fan := key_event(KEY_H)
  fan.shift_pressed = true
  preview._unhandled_key_input(fan)
  preview._process(.0)
  assert(preview.combat.neighbors.size() == 4 and preview.hand_size and not preview.automatic)
  assert(preview.card.scale.x < 1.)
  for view in preview.combat.neighbors:
    assert(view.visible and view.scale == preview.card.scale)
    assert(absf(view.position.x-preview.card.position.x) >= 170.)
  preview._input(key_event(KEY_B))
  preview._process(.0)
  assert(not frame.chips[0].visible and preview.combat.neighbors.size() == 4)
  preview._input(key_event(KEY_B))
  check_turn_end_preview(preview)
  preview._unhandled_key_input(fan)
  preview._process(.0)
  assert(preview.combat == null and not preview.hand_size and not frame.top_level)
  assert(frame.transform == Transform2D.IDENTITY and preview.card.rotation == .0)
  preview._unhandled_key_input(fan)
  preview._unhandled_key_input(key_event(KEY_R))
  preview._process(1.8)
  assert(preview.combat == null and frame.show_chips and preview.automatic)
  assert(preview.find_children("OverlayContainer", "", true, false).size() == 1)

  # The title and the two digits must end up on different panes. Each
  # coordinate is inside a glyph, never on the cut itself.
  for pair in [[Vector2(-12,-176), Vector2(13,-176)], [Vector2(-14,157), Vector2(-5,157)]]:
    var first := -1
    var second := -1
    for i in frame.faults.pieces.size():
      if Geometry2D.is_point_in_polygon(pair[0],frame.faults.pieces[i]):
        first = i
      if Geometry2D.is_point_in_polygon(pair[1],frame.faults.pieces[i]):
        second = i
    assert(first >= 0 and second >= 0 and first != second)

func check_turn_end_preview(preview) -> void:
  var sim = preview.combat
  var fx = preview.frame
  var centre := Vector2(preview.size)*.5-Vector2(0,100)
  var pile := Vector2(preview.size)-Vector2(54,55)
  assert(preview.card.position.y == preview.size.y-50.)
  assert(preview.card.position.y > centre.y and sim.hp.text == "80 / 80" and sim.count.text == "0")
  assert(not preview.card.find_child("MirrorBacking",true,false))
  # In the manual hand the loose chips respond to both lift and return.
  var mouse := InputEventMouseMotion.new()
  mouse.position = preview.get_global_transform_with_canvas()*preview.card.position
  preview._input(mouse)
  preview._process(.05)
  assert(fx.chips[1].material.get_shader_parameter("inertia").y > .0)
  preview._process(.20)
  assert(sim.turn.raised == 1. and fx.chips[1].material.get_shader_parameter("inertia").y < .0)
  preview._input(mouse)
  assert(sim.hover_to == 1.)
  mouse.position = Vector2.ZERO
  preview._input(mouse)
  preview._process(.05)
  assert(fx.chips[1].material.get_shader_parameter("inertia").y < .0)
  preview._process(.24)
  assert(sim.turn.raised == .0 and fx.chips[1].material.get_shader_parameter("inertia").y > .0)
  preview._process(.65)
  assert(fx.chips[1].material.get_shader_parameter("inertia") == Vector2.ZERO)
  # A click on an unplayable curse cannot trigger its turn-end effect.
  click(preview,preview.card.position,true)
  preview._process(.08)
  assert(preview.elapsed < .0 and sim.hp.text == "80 / 80")
  click(preview,sim.button_rect().get_center(),true)
  preview._process(.08)
  assert(preview.elapsed > .0 and preview.card.position.y < preview.size.y-50.)
  for fast in [false,true]:
    preview._input(key_event(KEY_2 if fast else KEY_1))
    preview._process(.05)
    var lag: Vector2 = fx.chips[0].material.get_shader_parameter("inertia")
    assert(lag.x > .0 and lag.y > lag.x)
    assert(fx.chips[1].material.get_shader_parameter("inertia") == lag)
    preview._process(.05)
    assert(sim.turn.fast == fast)
    assert(preview.card.position.is_equal_approx(centre) == fast)
    assert(preview.card.position.y < preview.size.y-50. and not fx.falling.visible)
    preview._process(.15)
    assert(preview.card.position.is_equal_approx(centre) and fx.global_position.is_equal_approx(centre))
    assert(is_zero_approx(fx.surface.get_shader_parameter("motion").z))
    var over: Vector2 = fx.chips[1].material.get_shader_parameter("inertia")
    assert(over.y < over.x and over.x < .0)
    preview._process(.249)
    assert(sim.turn.health() == 80 and not sim.damage.visible)
    assert(fx.glass.get_shader_parameter("pile_path") == Vector4.ZERO)
    assert(fx.glass.get_shader_parameter("age") < .04)
    preview._process(.001)
    assert(sim.turn.health() == 67 and sim.damage.visible and sim.hp.text == "67 / 80")
    assert(fx.falling.visible and not fx.front.visible and fx.glass.get_shader_parameter("age") >= .15)
    assert(fx.chips[1].material.get_shader_parameter("inertia") == Vector2.ZERO)
    assert(fx.glass.get_shader_parameter("pile_path").z > .0)
    assert(fx.glass.get_shader_parameter("split") == .0)
    assert(preview.card.position.is_equal_approx(centre) and sim.turn.pile_count() == 0)
    preview._input(key_event(KEY_LEFT))
    preview._process(.5)
    assert(sim.turn.health() == 80 and not sim.damage.visible)
    assert(fx.glass.get_shader_parameter("pile_path") == Vector4.ZERO)
    preview._input(key_event(KEY_RIGHT))
    preview._process(.0)
    assert(sim.turn.health() == 67)
    preview._input(key_event(KEY_2 if fast else KEY_1))
    preview._process(.5)
    preview._process(.116)
    assert((preview.card.position.x > centre.x) == fast)
    preview._process(.104)
    assert(preview.card.position.x > centre.x and fx.global_position.is_equal_approx(preview.card.position))
    assert(fx.falling.visible and fx.scale.x > preview.card.scale.x)
    var path: Vector4 = fx.glass.get_shader_parameter("pile_path")
    assert(is_equal_approx(path.w,sim.turn.fraction(preview.elapsed)))
    assert(fx.glass.get_shader_parameter("split") == 1.)
    for chip in fx.chips:
      assert(chip.visible and chip.material.get_shader_parameter("pile_path") == path)
      assert(chip.material.get_shader_parameter("split") == 1.)
    assert(is_equal_approx(sim.turn.discard_time(), .60 if fast else .70))
    var end: float = sim.turn.arrival_time()
    preview._process(end-preview.elapsed-.002)
    assert(sim.count.text == "0" and not preview.card.position.is_equal_approx(pile))
    assert(fx.visible and fx.falling.visible and fx.chips[0].visible and fx.chips[1].visible)
    assert(fx.global_position.is_equal_approx(preview.card.position))
    preview._process(.004)
    assert(sim.count.text == "1" and preview.card.position.is_equal_approx(pile))
    assert(not fx.visible and not fx.falling.visible)
    assert(fx.stage.render_target_update_mode == SubViewport.UPDATE_DISABLED)
    assert(fx.sheet.render_target_update_mode == SubViewport.UPDATE_DISABLED)
    preview._process(.4)
    assert(not preview.card.visible and sim.turn.health() == 67 and sim.count.text == "1")
    preview._input(key_event(KEY_D))
    preview._process(.0)
    assert(preview.card.visible and sim.hp.text == "80 / 80" and sim.count.text == "0")
  # Turning off the art must leave every flight and HP event on the same clock.
  preview._unhandled_key_input(key_event(KEY_V))
  preview._input(key_event(KEY_2))
  preview._process(.64)
  assert(not fx.visible and sim.turn.health() == 67 and preview.card.position.x > centre.x)
  preview._unhandled_key_input(key_event(KEY_V))
  preview._process(.0)
  assert(fx.visible and fx.global_position.is_equal_approx(preview.card.position))
  # Fast is followed by hand exhaust. No damage or discard event occurs,
  # even when scrubbing through the former HP and pile boundaries.
  preview._unhandled_key_input(key_event(KEY_SPACE))
  preview._process(1.55)
  assert(preview.automatic and sim.turn.exhaust and sim.turn.health() == 80)
  preview._process(1.71)
  assert(fx.falling.visible and sim.turn.health() == 80 and sim.count.text == "0")
  preview._process(1.65)
  assert(preview.automatic and not sim.turn.fast and not sim.turn.exhaust)
  preview._input(key_event(KEY_3))
  preview._process(.2)
  var raised: Vector2 = preview.card.position
  assert(raised.y > centre.y and raised.y < preview.size.y-50.)
  assert(sim.turn.exhaust and preview.caption.text.contains("消耗"))
  assert(fx.front.visible and not fx.falling.visible)
  preview._process(.199)
  assert(fx.front.visible and fx.glass.get_shader_parameter("age") < .04)
  for delta in [.001,.12,.24,.5,.3]:
    preview._process(delta)
    assert(preview.card.position == raised and fx.global_position.is_equal_approx(raised))
    assert(sim.turn.health() == 80 and not sim.damage.visible and sim.hp.text == "80 / 80")
    assert(not fx.front.visible and fx.glass.get_shader_parameter("age") >= .19)
    assert(sim.count.text == "0" and sim.turn.pile_count() == 0)
    assert(fx.glass.get_shader_parameter("pile_path") == Vector4.ZERO)
    for chip in fx.chips:
      assert(chip.material.get_shader_parameter("pile_path") == Vector4.ZERO)
    assert(fx.visible == (preview.elapsed < sim.turn.end_time()))
    assert(fx.falling.visible == fx.visible)
  assert(not fx.visible and not preview.card.visible)
  preview._input(key_event(KEY_1))
  preview._process(.82)
  assert(fx.visible and sim.turn.health() == 67 and fx.glass.get_shader_parameter("pile_path").w > .0)
  # A new action can interrupt the flight without inheriting any of its motion.
  preview._input(key_event(KEY_3))
  preview._process(.52)
  assert(fx.falling.visible and fx.glass.get_shader_parameter("pile_path") == Vector4.ZERO)
  assert(sim.turn.health() == 80 and not sim.damage.visible and sim.count.text == "0")
  preview._input(key_event(KEY_D))
  preview._process(.0)
  mouse.position = preview.get_global_transform_with_canvas()*preview.card.position
  preview._input(mouse)
  preview._process(.37)
  var pose: Transform2D = fx.global_transform
  preview._input(key_event(KEY_2))
  preview._process(.0)
  assert(fx.global_transform.is_equal_approx(pose))
  preview._process(.1)
  assert(fx.global_position.is_equal_approx(centre))

func check_bad_luck(preview) -> void:
  var frame = preview.frame
  var rules: String = preview.card.get_node("%DescriptionLabel").get_parsed_text()
  assert(rules.contains("13") and rules.contains("永恒") and not rules.contains("{"))
  assert(not preview.card.get_node("%PortraitCanvasGroup").visible)
  assert(frame.front.texture == frame.sheet.get_texture())
  assert(frame.glass.get_shader_parameter("face") == frame.front.texture)
  assert(frame.stage.find_children("*", "MeshInstance3D", true, false).size() == 1)
  # Per-pixel timing starts at the nail. Check the actual data, including
  # two forks sharing an endpoint, without relying on a GPU in the smoke run.
  var cracks = frame.PortraitCracks.new()
  var paths: Texture2D = cracks.build()
  assert(paths.get_size() == frame.surface.get_shader_parameter("paths").get_size())
  var tip: Color = cracks.field.get_pixel(520,230)
  var left: Color = cracks.field.get_pixel(280,295)
  var edge: Color = cracks.field.get_pixel(0,385)
  var chin: Color = cracks.field.get_pixel(520,542)
  assert(tip.a == 1. and is_zero_approx(tip.r))
  assert(left.r > .0 and left.r < edge.r and edge.r < chin.r)
  assert(chin.r < 1. and cracks.field.get_pixel(25,25).a == .0)

  # Splits must tile the entire sheet. The eye belongs to just one shard.
  var area := .0
  var eye_pieces := 0
  assert(frame.faults.pieces.size() == frame.faults.cuts.size() + 1)
  assert(frame.faults.cuts[0].has(frame.faults.LEFT_EXIT))
  assert(frame.faults.cuts[0].has(frame.faults.RIGHT_EXIT))
  assert(frame.faults.arrival[Vector2(19,117)] > frame.faults.arrival[frame.faults.CHIN])
  for line: PackedVector2Array in frame.faults.cuts:
    for i in range(1,line.size()):
      var travel: float = line[i-1].distance_to(line[i])*frame.faults.TRAVEL
      assert(absf(frame.faults.arrival[line[i]]-frame.faults.arrival[line[i-1]]) <= travel+.00001)
  for shape: PackedVector2Array in frame.faults.pieces:
    assert(Geometry2D.triangulate_polygon(shape).size() == (shape.size()-2)*3)
    var twice := .0
    for i in shape.size():
      twice += shape[i-1].cross(shape[i])
    assert(twice > .0)
    area += twice*.5
    if Geometry2D.is_point_in_polygon(frame.faults.EYE, shape):
      eye_pieces += 1
  assert(eye_pieces == 1 and absf(area-frame.SHEET.x*frame.SHEET.y) < .1)
  preview._process(1.8)
  assert(preview.focus == 1.)
  check_bad_luck_layers(preview)
  preview._input(key_event(KEY_TAB))
  preview._process(.01)
  assert(preview.loupes.visible and preview.loupes.get_child_count() == 4)
  var rest: Transform2D = preview.card.get_transform()
  preview._input(key_event(KEY_ENTER))
  preview._process(.23)
  assert(frame.front.visible and not frame.falling.visible and frame.faults.age < .0)
  assert(preview.card.get_transform() == rest)
  preview._process(.02)
  var motion: Vector4 = frame.surface.get_shader_parameter("motion")
  assert(is_equal_approx(motion.y,1.) and is_zero_approx(motion.z))
  assert(frame.hand.visible and frame.fingers.get_shader_parameter("motion") == motion)
  assert(frame.front.visible and preview.card.get_transform() == rest)
  # Release over many frames. The nail must still be in motion at 150 ms.
  preview._process(.15)
  motion = frame.surface.get_shader_parameter("motion")
  assert(motion.y > .15 and motion.y < .55 and is_equal_approx(motion.z,.15))
  assert(frame.faults.age < .0 and frame.surface.get_shader_parameter("sheet_age") < .0)
  assert(frame.front.visible and not frame.falling.visible and preview.card.get_transform() == rest)
  assert(preview.caption.text.contains("倒影"))
  preview._process(.08)
  assert(frame.surface.get_shader_parameter("motion").y < motion.y and frame.faults.age < .0)
  preview._process(.14)
  assert(frame.faults.age > .0 and frame.front.visible)
  assert(is_equal_approx(frame.faults.age,frame.glass.get_shader_parameter("age")))
  preview._process(.12)
  assert(frame.falling.visible and not frame.front.visible and preview.caption.text.contains("消耗"))
  assert(frame.glass.get_shader_parameter("pile_path") == Vector4.ZERO)
  assert(not frame.hand.visible and frame.chips[0].visible and frame.chips[1].visible)
  assert(not preview.loupes.visible)
  var chip_pose: Vector4 = frame.chips[1].material.get_shader_parameter("motion")
  preview._input(key_event(KEY_LEFT))
  var frozen: float = preview.elapsed
  preview._process(.5)
  assert(preview.stepping and preview.elapsed == frozen)
  preview._input(key_event(KEY_RIGHT))
  preview._process(.0)
  assert(chip_pose.is_equal_approx(frame.chips[1].material.get_shader_parameter("motion")))
  var slow := key_event(KEY_ENTER)
  slow.shift_pressed = true
  preview._input(slow)
  preview._process(1.)
  assert(is_equal_approx(preview.elapsed,.25) and not preview.stepping)
  preview._process(.6)
  assert(frame.faults.age < .0 and frame.front.visible)
  preview._process(5.9)
  assert(preview.elapsed < .0 and frame.front.visible and not frame.falling.visible)
  assert(frame.surface.get_shader_parameter("motion").z < .0)
  assert(frame.hand.visible and frame.chips[0].visible)
  preview._input(key_event(KEY_ENTER))
  preview._process(frame.SPREAD+.4)
  assert(frame.falling.visible and not frame.hand.visible)
  for glyph in frame.sheet.find_children("*", "Label", true, false):
    assert(glyph.modulate.a == 1. and glyph.is_visible_in_tree())
  var rules_imprint = frame.sheet.find_children("*", "RichTextLabel", true, false)
  assert(rules_imprint.size() == 1 and rules_imprint[0].modulate.a == 1.)
  preview._input(key_event(KEY_ENTER))
  preview._process(.62)

func check_debris_orbit(motion) -> void:
  var rim: PackedVector4Array = motion.rim
  assert(motion.Rocks.BODIES.size()==9 and rim.size()==17)
  assert(motion.axes.size()==rim.size())
  var front := false
  var behind := false
  for i in rim.size():
    var piece := rim[i]
    assert(piece.is_finite() and motion.axes[i].is_finite())
    assert(piece.w>0. and piece.w<26.)
    if i<9:
      assert(absf(piece.x)>110. or absf(piece.y)>150.)
      front = front or motion.axes[i].z>0.
      behind = behind or motion.axes[i].z<0.
  assert(front and behind)

func check_debris_mesh(fx) -> void:
  # Real mesh depth and flat normals, including the parent meteor.
  var arrays: Array = fx.edge.mesh.surface_get_arrays(0)
  var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
  var count := 0
  for uv in uvs:
    if uv.y==0. and absf(uv.x)>.1:
      count += 1
  assert(count>100)
  assert(fx.hardware.mesh.get_surface_count()==1)
  assert(fx.hardware.material.shader.resource_path.ends_with("/debris/instruments.gdshader"))
  assert(fx.edge.material.shader.resource_path.ends_with("/debris/rocks.gdshader"))
  assert(fx.motion.Rocks.BODIES[0].w==0.)
  var tilt: PackedVector4Array = fx.edge.material.get_shader_parameter("tilt_axes")
  var roll: PackedVector4Array = fx.edge.material.get_shader_parameter("roll_axes")
  var phases: PackedVector4Array = fx.edge.material.get_shader_parameter("spin_phases")
  assert(tilt.size()==fx.motion.Rocks.PIECES and roll.size()==tilt.size() and phases.size()==tilt.size())
  for i in tilt.size():
    assert(Vector3(tilt[i].x,tilt[i].y,tilt[i].z).is_normalized())
    assert(Vector3(roll[i].x,roll[i].y,roll[i].z).is_normalized())
    assert(absf(roll[i].w)==1. and tilt[i].w>0. and phases[i].w>0.)
  assert(phases[0]!=phases[1])

func check_debris_combat_preview() -> void:
  var demo: DebrisPreview = load("res://preview/debris.tscn").instantiate()
  demo.combat = true
  root.add_child(demo)
  demo.set_process(false)
  var cast := demo.landing
  assert(demo.hand and cast.combat and cast.impact.descent==.37)
  demo._process(cast.HIT+.16)
  assert(cast.impact.burst.visible and not demo.slots[0].view.visible)
  assert(cast.target.is_equal_approx(cast.pile.position+cast.impact.SITE_OFFSET))
  assert(cast.center(4,10).y>demo.size.y*.9)
  demo._unhandled_key_input(key_event(KEY_F))
  demo._process(.01)
  assert(not cast.impact.burst.is_visible_in_tree())
  demo._unhandled_key_input(key_event(KEY_F))
  demo._process(.01)
  assert(cast.impact.burst.is_visible_in_tree())
  demo._process(.45)
  assert(not cast.impact.burst.visible and cast.impact.relay.visible)
  demo._unhandled_key_input(key_event(KEY_D))
  assert(not cast.impact.burst.visible and not cast.impact.relay.visible)
  demo.free()

func check_debris_impact(preview: Node) -> void:
  var ui := Node2D.new()
  preview.add_child(ui)
  ui.position = Vector2(46,22)
  var pile := Control.new()
  pile.position = Vector2(0,913)
  pile.size = Vector2(102,128)
  ui.add_child(pile)
  var cast = load("res://Sts2DynamicCards/debris/impact.tscn").instantiate()
  ui.add_child(cast)
  cast.start(pile,.23)
  cast.set_process(false)
  cast._process(.3)
  assert(cast.spray.visible and not cast.relay.visible)
  # The large casing and screws burst before any hand additions. The
  # upper-right extent includes the UI transform, not a fixed resolution.
  assert(cast.burst.visible and cast.burst.position==cast.target)
  assert(cast.burst.multimesh.mesh==cast.Wreckage.mesh())
  assert(cast.burst.multimesh.instance_count==8)
  var span: Vector2 = cast.burst.material.get_shader_parameter("span")
  var top_right := Vector2(ui.get_viewport_rect().size.x,0.)
  assert(span.is_equal_approx((top_right-ui.to_global(cast.target)).abs()))
  assert(is_equal_approx(cast.burst.material.get_shader_parameter("time"),.07))
  assert(pile.visible and pile.position==Vector2(0,913) and cast.target==Vector2(136,951))

  # Only the additions we receive get trajectories, even in the same tick.
  var first := Node2D.new()
  var second := Node2D.new()
  ui.add_child(first)
  ui.add_child(second)
  first.position = Vector2(750,810)
  second.position = Vector2(1030,824)
  second.rotation = .12
  second.scale = Vector2.ONE*.74
  var wait: float = cast.register(first)
  assert(is_equal_approx(cast.register(second)-wait,cast.STEP))
  cast._process(wait+.04)
  assert(cast.relay.visible and cast.arrivals[0].z>0. and cast.arrivals[1].z>0.)
  assert(cast.arrivals[2]==Vector4.ZERO and cast.relay.multimesh.instance_count==640)
  var before := second.transform
  first.queue_free()
  cast._process(cast.PEAK-.04+cast.STEP)
  var hit: Vector4 = cast.arrivals[1]
  assert(cast.arrivals[0]==Vector4.ZERO and is_zero_approx(hit.w))
  assert((cast.target+Vector2(hit.x,hit.y)).is_equal_approx(before*Vector2(-30,-188)))
  assert(second.transform==before and second.visible)
  assert(cast.burst.visible and cast.burst.material.get_shader_parameter("span")==span)
  second.hide()
  cast._process(.01)
  assert(not cast.relay.visible)

  # Sample the actual card under a different transform, then lose it.
  var fly := Node2D.new()
  var source := Control.new()
  ui.add_child(fly)
  ui.add_child(source)
  fly.position = Vector2(100,50)
  cast.follow(fly,source)
  var wake = fly.get_child(0)
  wake.set_process(false)
  wake._process(.02)
  source.position = Vector2(770,240)
  wake._process(.02)
  assert(wake.visible and wake.get_point_position(1)==Vector2(670,190))
  source.hide()
  wake._process(.02)
  assert(wake.is_queued_for_deletion() and not source.visible)
  cast._process(2.)
  assert(cast.is_queued_for_deletion())
  ui.free()

func check_debris_runtime(preview: Node, scene: PackedScene) -> void:
  var card: Control = preview.make_card(preview,"debris")
  var canvas := card.get_node("%PortraitCanvasGroup")
  var initial := canvas.get_child_count()
  var frame = scene.instantiate()
  card.get_node("%OverlayContainer").add_child(frame)
  frame.bind_card("debris",card.get_node("%Portrait"),Callable(),true,true,Callable(),card)
  frame.set_process(false)
  var fx = frame.effect
  assert(canvas.get_child_count()==initial+2)
  assert(fx.motion.arrival==3 and not fx.in_hand)
  var rotations: PackedVector4Array = fx.edge.material.get_shader_parameter("spin_phases")
  frame.debris_arrived(3,true,.18)
  frame._process(.1)
  assert(not fx.visible and card.visible and fx.motion.clock==0.)
  frame._process(.12)
  assert(fx.visible and fx.motion.arrival==1 and fx.flash.visible)
  frame._process(.65)
  assert(fx.motion.arrival==3 and not fx.flash.visible)
  var before: int = fx.motion.hit_index
  frame._process(4.5)
  assert(fx.motion.arrival==3 and fx.motion.hit_index==before)
  frame.begin_drag()
  frame._process(.16)
  assert(frame.dragging and fx.motion.holding)
  frame.finish_play(false)
  assert(fx.motion.rebound>0. and not fx.playing)
  var vfx := Control.new()
  preview.add_child(vfx)
  var output := SubViewportContainer.new()
  output.name = "SubViewportContainer"
  var viewport := SubViewport.new()
  viewport.name = "SubViewport"
  viewport.size = Vector2i(512,512)
  var dust := Node2D.new()
  dust.name = "vfx_container"
  vfx.add_child(output)
  output.add_child(viewport)
  vfx.add_child(dust)
  card.reparent(viewport,false)
  frame.exhaust_from_hand(vfx,card)
  frame.debris_exhaust(vfx,false)
  assert(not fx.burn and dust.visible and output.modulate.a==1.)
  frame.debris_played()
  frame.debris_exhaust(vfx,false)
  assert(fx.burn and fx.burn.sheet.texture==viewport.get_texture())
  var fire = fx.burn
  fire.set_process(false)
  assert(fire.get_parent()==vfx and card.get_parent()==viewport)
  # No re-roll at hand entry, after a full orbit or when the VFX takes over.
  assert(fx.edge.material.get_shader_parameter("spin_phases")==rotations)
  assert(fire.field.material.get_shader_parameter("spin_phases")==rotations)
  assert(not dust.visible and output.modulate.a==0.)
  fire.advance(.67)
  assert(not fire.sheet.visible and fire.hero.visible and fire.hero.mesh==fx.art.mesh)
  fire.advance(.33)
  assert(not fire.hero.visible and not fire.field.visible)
  frame.detach()
  assert(output.modulate.a==1. and dust.visible and not fire.visible)
  frame.queue_free()
  await process_frame
  assert(not is_instance_valid(fire) and canvas.get_child_count()==initial)
  vfx.queue_free()

func check_bad_luck_runtime(preview: Node, scene: PackedScene) -> void:
  var vanilla_paths := ["CardContainer/Shadow", "%PortraitCanvasGroup", "%Frame",
    "%PortraitBorder", "%TitleBanner", "%TitleLabel", "%DescriptionLabel", "%TypePlaque"]
  var cards: Array[Control] = []
  var views := []
  var originals := []
  var focused := [-1]
  for i in 2:
    var card: Control = preview.make_card(preview, "bad_luck")
    card.position = Vector2(360 + i * 360, 420)
    var saved := {}
    for path in vanilla_paths:
      saved[path] = card.get_node(path).visible
    originals.append(saved)
    var frame = scene.instantiate()
    card.get_node("%OverlayContainer").add_child(frame)
    frame.bind_card("bad_luck", card.get_node("%Portrait"), Callable(), true, true,
      func(): return focused[0] == i, card)
    frame.set_process(false)
    frame._process(0.05)
    cards.append(card)
    views.append(frame)

  var f_a = views[0]
  var f_b = views[1]
  var fx_a = f_a.effect
  var fx_b = f_b.effect
  assert(fx_a.show_art and fx_a.show_frame and fx_b.show_art and fx_b.show_frame)
  assert(fx_a.active_mode == BadLuck.Mode.IDLE and fx_b.active_mode == BadLuck.Mode.IDLE)
  assert(fx_a.stage == null and fx_b.stage == null)
  assert(fx_a.sheet != null and fx_a.sheet.find_children("*", "SubViewport", true, false).is_empty())
  assert(fx_a.chips.size() == 2 and fx_b.chips.size() == 2)
  assert(fx_a.chips[0].mesh == fx_a.chips[1].mesh and fx_a.chips[0].mesh == fx_b.chips[0].mesh)
  assert(fx_a.faults != null and fx_b.faults != null and fx_a.faults.mesh == fx_b.faults.mesh)
  assert(fx_a.surface != fx_b.surface)
  assert(fx_a.surface.get_shader_parameter("portrait") == fx_b.surface.get_shader_parameter("portrait"))
  assert(fx_a.surface.get_shader_parameter("guides") == fx_b.surface.get_shader_parameter("guides"))
  assert(fx_a.surface.get_shader_parameter("paths") == fx_b.surface.get_shader_parameter("paths"))

  # Imprint sync updates mirror text after NCard.UpdateVisuals changes labels post-bind.
  var title_node := cards[0].get_node("%TitleLabel") as Label
  var prev_title := title_node.text
  title_node.text = "Broken Card"
  f_a.bad_luck_sync_imprint()
  title_node.text = "霉运"
  var desc_node := cards[0].get_node("%DescriptionLabel") as RichTextLabel
  var had_desc_size := desc_node.has_theme_font_size_override("normal_font_size")
  var prev_desc_size := desc_node.get_theme_font_size("normal_font_size")
  # Queue a deferred font-size shrink before sync_imprint to match MegaRichTextLabel.SetTextAutoSize.
  Callable(desc_node, "add_theme_font_size_override").bind("normal_font_size", 16).call_deferred()
  f_a.bad_luck_sync_imprint()
  var synced_title := fx_a._imprint_root.get_node_or_null("TitleLabel") as Label
  assert(synced_title != null and synced_title.visible and synced_title.text == "霉运")
  await process_frame
  var synced_desc := fx_a._imprint_root.get_node_or_null("DescriptionLabel") as RichTextLabel
  assert(synced_desc != null and synced_desc.visible and synced_desc.get_theme_font_size("normal_font_size") == 16)
  if had_desc_size:
    desc_node.add_theme_font_size_override("normal_font_size", prev_desc_size)
  else:
    desc_node.remove_theme_font_size_override("normal_font_size")
  title_node.text = prev_title

  # Reparenting (_exit_tree/_enter_tree) must not restore hidden vanilla parts.
  preview.remove_child(cards[0])
  preview.add_child(cards[0])
  for path in vanilla_paths:
    assert(not cards[0].get_node(path).visible)

  # Reload reuse fast-path must re-hide vanilla nodes forced back visible by NCard.Reload.
  cards[0].get_node("%Frame").visible = true
  cards[0].get_node("%TitleBanner").visible = true
  f_a.bad_luck_reloaded()
  assert(not cards[0].get_node("%Frame").visible)
  assert(not cards[0].get_node("%TitleBanner").visible)

  # Hover updates only the focused card without creating the lazy 3D shatter viewport.
  focused[0] = 0
  f_a._process(0.15)
  f_b._process(0.15)
  assert(fx_a.surface.get_shader_parameter("motion").w > 0.0)
  assert(fx_b.surface.get_shader_parameter("motion").w == 0.0)
  assert(fx_a.stage == null and fx_b.stage == null)

  # Flying an idle card is rejected so ordinary discards never falsely shatter.
  assert(not f_a.bad_luck_fly(Vector2(960, 440), Vector2(1866, 1025), 750.0, 1.375, 1.175, 2.25))
  assert(fx_a.active_mode == BadLuck.Mode.IDLE)

  # Turn-end lift & strike hold poised at u=0 until NCardFlyVfx._Ready takes over.
  focused[0] = -1
  f_a.status_triggered(0.25)
  assert(fx_a.active_mode == BadLuck.Mode.LIFT and fx_b.active_mode == BadLuck.Mode.IDLE)
  f_a._process(0.12)
  f_a.bad_luck_strike(false, false)
  assert(fx_a.active_mode == BadLuck.Mode.STRIKE)
  f_a._process(0.60)
  assert(fx_a.active_mode == BadLuck.Mode.STRIKE)
  assert(fx_a.top_level and fx_a.get_parent() == cards[0])
  assert(fx_a.global_position.is_equal_approx(cards[0].global_position))
  assert(fx_a.stage != null and fx_a.falling.visible)
  assert(fx_a.glass.get_shader_parameter("pile_path").w == 0.0)
  f_b.bad_luck_strike(false, true)
  assert(fx_b.active_mode == BadLuck.Mode.STRIKE)
  f_b._process(0.05)
  assert(fx_b.stage != null)
  var shards_a: Array = fx_a.stage.find_children("*", "MeshInstance3D", true, false)
  var shards_b: Array = fx_b.stage.find_children("*", "MeshInstance3D", true, false)
  assert(shards_a.size() == 1 and shards_b.size() == 1)
  assert(shards_a[0].mesh == shards_b[0].mesh and shards_a[0].mesh == fx_a.glass_mesh)

  # Real flight handoff advances u along the Bezier curve and cleans up at arrival.
  var fly_start := Vector2(960, 440)
  var fly_end := Vector2(1866, 1025)
  var fly_arc := 750.0
  assert(f_a.bad_luck_fly(fly_start, fly_end, fly_arc, 1.375, 1.175, 2.25))
  assert(fx_a.active_mode == BadLuck.Mode.FLY)
  f_a._process(0.25)
  var mid_path: Vector4 = fx_a.glass.get_shader_parameter("pile_path")
  var mid_u := mid_path.w
  var expected_anchor := fly_start.lerp(fly_end, mid_u) + Vector2(0.0, -2.0 * fly_arc * mid_u * (1.0 - mid_u))
  assert(mid_u > 0.0 and mid_u < 1.0 and fx_a.visible and fx_a.falling.visible)
  assert(fx_a.top_level and fx_a.get_parent() == cards[0])
  assert(fx_a.global_position.is_equal_approx(expected_anchor))
  f_a._process(1.2)
  assert(not fx_a.visible and fx_a.stage == null)
  assert(not fx_a.top_level and fx_a.get_parent() == f_a)

  # Returning to hand resets active mode and releases/disables the lazy 3D stage.
  f_a.bad_luck_returned()
  f_b.bad_luck_returned()
  assert(fx_a.active_mode == BadLuck.Mode.IDLE and fx_b.active_mode == BadLuck.Mode.IDLE)
  assert(fx_a.stage == null or fx_a.stage.render_target_update_mode == SubViewport.UPDATE_DISABLED)
  assert(fx_b.stage == null or fx_b.stage.render_target_update_mode == SubViewport.UPDATE_DISABLED)

  # Hand exhaust hands off falling shards onto the QuickVfx host so they outlive the card.
  var vfx := Control.new()
  cards[0].get_node("%CardVfxContainer").add_child(vfx)
  f_a.exhaust_from_hand(vfx, cards[0], false)
  assert(fx_a.active_mode == BadLuck.Mode.EXHAUST)
  f_a._process(0.25)
  vfx.reparent(preview, false)
  assert(vfx.get_child_count() > 0 and vfx.get_child(0).released)
  f_a.detach()
  f_a.queue_free()
  cards[0].queue_free()
  await process_frame
  assert(vfx.get_child_count() > 0 and is_instance_valid(vfx.get_child(0)))
  vfx.queue_free()

  # Detach restores every hidden vanilla card node to its recorded visibility.
  f_b.detach()
  for path in vanilla_paths:
    assert(cards[1].get_node(path).visible == originals[1][path])
  f_b.queue_free()
  cards[1].queue_free()
  await process_frame

func check_debris(p: DebrisPreview) -> void:
  var fx := p.frame
  var motion := fx.motion
  var head := motion.SCREW
  var portrait: TextureRect = p.card.get_node("%Portrait")
  var original := portrait.texture
  assert(p.card.get_node("%EnergyLabel").text == "1")
  assert(p.card.get_node("%DescriptionLabel").get_parsed_text().contains(p.keywords["EXHAUST.title"]))
  assert(fx.art.visible and fx.edge.visible and fx.glow.visible and motion.heat > .8)
  assert(fx.glow.mouse_filter==Control.MOUSE_FILTER_IGNORE)
  assert(fx.glow.material.get_shader_parameter("heat")>.8)
  check_debris_mesh(fx)
  p._process(1.6)
  assert(motion.heat < .5 and fx.glow.material.get_shader_parameter("heat")<.5)
  assert(Vector2(motion.homes[head].x,motion.homes[head].y)==Vector2(-76.75,-48.))
  assert(fx.sky.material.get_shader_parameter("painting")==fx.art.material.get_shader_parameter("painting"))
  assert(fx.edge.material.get_shader_parameter("bodies").size()==17)
  assert(p.card.get_node("%Frame").material.resource_path.ends_with("card_frame_colorless_mat.tres"))
  var before := motion.rim.duplicate()
  for step in 24:
    p._process(1./60.)
    check_debris_orbit(motion)
  var moving := 0
  for i in motion.rim.size():
    var piece := motion.rim[i]
    if absf(piece.y-before[i].y)>.25:
      moving += 1
    assert(absf(piece.w-motion.border[i].z)<5.)
  assert(moving>motion.rim.size()/2)
  for i in motion.bodies.size():
    var rest := motion.homes[i]
    var live := motion.bodies[i]
    assert(Vector2(rest.x-live.x,rest.y-live.y).length()<8.)
  var pose := motion.bodies[head]
  var bolt := p.card.get_transform() * Vector2(pose.x,pose.y)
  p.pointer = bolt - Vector2(26,4)
  p.previous = p.pointer
  drag(p,bolt+Vector2(32,4),.025)
  assert(motion.shifts[head].x > .2 and absf(motion.rates[head].z) > .1)
  var home := p.card.position
  click(p,home,true)
  drag(p,home+Vector2(90,-52),.04)
  drag(p,home+Vector2(-86,-52),.04)
  assert(motion.holding and motion.lift > .25 and motion.shake_at > 0.)
  assert(fx.glow.material.get_shader_parameter("gust")>.1)
  check_debris_orbit(motion)
  click(p,home-Vector2(86,52),false)
  assert(not motion.holding and motion.rebound>0. and fx.flight<0.)
  p._process(.16)
  assert(motion.rebound==0. and motion.shock>0. and not fx.capture)
  # A teleport must not fling the held screw across the portrait.
  motion.step(.016,Transform2D(.1,Vector2(4500,10)),true,true,Vector2.ZERO)
  assert(motion.velocity.is_zero_approx())
  p._unhandled_key_input(key_event(KEY_A))
  assert(not fx.art.visible and not fx.sky.visible and fx.edge.visible and fx.glow.visible)
  assert(portrait.texture==original and portrait.get_child_count()==0)
  click(p,p.card.position,true)
  for i in 19:
    drag(p,home+Vector2(123.*sin(i*.83),-60),1./60.)
    check_debris_orbit(motion)
  assert(fx.glow.material.get_shader_parameter("heat")>.8)
  click(p,home,false)
  p._unhandled_key_input(key_event(KEY_A))
  p._unhandled_key_input(key_event(KEY_F))
  assert(fx.art.visible and not fx.edge.visible and not fx.glow.visible)
  p._unhandled_key_input(key_event(KEY_V))
  assert(not fx.art.visible and not fx.edge.visible and not fx.sparks.visible)
  p._unhandled_key_input(key_event(KEY_R))
  p._process(.64)
  click(p,p.card.position,true)
  drag(p,home-Vector2(10,152),.08)
  click(p,home,true,MOUSE_BUTTON_RIGHT)
  click(p,home-Vector2(10,152),false)
  assert(not p.selected and fx.flight < 0.)
  p._unhandled_key_input(key_event(KEY_H))
  p.pointer = Vector2.ZERO
  var cast := p.landing
  p._process(.38)
  assert(cast.source.visible and cast.pile.visible and not p.slots.front().view.visible)
  assert(cast.source.get_node("%TitleLabel").text==p.strings["CRASH_LANDING.title"])
  assert(cast.source.get_node("%DescriptionLabel").get_parsed_text().contains("21"))
  var meteor := cast.impact.meteor
  p._process(cast.HIT-p.clock-.70)
  var far_size := meteor.scale.x
  var sky := meteor.position+meteor.pivot_offset
  assert(meteor.visible and far_size<.16 and sky.y>0. and sky.y<cast.target.y*.22)
  p._process(.26)
  var middle_size := meteor.scale.x
  var middle := meteor.position+meteor.pivot_offset
  p._process(.26)
  var close := meteor.position+meteor.pivot_offset
  assert(far_size<middle_size and meteor.scale.x>middle_size*1.7)
  assert(close.distance_to(middle)>middle.distance_to(sky)*1.25)
  assert(cast.impact.meteor.visible and not cast.impact.crater.visible and cast.source.visible)
  assert(cast.impact.nose.mesh==fx.motion.Rocks.impact)
  assert(cast.impact.nose.material.get_shader_parameter("bolide"))
  assert((cast.impact.meteor.position+cast.impact.meteor.pivot_offset).y < cast.target.y)
  p._process(.24)
  assert(cast.impact.spray.visible and cast.impact.crater.visible and not p.slots[0].view.visible)
  assert(meteor.scale.x>far_size*9.)
  assert((meteor.position+meteor.pivot_offset).is_equal_approx(cast.target))
  assert(cast.target.x>cast.pile.position.x and cast.target.y<cast.pile.position.y)
  assert(cast.impact.relay.visible and cast.source.visible and cast.discard.visible)
  p._process(cast.FIRST-p.clock+.081)
  assert(p.slots.size()==10 and p.slots[1].view.visible and not p.slots[2].view.visible)
  assert(p.slots[1].view.scale.x < p.slots[0].view.scale.x)
  for i in 4:
    p._process(.016)
  assert(cast.wake.visible and cast.source.position.x>p.size.x*.5)
  assert(p.slots[0].flash.visible and is_equal_approx(p.slots[0].flash.material.get_shader_parameter("age"),.145))
  var hits: PackedVector4Array = cast.impact.relay.material.get_shader_parameter("arrivals")
  assert(is_equal_approx(hits[0].w,.001) and hits[1].w<0. and hits[9].x>hits[1].x)
  for i in 7:
    p._process(cast.STEP)
  assert(not p.slots[0].flash.visible and p.slots[7].flash.visible)
  assert(is_equal_approx(cast.impact.arrivals[7].w,.001))
  p._process(.06)
  assert(not cast.source.visible and cast.source.position.is_equal_approx(cast.discard.position))
  assert(cast.discard.scale.x>1. and not cast.impact.crater.visible)
  p._unhandled_key_input(key_event(KEY_D))
  assert(cast.wake.get_point_count()==0 and not cast.impact.relay.visible)
  p._unhandled_key_input(key_event(KEY_F))
  p._process(cast.HIT+.16)
  assert(not cast.impact.visible and not cast.wake.visible)
  p._unhandled_key_input(key_event(KEY_F))
  for i in 126:
    p._process(1./60.)
  assert(not cast.wake.visible and cast.pile.visible and cast.discard.visible)
  assert(not cast.impact.crater.visible and not cast.impact.relay.visible)
  assert(not cast.impact.spray.visible and not cast.impact.meteor.visible and not cast.impact.burst.visible)
  for slot in p.slots:
    assert(not slot.flash.visible)
  var target := p.slots[5]
  for slot in p.slots:
    check_debris_orbit(slot.motion)
  assert(p.slots.back().view.visible and target.art.mesh==fx.art.mesh and target.edge.mesh==fx.edge.mesh)
  assert(target.motion.bodies[head]!=motion.bodies[head] and target.art.material!=fx.art.material)
  assert(target.hardware.mesh==fx.hardware.mesh and target.hardware.material!=fx.hardware.material)
  assert(target.sparks.multimesh==fx.sparks.multimesh and target.edge.material!=fx.edge.material)
  assert(target.edge.material.get_shader_parameter("spin_phases")!=fx.edge.material.get_shader_parameter("spin_phases"))
  var center := target.view.position
  drag(p,center,.06)
  assert(p.hover==target and target.view.scale.x>1.)
  click(p,center,true)
  drag(p,center+Vector2(56,-169),.08)
  click(p,center+Vector2(56,-169),false)
  p._process(.18)
  assert(target.capture and not target.glow.visible and target.heading.x>0. and p.slots.size()==9 and fx.flight<0.)
  assert(target.burn.hero.material.get_shader_parameter("flight") > .17)
  p._process(.54)
  assert(not target.burning.visible and target.burn.hero.visible)
  p._process(.65)
  assert(not target.capture and not target.view.visible and not p.selected and p.slots.size()==9)
  p._unhandled_key_input(key_event(KEY_D))
  assert(p.slots.size()==10 and target.flight<0. and not target.motion.holding and p.landing.source.visible)
  p._process(cast.HIT+.32)
  p._unhandled_key_input(key_event(KEY_H))
  assert(not is_instance_valid(cast) and p.slots.size()==1 and p.copies.size()==1 and p.card.visible)
  p._unhandled_key_input(key_event(KEY_ENTER))
  p._process(.36)
  assert(p.selected==fx and motion.holding)
  p._release_mouse()
  assert(p.selected==fx and motion.holding)
  p._process(.49)
  assert(fx.capture)
  p._unhandled_key_input(key_event(KEY_R))
  assert(not fx.capture and not p.selected and fx.flight<0.)
  p._process(.55)
  click(p,p.card.position,true)
  p._release_mouse()
  assert(not p.selected and not motion.holding)

func check_preview(preview, id: String) -> void:
  assert(preview.get_script().resource_path == "res://previewCode/scenes/%s.gd" % id)
  assert(preview.get_window().title.contains("(%s)" % id))
  assert(preview.find_children("OverlayContainer", "", true, false).size() == 1)
  assert(preview.card.get_node("%TitleLabel").text.begins_with(preview.strings[id.to_upper() + ".title"]))
  assert(preview.card.get_node("%EnergyIcon").visible == (id in ["beckon", "slimed", "toxic", "frantic_escape", "debris"]))
  var rarity := "curse" if id in ["normality", "ascenders_bane", "regret", "bad_luck", "guilty"] else "status"
  assert(preview.card.get_node("%TitleBanner").material.resource_path.ends_with("card_banner_%s_mat.tres" % rarity))
  match id:
    "guilty":
      check_guilty_preview(preview)
      return
    "debris":
      check_debris(preview)
      return
    "bad_luck":
      check_bad_luck(preview)
    "soot":
      preview._input(key_event(KEY_D))
      preview._process(.3)
      assert(not preview.automatic and preview.frame.draw_age < .4 and not preview.frame.focused)
      preview._input(key_event(KEY_LEFT))
      preview._unhandled_key_input(key_event(KEY_H))
      preview._process(.01)
      assert(preview.hand_size and preview.card.scale.x < 1.0)
      var move := InputEventMouseMotion.new()
      move.position = preview.get_global_transform_with_canvas() * (preview.card.position + Vector2(0,209) * preview.card.scale)
      preview._input(move)
      preview._process(.5)
      assert(preview.frame.focused and preview.frame.flame == 1.0)
      # The bottom part that received the first event stays within the
      # expanded hit box, without a second movement or a click.
      preview._input(move)
      preview._process(.05)
      assert(preview.frame.focused and preview.card.scale == Vector2.ONE)
      move.position = Vector2.ZERO
      preview._input(move)
      preview._process(.25)
      assert(not preview.frame.focused and preview.frame.lift > 0.0)
      assert(preview.card.scale.x < 1.0)
      preview._unhandled_key_input(key_event(KEY_H))
      preview._input(key_event(KEY_RIGHT))
      preview._process(.3)
      assert(preview.frame.focused)
      preview._input(key_event(KEY_S))
      preview._input(key_event(KEY_ENTER))
      preview._process(.05)
      assert(preview.frame.ignited and preview.frame.surge > 0.0)
      assert(preview.slow and preview.frame.burn.elapsed < .02)
      preview._process(.85)
      assert(preview.frame.burn.released and not preview.card.visible)
      preview._process(2.5)
      assert(preview.frame.burn.elapsed > .8 and preview.frame.burn.visible)
      preview._process(3.0)
      assert(preview.card.visible and not preview.frame.ignited)
    "frantic_escape":
      check_escape_preview(preview)
      return
    "ascenders_bane":
      var text: String = preview.card.get_node("%DescriptionLabel").text
      for word in ["ETERNAL", "UNPLAYABLE", "ETHEREAL"]:
        assert(text.contains(preview.keywords[word + ".title"]))
      assert(preview.frame.settling == 1.0)
      preview._process(Bane.SETTLE_TIME)
      assert(preview.frame.settling == 0.0)
      click(preview, preview.card.position, true, MOUSE_BUTTON_RIGHT)
      var stock: Control = preview.quick_scene.instantiate()
      assert(is_equal_approx(stock.get("_anticipationDuration"), 0.2))
      assert(is_equal_approx(preview.puff_time, stock.get("_anticipationDuration")))
      var smoke: GPUParticles2D = preview.vfx.get_node("vfx_particles/vfx_clouds")
      var wake: Bane.Wake = preview.frame.wake
      wake.set_process(false)
      preview._process(0.19)
      wake._process(0.19)
      assert(preview.card.visible and not smoke.emitting and not wake.released)
      preview._process(0.011)
      wake._process(0.011)
      assert(not preview.card.visible and wake.released)
      assert(smoke.emitting and wake.material.get_shader_parameter("dissolve") > 0.0)
      # Another copy with a longer animation keeps its own timing.
      stock.set("_anticipationDuration", 0.4)
      preview.card.get_node("%CardVfxContainer").add_child(stock)
      var other := Bane.new()
      other.bind(null)
      other.begin_exhaust(stock)
      other.wake._process(0.2)
      assert(is_equal_approx(stock.get("_anticipationDuration"), 0.4))
      assert(is_equal_approx(other.wake.material.get_shader_parameter("cover"), 0.5))
      assert(not other.wake.released and wake.released)
      stock.free()
      other.free()
      preview._input(key_event(KEY_LEFT))
      preview._process(0.05)
      assert(preview.card.visible and preview.frame.settling > 0.9 and not preview.vfx)
      assert(not preview.frame.rim.get_shader_parameter("wrapping"))
      preview._unhandled_key_input(key_event(KEY_V))
      preview.exhaust()
      assert(is_equal_approx(preview.puff_time, 0.2) and not is_instance_valid(preview.frame.wake))
      preview._process(0.21)
      assert(not preview.card.visible)
      preview.draw_card()
      preview._unhandled_key_input(key_event(KEY_V))
    "slimed":
      check_held_slime(preview)
      check_drag(preview)
    "void":
      check_void_draw(preview)
    "toxic":
      check_toxic_preview(preview)
    "burn", "dazed":
      var text: String = preview.card.get_node("%DescriptionLabel").text
      assert(text.contains(preview.keywords["UNPLAYABLE.title"]) and not text.contains("{"))
      assert(text.contains("2") if id == "burn" else text.contains(preview.keywords["ETHEREAL.title"]))
      var peak: float = STATUS_PEAK[id]
      assert(preview.frame.surge == 0.0)
      preview._process(2.0 + peak)
      assert(preview.frame.surge > 0.99)
      preview._process(2.0)
      assert(preview.frame.surge == 0.0)
      click(preview, Vector2.ZERO, true)
      assert(preview.automatic)
      click(preview, preview.card.position, true)
      preview._process(peak)
      assert(preview.frame.surge > 0.99)
      click(preview, Vector2.ZERO, true, MOUSE_BUTTON_RIGHT)
      preview._process(0.0)
      assert(preview.frame.surge == 0.0)
    "wither":
      var art = preview.samples[0].art
      assert(art.stage == 0 and art.get_parent() == preview.card.get_node("%Portrait"))
      preview._process(3.6)
      assert(is_equal_approx(preview.strike, .4))
      preview._process(1.3)
      assert(preview.level == 1 and art.stage == 1 and preview.automatic)
      assert(preview.frame.grip.ink.get_shader_parameter("previous") == 0)
      assert(art.ink.get_shader_parameter("changing"))
      assert(art.ink.get_shader_parameter("before") == preview.frame.grip.portraits[0])
      preview._process(preview.INTERVAL)
      assert(art.stage == 2 and art.ink.get_shader_parameter("before") == preview.frame.grip.portraits[1])
      assert(preview.frame.grip.ink.get_shader_parameter("previous") == 1)
      preview._process(preview.INTERVAL)
      assert(art.stage == 0 and not art.ink.get_shader_parameter("changing"))
      preview._input(key_event(KEY_UP))
      preview._process(0.1)
      assert(preview.frame.level == 1 and preview.frame.grip.stage == 1)
      click(preview, preview.card.position, true)
      preview._process(0.1)
      assert(preview.frame.level == 2 and preview.frame.grip.stage == 2)
      preview.upgrade(36)
      preview._process(.1)
      assert(preview.level == 38 and art.stage == 2 and not art.ink.get_shader_parameter("changing"))
      assert(preview.frame.grip.ink.get_shader_parameter("previous") == 2)
      assert(preview.card.get_node("%DescriptionLabel").get_parsed_text().contains("117"))
      preview._input(key_event(KEY_ENTER))
      preview._process(.42)
      assert(is_equal_approx(art.ink.get_shader_parameter("strike"), .42))
      assert(preview.frame.pressure.visible and preview.frame.pressure.form == 2)
      preview._input(key_event(KEY_DOWN))
      preview._process(.01)
      assert(preview.strike == preview.RESOLVE and preview.level == 37)
      assert(not preview.frame.pressure.visible)
      # Changing forms while the frame is hidden must still animate 1 → 2.
      preview._input(key_event(KEY_TAB))
      preview.upgrade(-36)
      preview._input(key_event(KEY_UP))
      preview._process(.25)
      preview._input(key_event(KEY_TAB))
      preview._process(.02)
      assert(preview.frame.grip.ink.get_shader_parameter("previous") == 1)
      assert(preview.frame.grip.ink.get_shader_parameter("form_index") == 2)
      assert(is_equal_approx(preview.frame.grip.ink.get_shader_parameter("upgrade"), .27))
      preview._input(key_event(KEY_B))
      preview._process(.01)
      assert(not preview.refined and preview.frame.legacy.visible)
    "normality":
      for count in [1, 2, 3, 0]:
        preview._input(key_event(KEY_RIGHT))
        preview._process(0.5)
        assert(preview.frame.count == count)
    "regret":
      assert(preview.card.get_node("%TypeLabel").text == "诅咒")
      assert(preview.card.get_node("%DescriptionLabel").get_parsed_text().contains("手牌数量"))
      assert(preview.cards == 1 and preview.frame.tension == 0.0)
      var mouse := InputEventMouseMotion.new()
      mouse.position = preview.get_global_transform_with_canvas() * (preview.card.position + Vector2(146,0) * preview.card.scale)
      preview._input(mouse)
      preview._process(.35)
      assert(preview.frame.reach.x > .9)
      assert(preview.frame.shadows.ink.get_shader_parameter("reach") == preview.frame.reach)
      mouse.position = Vector2.ZERO
      preview._input(mouse)
      preview._process(.55)
      assert(preview.frame.reach.length() < .01)
      preview._input(key_event(KEY_LEFT))
      assert(preview.cards == 1)
      click(preview, preview.card.position, true)
      preview._input(key_event(KEY_RIGHT))
      preview._process(0.2)
      assert(preview.cards == 3 and preview.frame.tension > 0.0)
      click(preview, preview.card.position, true, MOUSE_BUTTON_RIGHT)
      assert(preview.cards == 2)
      click(preview, preview.card.position, true, MOUSE_BUTTON_WHEEL_UP)
      assert(preview.cards == 3)
      click(preview, preview.card.position, true, MOUSE_BUTTON_WHEEL_DOWN)
      assert(preview.cards == 2)
      var home: Transform2D = preview.card.get_transform()
      preview._input(key_event(KEY_ENTER))
      preview._process(Regret.GATHER)
      assert(preview.frame.lifting and preview.frame.impact == 0.0)
      preview._process(preview.TO_CENTER - Regret.GATHER + Regret.PEAK)
      assert(preview.frame.impact == 1.0)
      assert(preview.frame.grip == Regret.Grip.BIND and not preview.frame.fragments.visible)
      preview._process(.38)
      assert(is_equal_approx(preview.card.position.x, home.origin.x) and preview.card.rotation == 0.0 and preview.card.modulate.a == 1.0)
      assert(not preview.frame.shadows.visible)
      preview._process(.4)
      assert(preview.card.get_transform().is_equal_approx(home) and preview.card.modulate.a == 1.0)
      assert(preview.frame.shadows.visible and not preview.frame.fragments.visible)
      var slow := key_event(KEY_ENTER)
      slow.shift_pressed = true
      preview._input(slow)
      preview._process(.6)
      assert(preview.frame.lifting and preview.slow and preview.frame.impact == 0.0)
      preview._process(.62)
      assert(preview.frame.impact == 1.0)
      preview._process(.16)
      assert(preview.frame.withdrawal > 0.0 and preview.frame.withdrawal < 1.0)
      preview._process(.16)
      assert(not preview.frame.shadows.visible and not preview.frame.fragments.visible)
    "beckon":
      assert(preview.frame.get_script() == Beckon)
      assert(preview.frame.sprite.resource_path == "res://images/vfx/fire/flame_paricle_tex.png")
      assert(preview.action == Beckon.Action.REVEAL)
      preview._process(1.2)
      assert(preview.action == Beckon.Action.DRAW)
      preview._process(Beckon.DRAW_TIME)
      assert(preview.action == Beckon.Action.WATCH)
      preview._process(3.7)
      assert(preview.action == Beckon.Action.LIFT)
      preview._input(key_event(KEY_D))
      preview._input(key_event(KEY_S))
      preview._process(3.2)
      assert(preview.slow and preview.frame.draw_in > 0.95)
      preview._input(key_event(KEY_S))
      preview._process(0.5)
      assert(preview.frame.action == Beckon.Action.WATCH)
      drag(preview, Vector2(20,20), 0.4)
      assert(preview.frame.focus.x < -0.65)
      drag(preview, Vector2(1900,20), 0.4)
      assert(preview.frame.focus.x > 0.65)
      var shift: Vector2 = preview.frame.eye.get_shader_parameter("shift")
      assert(absf(shift.x) <= 48.0 and absf(shift.y) <= 25.0)
      assert(shift.is_equal_approx((preview.frame.pupil - Beckon.EYE) * 4.0))
      var right: float = preview.frame.focus.x
      preview._process(2.05)
      assert(preview.frame.focus.x < right - 0.2)
      preview._process(0.6)
      assert(absf(preview.frame.focus.x - right) < 0.05)
      drag(preview, preview.card.position + Beckon.EYE * preview.card.scale, 0.07)
      assert(preview.frame.hovering and preview.frame.eye.get_shader_parameter("attention") > 1.0)
      preview._process(0.45)
      check_beckon_rim(preview.frame)
      click(preview, preview.card.position, true)
      drag(preview, preview.card.position - Vector2(0, preview.size.y * 0.22), 0.3)
      assert(preview.holding and preview.frame.grip == 1.0)
      check_beckon_rim(preview.frame)
      click(preview, preview.card.position, true, MOUSE_BUTTON_RIGHT)
      preview._process(0.21)
      assert(not preview.holding and preview.frame.release == 0.0 and preview.frame.grip == 0.0)
      assert(preview.speed == 1)
      preview._input(key_event(KEY_F))
      assert(preview.speed == 2)
      click(preview, preview.card.position, true)
      click(preview, preview.card.position, false)
      preview._process(0.22)
      assert(preview.frame.release > 0)
      click(preview, preview.card.position, true, MOUSE_BUTTON_RIGHT)
      preview._process(0.26)
      preview._process(0.04)
      assert(preview.frame.flare == Beckon.EYE_ACCENT and preview.frame.draw_in == 0.0)
      assert(preview.frame.wave < 0.0 and preview.frame.warmth == 1.0)
  assert(not preview.automatic)
  preview._unhandled_key_input(key_event(KEY_H))
  preview._unhandled_key_input(key_event(KEY_V))
  preview._process(0.02)
  assert(not preview.frame.visible)
  if id == "bad_luck":
    for item in preview.frame.original:
      assert(item.visible)
    assert(not preview.frame.hand.visible and not preview.frame.chips[0].visible and not preview.frame.chips[1].visible)
    assert(preview.frame.stage.render_target_update_mode == SubViewport.UPDATE_DISABLED)
    assert(preview.frame.sheet.render_target_update_mode == SubViewport.UPDATE_DISABLED)
  if id == "regret":
    assert(not preview.frame.shadows.is_visible_in_tree())
    assert(not preview.frame.fragments.visible)
    assert(preview.frame.surface.texture == preview.frame.original)
    assert(preview.frame.surface.material == preview.frame.original_material)
  if id == "wither":
    assert(not preview.samples[0].art.visible)
    assert(preview.card.get_node("%Portrait").texture == preview.portraits[2])
  if id == "toxic":
    assert(not preview.frame.foam.visible)
  if id in ["slimed", "void", "beckon", "burn", "toxic", "dazed", "ascenders_bane", "soot"]:
    assert(preview.frame.surface.texture == preview.frame.original)
  if id in ["slimed", "void", "burn", "toxic", "dazed", "ascenders_bane", "soot"]:
    assert(preview.frame.surface.material == preview.frame.original_material)
  else:
    assert(preview.card.scale.x < 1.0)
  assert(preview.find_children("OverlayContainer", "", true, false).size() == 1)
  preview._unhandled_key_input(key_event(KEY_R))
  preview._process(0.02)
  assert(preview.automatic == (id != "toxic") and preview.frame.visible and not preview.hand_size)
  if id == "regret":
    assert(preview.cards == 1 and preview.frame.impact == 0.0 and preview.frame.tension == 0.0)
    assert(not preview.slow and preview.card.rotation == 0.0 and preview.card.modulate.a == 1.0)
  if id == "slimed":
    assert(not preview.dragging and not preview.snapped)
    assert(preview.frame.tip_lag.is_zero_approx())
  elif id == "void":
    assert(preview.draw_age < 0.0)
  elif id in STATUS_PEAK:
    assert(preview.frame.surge == 0.0)
  elif id == "wither":
    assert(preview.frame.level == 0 and preview.frame.grip.stage == 0)
    assert(preview.refined and preview.frame.grip.visible and not preview.frame.legacy.visible)

func check_toxic_preview(p: ToxicPreview) -> void:
  var text: String = p.card.get_node("%DescriptionLabel").text
  assert(p.card.get_node("%EnergyLabel").text == "1")
  assert(text.contains("5") and text.contains(p.keywords["EXHAUST.title"]))
  assert(not text.contains("{") and not text.contains(p.keywords["UNPLAYABLE.title"]))
  var home := p.card.position
  var rest := p.card.get_transform()
  var fx := p.frame
  var high := home - Vector2(0, p.PLAY_DISTANCE + 12.0)
  p._process(6.0)
  click(p, Vector2.ZERO, true)
  click(p, Vector2.ZERO, false)
  assert(not p.automatic and p.mode == p.Mode.READY and fx.speed == 1.0)
  assert(not fx.plume.visible and fx.foam.multimesh.instance_count == 6)
  assert(not fx.overflow.visible and fx.overflow.get_parent() == fx)
  assert(fx.plume.multimesh.instance_count == Toxic.VENTS.size() * 4)
  var last_birth: float = fx.froth.get_shader_parameter("last_start")
  assert(last_birth > 0.0 and last_birth < 0.5)
  click(p, home, true)
  p._process(0.06)
  assert(not p.guide.visible and fx.surge == 0.0)
  click(p, home + Vector2(3, 2), false)
  assert(p.mode == p.Mode.BOIL)
  var phase := fx.flow_clock
  for tick in 56:
    p._process(1.0 / 60.0)
    assert(fx.flow_clock > phase)
    assert(is_equal_approx(fx.rim.get_shader_parameter("phase"), fx.flow_clock))
    if tick == 0:
      assert(fx.speed > 6.0 and fx.surge > 0.7)
      assert(fx.plume.is_visible_in_tree() and fx.foam.material == fx.bubbles)
      assert(fx.froth.get_shader_parameter("progress") < last_birth)
    if tick == 6:
      assert(fx.speed > 8.9 and fx.surge > 0.99)
      assert(p.card.position.y < home.y and p.card.scale.x > rest.get_scale().x)
    # The entire card is covered before the damage cue at ~0.27 s.
    # The outer bubbles finish first and the portrait settles last.
    if tick in [0, 15, 24]:
      assert(fx.overflow.is_visible_in_tree() and fx.wash.is_visible_in_tree())
      assert(is_equal_approx(fx.surge_fx.get_shader_parameter("age"), p.age))
      assert(is_equal_approx(fx.wash.material.get_shader_parameter("age"), p.age))
    if tick == 43:
      assert(not fx.overflow.visible)
      # The last bubbles finish even after emission stops and the rim slows.
      assert(fx.speed > 1.0 and fx.speed < 5.0)
      assert(fx.plume.visible and fx.froth.get_shader_parameter("progress") > last_birth)
    phase = fx.flow_clock
  assert(fx.speed == 1.0 and fx.surge == 0.0 and p.mode == p.Mode.READY)
  assert(not fx.plume.visible and fx.foam.visible)
  assert(p.card.get_transform().is_equal_approx(rest))
  # Pull short, return from above the line, cancel, and lose focus.
  for reason in ["short", "back", "right", "focus", "held"]:
    click(p, home, true)
    if reason == "held":
      p._process(p.TAP_TIME + 0.1)
    elif reason == "short":
      drag(p, home - Vector2(0, 44), 0.1)
    else:
      drag(p, high, 0.1)
      assert(p.guide.visible and p.card.position.is_equal_approx(high))
      if reason == "back":
        drag(p, home, 0.1)
      elif reason == "right":
        click(p, high, true, MOUSE_BUTTON_RIGHT)
      else:
        assert(p.get_window().focus_exited.is_connected(p.cancel_drag))
        p.cancel_drag()
    click(p, p.card.position, false)
    assert(p.mode == p.Mode.RETURN)
    p._process(0.20)
    assert(p.mode == p.Mode.READY and p.card.position.is_equal_approx(home))
    assert(fx.surge == 0.0 and not fx.clearing)
  for by_key in [false, true]:
    if by_key:
      p._unhandled_key_input(key_event(KEY_LEFT))
    else:
      click(p, home, true)
      drag(p, home - Vector2(0, 320), 0.1)
      assert(is_equal_approx(p.card.position.y, home.y - p.MAX_LIFT))
      click(p, home - Vector2(0, 320), false)
    p._process(0.05)
    assert(p.mode == p.Mode.PLAY and not p.guide.visible)
    assert(fx.clearing and fx.foam.material == fx.pop and fx.speed == 1.0)
    assert(fx.surge == 0.0 and fx.portrait_fx.get_shader_parameter("drain") > 0.0)
    assert(not fx.plume.visible and fx.wake.get_shader_parameter("heat") == 0.0)
    assert(not fx.overflow.visible and not fx.wash.visible)
    p._process(0.10)
    # Both currents reach the portrait before the last drop closes.
    var drain: float = fx.wake.get_shader_parameter("drain")
    assert(is_equal_approx(drain, fx.portrait_fx.get_shader_parameter("drain")))
    assert(drain > 0.5 and drain < 1.0 and fx.edge.modulate.a == 0.0)
    p._process(0.12)
    assert(not fx.foam.visible and fx.modulate.a == 0.0 and fx.surge == 0.0)
    assert(fx.wake.get_shader_parameter("drain") == 1.0)
    p._process(0.27)
    assert(not p.card.visible)
    p._process(p.RETRY)
    assert(p.card.visible and p.card.modulate == Color.WHITE and p.mode == p.Mode.READY)
    assert(fx.modulate.a == 1.0 and fx.foam.visible and fx.foam.material == fx.bubbles)
    assert(not fx.clearing and p.card.get_transform().is_equal_approx(rest))
    assert(fx.edge.modulate.a == 1.0 and fx.wake.get_shader_parameter("drain") == 0.0)
  p._unhandled_key_input(key_event(KEY_RIGHT))
  p._process(Toxic.PEAK)
  assert(fx.speed > 8.9 and fx.plume.visible)
  p._unhandled_key_input(key_event(KEY_V))
  p._process(0.02)
  assert(not fx.plume.visible and not fx.foam.visible and not fx.overflow.visible and not fx.wash.visible)
  p._unhandled_key_input(key_event(KEY_V))
  p._process(0.02)
  assert(fx.plume.visible)
  p._unhandled_key_input(key_event(KEY_LEFT))
  p._process(0.05)
  assert(fx.clearing and not fx.plume.visible and fx.surge == 0.0)
  assert(not fx.overflow.visible)
  p._process(0.47)
  p._unhandled_key_input(key_event(KEY_R))
  assert(p.mode == p.Mode.READY and p.card.visible and fx.flow_clock == 0.0)
  assert(not fx.clearing and not p.automatic and fx.speed == 1.0)
  p._unhandled_key_input(key_event(KEY_SPACE))
  p._process(1.5)
  assert(p.automatic and p.mode == p.Mode.BOIL)
  p._process(1.0)
  p._process(1.5)
  assert(p.mode == p.Mode.PLAY)
  p._unhandled_key_input(key_event(KEY_R))
  click(p, home, true)
  drag(p, high, 0.05)
  p._unhandled_key_input(key_event(KEY_R))
  click(p, high, false)
  assert(p.mode == p.Mode.READY and not p.automatic and p.card.position.is_equal_approx(home))

func check_void_draw(preview: VoidPreview) -> void:
  var abyss := preview.frame
  var rest := PackedVector2Array()
  for i in VoidFrame.SHARDS:
    rest.append(abyss.shard_position(i, 0.0))
  click(preview, preview.card.position, true)
  preview._process(0.0)
  # The same chips make one revolution from their resting positions.
  for i in VoidFrame.SHARDS:
    var previous := rest[i]
    assert(abyss.shard_position(i, abyss.orbit_progress(i)).is_equal_approx(previous))
    var swept := 0.0
    for step in range(1, 60):
      var point := abyss.shard_position(i, step / 60.0)
      assert(not Rect2(-108,-204,216,54).has_point(point))
      assert(not Rect2(-122,37,244,136).has_point(point))
      swept += (previous - VoidFrame.CORE).angle_to(point - VoidFrame.CORE)
      previous = point
    # Last sample just before the core, where the direction becomes undefined.
    var approach := abyss.shard_position(i, 0.999) - VoidFrame.CORE
    swept += (previous - VoidFrame.CORE).angle_to(approach)
    assert(absf(swept - TAU) < 0.025)
  preview._process(VoidFrame.IMPACT)
  assert(abyss.pull > 0.99 and abyss.flash == 0.0)
  for i in VoidFrame.SHARDS:
    assert(abyss.shard_position(i, abyss.orbit_progress(i)).is_equal_approx(VoidFrame.CORE))
  preview._process(VoidFrame.PEAK - VoidFrame.IMPACT)
  assert(abyss.flash > 0.99)
  preview._process(VoidFrame.DURATION - VoidFrame.PEAK)
  assert(abyss.flash == 0.0 and abyss.pull == 0.0)
  click(preview, Vector2.ZERO, true, MOUSE_BUTTON_RIGHT)
  preview._process(0.5)
  assert(abyss.pull > 0.0 and abyss.flash == 0.0)

func drag(preview, point: Vector2, delta: float) -> void:
  var motion := InputEventMouseMotion.new()
  motion.button_mask = MOUSE_BUTTON_MASK_LEFT
  motion.position = preview.get_global_transform_with_canvas() * point
  preview._input(motion)
  preview._process(delta)

func check_held_slime(preview: SlimedPreview) -> void:
  var start := preview.card.position
  var fx := preview.frame
  click(preview, start, true)
  # Lifting fast pulls the tips down and back. Hold above the snap threshold.
  var high := start + Vector2(105,-118)
  for i in range(1, 10):
    drag(preview, start.lerp(high, i / 9.0), 1.0/60.0)
  assert(fx.tip_lag.x < fx.skin_lag.x and fx.tip_lag.y > fx.skin_lag.y)
  assert(fx.gel.get_shader_parameter("tip_lag").is_equal_approx(fx.tip_lag))
  assert(fx.flow.get_shader_parameter("skin_lag").is_equal_approx(fx.skin_lag))
  # A stationary card allows the material to swing past rest and settle.
  var overshoot := false
  for i in 90:
    preview._process(1.0/60.0)
    overshoot = overshoot or (fx.tip_lag.x > 1.0 and fx.tip_lag.y < -1.0)
    assert(preview.card.position.is_equal_approx(high))
    assert(preview.dragging and not preview.snapped and preview.release_age < 0.0)
  assert(overshoot and fx.tip_lag.length() < 0.2)
  var low := start + Vector2(-95,-54)
  for i in range(1, 10):
    drag(preview, high.lerp(low, i / 9.0), 1.0/60.0)
  assert(fx.tip_lag.x > 0.0 and fx.tip_lag.y < 0.0)
  # Returning from beyond the upper limit should immediately move the card.
  drag(preview, start + Vector2(0,-220), 1.0/60.0)
  var limit := preview.card.position
  var down := start + Vector2(0,-168)
  drag(preview, down, 1.0/60.0)
  assert(is_equal_approx(preview.card.position.y, limit.y + 52.0))
  click(preview, down, false)
  preview._process(2.0)
  assert(not preview.snapped and preview.card.position.is_equal_approx(start))

func check_drag(preview: SlimedPreview) -> void:
  var start: Vector2 = preview.card.position
  for height in [55, 125]:
    click(preview, start, true)
    var end := start + Vector2(30, -height)
    drag(preview, end, 0.03)
    assert(preview.card.position.is_equal_approx(end))
    click(preview, end, false)
    preview._process(0.18)
    assert(preview.snapped == (height == 125))
    assert((preview.frame.gel.get_shader_parameter("snap") > 0) == preview.snapped)
    preview._process(2.0)
    assert(preview.card.position.is_equal_approx(start))
