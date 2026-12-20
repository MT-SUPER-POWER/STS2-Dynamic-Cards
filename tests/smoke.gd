extends SceneTree

const CardPreview := preload("res://previewCode/shared/card_preview.gd")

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
	for id in ["wither", "normality", "beckon", "slimed", "void"]:
		var demo = load("res://preview/%s.tscn" % id).instantiate()
		root.add_child(demo)
		demo.set_process(false)
		demo._process(0.0)
		check_preview(demo, id)
		demo.free()

	# Test the exported frame separately from the standalone previews.
	var preview := CardPreview.new()
	root.add_child(preview)
	assert(preview.mount_game())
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

func check_preview(preview, id: String) -> void:
	assert(preview.get_script().resource_path == "res://previewCode/scenes/%s.gd" % id)
	assert(preview.card.get_node("%TitleLabel").text.begins_with(preview.strings[id.to_upper() + ".title"]))
	assert(preview.card.get_node("%EnergyIcon").visible == (id in ["beckon", "slimed"]))
	match id:
		"slimed":
			check_drag(preview)
		"void":
			click(preview, preview.card.position, true)
			# Verify the sequence without pinning the animation to specific frames.
			var pulled := false
			var flashed := false
			for tick in 150:
				preview._process(1.0 / 60.0)
				if preview.frame.pull > 0.95:
					pulled = true
				if preview.frame.flash > 0.95:
					assert(pulled)
					flashed = true
			assert(flashed)
			assert(preview.frame.flash == 0.0 and preview.frame.pull == 0.0)
		"wither":
			preview._input(key_event(KEY_UP))
			preview._process(0.1)
			assert(preview.frame.level == 1)
		"normality":
			for count in [1, 2, 3, 0]:
				preview._input(key_event(KEY_RIGHT))
				preview._process(0.5)
				assert(preview.frame.count == count)
		"beckon":
			click(preview, preview.card.position, true)
			preview._process(0.22)
			assert(preview.frame.release > 0)
			click(preview, preview.card.position, true, MOUSE_BUTTON_RIGHT)
			preview._process(0.22)
			assert(preview.frame.draw_in > 0)
	assert(not preview.automatic)
	preview._unhandled_key_input(key_event(KEY_H))
	preview._unhandled_key_input(key_event(KEY_V))
	preview._process(0.02)
	assert(not preview.frame.visible)
	if id in ["slimed", "void", "beckon"]:
		assert(preview.frame.surface.texture == preview.frame.original)
	if id in ["slimed", "void"]:
		assert(preview.frame.surface.material == preview.frame.original_material)
	else:
		assert(preview.card.scale.x < 1.0)
	assert(preview.find_children("OverlayContainer", "", true, false).size() == 1)
	preview._unhandled_key_input(key_event(KEY_R))
	preview._process(0.02)
	assert(preview.automatic and preview.frame.visible and not preview.hand_size)

func check_drag(preview) -> void:
	var start: Vector2 = preview.card.position
	for height in [55, 125]:
		click(preview, start, true)
		var motion := InputEventMouseMotion.new()
		var end := start + Vector2(30, -height)
		motion.position = preview.get_global_transform_with_canvas() * end
		preview._input(motion)
		preview._process(0.03)
		assert(preview.card.position.is_equal_approx(end))
		click(preview, end, false)
		preview._process(0.18)
		assert(preview.snapped == (height == 125))
		assert((preview.frame.gel.get_shader_parameter("snap") > 0) == preview.snapped)
		preview._process(2.0)
		assert(preview.card.position.is_equal_approx(start))
