extends SceneTree

const StatusPreview := preload("res://previewCode/scenes/slimed_void.gd")
const VoidFrame := StatusPreview.VoidFrame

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
	# The standalone scene mounts the local game once for both sets of checks.
	var preview: StatusPreview = preload("res://preview/slimed_void.tscn").instantiate()
	root.add_child(preview)
	preview.set_process(false)
	assert(preview.deck != null)
	check_status_preview(preview)
	assert(ProjectSettings.load_resource_pack("res://dist/Sts2DynamicCards/Sts2DynamicCards.pck", true))
	var scene := load("res://Sts2DynamicCards/frame.tscn") as PackedScene
	assert(scene)
	for id in states:
		var card := preview.make_card(preview, id)
		var portrait: TextureRect = card.get_node("%Portrait")
		portraits[id] = portrait
		var frame := scene.instantiate()
		card.get_node("%OverlayContainer").add_child(frame)
		frame.bind_card(id, portrait, func(): return states[id])
		frame.set_process(false)
		frames[id] = frame
	for turn in [[0,0,0], [1,1,1], [2,2,0], [38,3,2], [38,0,0], [0,0,0]]:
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
		assert(frames.beckon.state == turn[2])
		assert(frames.beckon.eye.material == frames.beckon.effect.eye)
		if turn[2] == 1:
			assert(frames.beckon.effect.release > 0)
		if turn[2] == 2:
			assert(frames.beckon.effect.draw_in > 0)
	var eye = frames.beckon.eye
	for frame in frames.values():
		frame.detach()
		assert(not frame.visible)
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
	print("PASS: packaged frames, upgrades, lock/reset, play/hold, pool cleanup, preview scenes, drag/snap and draw")
	quit()

func click(preview: StatusPreview, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = preview.get_global_transform_with_canvas() * point
	preview._input(event)

func drag(preview: StatusPreview, point: Vector2, delta: float) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = preview.get_global_transform_with_canvas() * point
	preview._input(motion)
	preview._process(delta)

func check_void_draw(preview: StatusPreview) -> void:
	var abyss := preview.abyss
	var rest := PackedVector2Array()
	for i in VoidFrame.SHARDS:
		rest.append(abyss.shard_position(i, 0.0))
	click(preview, preview.vortex.position, true)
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
	assert(abyss.pull > 0.99 and abyss.flash == 0.0 and preview.release_age < 0.0)
	for i in VoidFrame.SHARDS:
		assert(abyss.shard_position(i, abyss.orbit_progress(i)).is_equal_approx(VoidFrame.CORE))
	preview._process(VoidFrame.PEAK - VoidFrame.IMPACT)
	assert(abyss.flash > 0.99)
	preview._process(VoidFrame.DURATION - VoidFrame.PEAK)
	assert(abyss.flash == 0.0 and abyss.pull == 0.0)

func check_held_slime(preview: StatusPreview) -> void:
	var start := preview.slime.position
	var fx := preview.slime_fx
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
		assert(preview.slime.position.is_equal_approx(high))
		assert(preview.dragging and not preview.snapped and preview.release_age < 0.0)
	assert(overshoot and fx.tip_lag.length() < 0.2)
	var low := start + Vector2(-95,-54)
	for i in range(1, 10):
		drag(preview, high.lerp(low, i / 9.0), 1.0/60.0)
	assert(fx.tip_lag.x > 0.0 and fx.tip_lag.y < 0.0)
	# Returning from beyond the upper limit should immediately move the card.
	drag(preview, start + Vector2(0,-220), 1.0/60.0)
	var limit := preview.slime.position
	var down := start + Vector2(0,-168)
	drag(preview, down, 1.0/60.0)
	assert(is_equal_approx(preview.slime.position.y, limit.y + 52.0))
	click(preview, down, false)
	preview._process(2.0)
	assert(not preview.snapped and preview.slime.position.is_equal_approx(start))

func check_status_preview(preview: StatusPreview) -> void:
	assert(preview.slime.get_node("%EnergyIcon").visible)
	assert(not preview.vortex.get_node("%EnergyIcon").visible)
	check_void_draw(preview)
	check_held_slime(preview)
	var start := preview.slime.position
	for height in [55, 125]:
		click(preview, start, true)
		var end := start + Vector2(30, -height)
		drag(preview, end, 0.03)
		assert(preview.slime.position.is_equal_approx(end))
		click(preview, end, false)
		preview._process(0.18)
		assert(preview.snapped == (height == 125))
		assert((preview.slime_fx.gel.get_shader_parameter("snap") > 0) == preview.snapped)
		preview._process(2.0)
		assert(preview.slime.position.is_equal_approx(start))
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_V
	preview._unhandled_key_input(key)
	preview._process(0.02)
	for effect in [preview.slime_fx, preview.abyss]:
		assert(not effect.visible and effect.surface.texture == effect.original)
		assert(effect.surface.material == effect.original_material)
	key.keycode = KEY_R
	preview._unhandled_key_input(key)
	preview._process(0.02)
	assert(preview.automatic and preview.slime_fx.visible and preview.abyss.visible)
