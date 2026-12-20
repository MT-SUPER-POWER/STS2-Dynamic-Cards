extends SceneTree

const StatusPreview := preload("res://previewCode/scenes/slimed_void.gd")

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
	for turn in [[0,0,0], [1,1,1], [2,2,0], [38,3,2], [38,0,0]]:
		states.wither = turn[0]
		states.normality = turn[1]
		states.beckon = turn[2]
		for frame in frames.values():
			frame._process(0.06)
			frame._process(0.16)
		await process_frame
		assert(frames.wither.effect.level == turn[0])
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

func check_status_preview(preview: StatusPreview) -> void:
	assert(preview.slime.get_node("%EnergyIcon").visible)
	assert(not preview.vortex.get_node("%EnergyIcon").visible)
	click(preview, preview.vortex.position, true)
	preview._process(0.82)
	assert(preview.abyss.pull > 0.95 and preview.release_age < 0.0)
	preview._process(0.14)
	assert(preview.abyss.flash > 0.95)
	preview._process(1.0)
	assert(preview.abyss.flash == 0.0 and preview.abyss.pull == 0.0)
	var start := preview.slime.position
	for height in [55, 125]:
		click(preview, start, true)
		var motion := InputEventMouseMotion.new()
		var end := start + Vector2(30, -height)
		motion.position = preview.get_global_transform_with_canvas() * end
		preview._input(motion)
		preview._process(0.03)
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
