extends SceneTree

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
	var preview := preload("res://preview/card_preview.gd").new()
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
	passed = true
	print("PASS: packaged frames, upgrades, lock/reset, play/hold, pool cleanup")
	quit()
