extends "res://previewCode/shared/single_card.gd"

const SlimedFrame := preload("res://previewCode/slimed/slimed_frame.gd")
const LIFT := 127.0
const SNAP_AT := 0.78
const CYCLE := 8.5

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
  frame.track(Vector2.ZERO, 0.0)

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
  var foot := card.get_transform().affine_inverse() * (origin + Vector2(0, 217) * card.scale)
  frame.track(offset / card.scale, delta)
  frame.pose(clock, foot, lift, release_age, snapped, effects)
  atmosphere.set_shader_parameter("lift", lift)
  return "松开断丝" if dragging and lift > SNAP_AT else "按住摇晃    轻拉回弹，拉高断丝"

func demo(t: float) -> void:
  # Hold and shake without playing, let it settle, then pull far enough to snap.
  var second := t >= 4.7
  var pull := Vector2(58, -LIFT) if second else Vector2(-21, -0.68 * LIFT)
  var start := 4.7 if second else 0.32
  var release := start + 1.79 if second else 3.62
  snapped = second and t >= release
  offset = pull * smoothstep(start, start + 0.82, t)
  if second:
    var bounce := sin(PI * smoothstep(0.78, 1.53, t - start))
    offset.y += 54.0 * bounce * bounce
  else:
    var swing := smoothstep(1.0, 1.37, t) * (1.0 - smoothstep(2.72, 3.13, t))
    offset += Vector2(100.0 * sin(6.35 * (t - 1.0)), 32.0 * sin(9.6 * (t - 1.0))) * swing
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
    var point := make_canvas_position_local(event.position)
    offset = (point - drag_origin).clamp(Vector2(-132, -LIFT), Vector2(132, 0))
    # At a drag limit, respond immediately when the pointer reverses.
    drag_origin = point - offset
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
      clock = 0.0
      reset_demo()
    elif release_age < 0.0 and not offset.is_zero_approx():
      release_age = 0.0
      released_from = offset
