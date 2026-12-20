extends "res://previewCode/shared/single_card.gd"

const SlimedFrame := preload("res://previewCode/slimed/slimed_frame.gd")
const LIFT := 127.0
const SNAP_AT := 0.78
const CYCLE := 10.0

var frame := SlimedFrame.new()
var drag_origin := Vector2.ZERO
var dragging := false
var offset := Vector2.ZERO
var released_from := Vector2.ZERO
var release_age := -1.0
var snapped := false

func _ready() -> void:
	if not mount_game():
		return
	build_backdrop(Color(0.22, 0.47, 0.19))
	show_card("slimed", frame)
	frame.bind(card.get_node("%Portrait"))

func reset_demo() -> void:
	dragging = false
	demo(0.0)

func update_card(delta: float) -> String:
	if automatic:
		demo(fposmod(clock, CYCLE))
	elif release_age >= 0.0 and not dragging:
		release_age += delta
		settle()
	var origin := card.position
	var lift := clampf(-offset.y / LIFT, 0.0, 1.0)
	card.position += offset
	card.rotation = offset.x * 0.00062
	# Keep the gel's contact points in world space while the card tilts.
	var foot := card.get_transform().affine_inverse() * (origin + Vector2(0, 211) * card.scale)
	frame.pose(clock, foot, lift, release_age, snapped, effects)
	atmosphere.set_shader_parameter("lift", lift)
	return "Release to snap" if lift > SNAP_AT else "Drag up  Stretch and release"

func demo(t: float) -> void:
	# First return a short pull, then play from a full stretch.
	snapped = t >= 6.05
	var second := t >= 4.8
	var pull := Vector2(58, -LIFT) if second else Vector2(-74, -0.71 * LIFT)
	var start := 4.8 if second else 0.55
	var release := 6.05 if second else 1.8
	offset = pull * smoothstep(start, start + 0.96, t)
	release_age = t - release
	if release_age >= 0.0:
		released_from = pull
		settle()

func settle() -> void:
	var t := maxf(0.0, release_age - (0.44 if snapped else 0.0))
	if t >= 1.25:
		offset = Vector2.ZERO
		return
	# A short follow-through, then a smaller reverse swing.
	offset = released_from * (1.0 - smoothstep(0.0, 0.39, t))
	if t > 0.39:
		offset -= released_from * sin((t - 0.39) * 17.0) * 0.17 * exp(-8.0 * (t - 0.39))

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and dragging:
		var delta := make_canvas_position_local(event.position) - drag_origin
		offset = delta.clamp(Vector2(-132, -LIFT), Vector2(132, 0))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var point := make_canvas_position_local(event.position)
		if not event.pressed and dragging:
			dragging = false
			snapped = -offset.y > LIFT * SNAP_AT
			release_age = -1.0 if offset.is_zero_approx() else 0.0
			released_from = offset
		elif event.pressed and over_card(point):
			automatic = false
			drag_origin = point - offset
			dragging = true
			release_age = -1.0
			snapped = false

func _unhandled_key_input(event: InputEvent) -> void:
	super._unhandled_key_input(event)
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_SPACE:
		if automatic:
			dragging = false
			clock = 0.0
		elif release_age < 0.0 and not offset.is_zero_approx():
			release_age = 0.0
			released_from = offset
