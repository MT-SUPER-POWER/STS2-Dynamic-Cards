extends "res://previewCode/shared/card_preview.gd"

# Standalone preview. Everything here, including the draw event, is simulated.
const SlimedFrame := preload("res://previewCode/slimed/slimed_frame.gd")
const VoidFrame := preload("res://previewCode/void/void_frame.gd")
const Backdrop := preload("res://preview/slimed_void/status_backdrop.gdshader")
const REST_OFFSET := Vector2(-360, 12)
const SCALE := 1.7
const LIFT := 127.0
const SNAP_AT := 0.78
const CYCLE := 12.0

var slime: Control
var vortex: Control
var slime_fx := SlimedFrame.new()
var abyss := VoidFrame.new()
var atmosphere := ShaderMaterial.new()
var hint: Label
var automatic := true
var effects := true
var clock := 0.0
var drag_origin := Vector2.ZERO
var dragging := false
var offset := Vector2.ZERO
var released_from := Vector2.ZERO
var release_age := -1.0
var snapped := false
var draw_age := -1.0

func _ready() -> void:
	if not mount_game():
		return
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	atmosphere.shader = Backdrop
	backdrop.material = atmosphere
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(backdrop)
	slime = make_card(self, "slimed")
	vortex = make_card(self, "void")
	for pair in [[slime, slime_fx], [vortex, abyss]]:
		var card: Control = pair[0]
		card.scale = Vector2.ONE * SCALE
		card.get_node("%OverlayContainer").add_child(pair[1])
		pair[1].bind(card.get_node("%Portrait"))
	hint = make_label(21, Color("e7e5da"))
	hint.size.x = 1800
	hint.visible = not OS.get_cmdline_user_args().has("--clean")
	render(0.0)

func _process(delta: float) -> void:
	clock += delta
	if automatic:
		demo(fposmod(clock, CYCLE))
	else:
		if draw_age >= 0.0:
			draw_age += delta
		if release_age >= 0.0 and not dragging:
			release_age += delta
			settle()
	render(delta)

func demo(t: float) -> void:
	# Hold and shake without playing, let it settle, then pull far enough to snap.
	var second := t >= 6.75
	var pull := Vector2(58, -LIFT) if second else Vector2(-21, -0.68 * LIFT)
	var start := 6.75 if second else 0.32
	var release := 8.54 if second else 3.62
	snapped = t >= release and second
	offset = pull * smoothstep(start, start + 0.82, t)
	if second:
		var bounce := sin(PI * smoothstep(7.53, 8.28, t))
		offset.y += 54.0 * bounce * bounce
	else:
		var swing := smoothstep(1.0, 1.37, t) * (1.0 - smoothstep(2.72, 3.13, t))
		offset += Vector2(100.0 * sin(6.35 * (t - 1.0)), 32.0 * sin(9.6 * (t - 1.0))) * swing
	release_age = t - release
	if release_age >= 0.0:
		released_from = pull
		settle()
	draw_age = t - (9.62 if t >= 9.62 else 4.4)
	if draw_age < 0.0 or draw_age >= VoidFrame.DURATION:
		draw_age = -1.0

func settle() -> void:
	var t := maxf(0.0, release_age - (0.44 if snapped else 0.0))
	if t >= 1.25:
		offset = Vector2.ZERO
		return
	# A short follow-through, then a smaller reverse swing.
	offset = released_from * (1.0 - smoothstep(0.0, 0.39, t))
	if t > 0.39:
		offset -= released_from * sin((t - 0.39) * 17.0) * 0.17 * exp(-8.0 * (t - 0.39))

func render(delta: float) -> void:
	var origin := size * 0.5 + REST_OFFSET
	var lift := clampf(-offset.y / LIFT, 0.0, 1.0)
	slime.position = origin + offset
	slime.rotation = offset.x * 0.00062
	vortex.position = origin + Vector2(720, 0)
	# Keep the gel's contact points in world space while the card tilts.
	var foot := slime.get_transform().affine_inverse() * (origin + Vector2(0, 217) * SCALE)
	slime_fx.track(offset / SCALE, delta)
	slime_fx.pose(clock, foot, lift, release_age, snapped, effects)
	abyss.pose(clock, draw_age, effects)
	atmosphere.set_shader_parameter("phase", clock)
	atmosphere.set_shader_parameter("lift", lift)
	hint.position = (size - hint.size) * Vector2(0.5, 1.0) - Vector2(0, 10)
	hint.text = "拖动黏液   ·   %s       右键  抽到虚空       空格  %s       V  %s       R  重置" % [
		"松开断丝" if lift > SNAP_AT else "按住摇晃，轻拉回弹，拉高断丝",
		"切换手动" if automatic else "自动演示", "原版" if effects else "动效"]

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and dragging:
		var point := make_canvas_position_local(event.position)
		offset = (point - drag_origin).clamp(Vector2(-132, -LIFT), Vector2(132, 0))
		# At the edge of the preview, respond as soon as the pointer reverses.
		drag_origin = point - offset
	elif event is InputEventMouseButton:
		var point := make_canvas_position_local(event.position)
		var bounds := Rect2(-150,-211,300,422)
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and dragging:
			dragging = false
			snapped = -offset.y > LIFT * SNAP_AT
			release_age = -1.0 if offset.is_zero_approx() else 0.0
			released_from = offset
		elif event.pressed and (event.button_index == MOUSE_BUTTON_RIGHT or (
				event.button_index == MOUSE_BUTTON_LEFT and bounds.has_point(vortex.get_transform().affine_inverse() * point))):
			manual()
			draw_age = 0.0
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT and bounds.has_point(slime.get_transform().affine_inverse() * point):
			manual()
			drag_origin = point - offset
			dragging = true
			release_age = -1.0
			snapped = false

func manual() -> void:
	if automatic:
		automatic = false
		if release_age < 0.0 and not offset.is_zero_approx():
			release_age = 0.0
			released_from = offset

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_V:
			effects = not effects
		KEY_SPACE, KEY_R:
			if automatic and event.keycode == KEY_SPACE:
				manual()
			else:
				automatic = true
				dragging = false
				clock = 0.0
				demo(0.0)
				slime_fx.track(Vector2.ZERO, 0.0)
				if event.keycode == KEY_R:
					effects = true
