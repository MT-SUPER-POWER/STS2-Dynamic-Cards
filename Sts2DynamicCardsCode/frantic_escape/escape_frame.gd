extends "res://Sts2DynamicCardsCode/frantic_escape/sand.gd"

const Burrow := preload("burrow.gd")
const FOOT := Vector2(0, 207)
var show_frame := true
var burrow: Burrow
var anchor := Vector2.ZERO
var slot := 0.5
var pulling := false
var hole_age := DURATION
var burst_age := DURATION
var launch := Transform2D.IDENTITY
var lift := 0.0
var pressure := -1.0

func configure(surface: TextureRect, portrait: TextureRect) -> void:
  bind(portrait.get_node("%EnergyIcon") if show_frame else null, surface != null)
  if surface:
    surface.texture = artwork
    surface.material = wind
  if show_frame:
    # Only the floor is behind the game's frame. Its foreground belongs
    # to this overlay and never replaces a card or takes mouse events.
    burrow = Burrow.new()
    burrow.show_behind_parent = true
    burrow.hide()
    portrait.get_node("%Frame").add_child(burrow)
    burrow.bind(worm, self)
    burrow.foreground.hide()

func detach() -> void:
  for extra in [burrow, socket]:
    if is_instance_valid(extra):
      extra.hide()
      extra.queue_free()

func begin_drag() -> void:
  pulling = true
  hole_age = DURATION
  burst_age = DURATION
  slot = (get_global_transform_with_canvas() * FOOT).x / get_viewport_rect().size.x

func release(accepted: bool) -> void:
  pulling = false
  hole_age = 0.0 if accepted else DURATION

func played() -> void:
  # Resolve at the play view, which may differ from the original holder.
  launch = get_global_transform_with_canvas()
  burst_age = 0.0

func update(time: float, delta: float, count: int) -> void:
  var canvas := get_global_transform_with_canvas()
  if is_zero_approx(canvas.determinant()):
    return
  var target := clampf((4 - count) / 3.0, 0, 1)
  if pressure < 0:
    pressure = target
  elif burst_age >= 0.31:
    pressure = move_toward(pressure, target, delta * 1.5)
  burst_age = minf(DURATION, burst_age + delta)
  hole_age = minf(DURATION, hole_age + delta)
  if pulling or lift > 0:
    var viewport := get_viewport_rect().size
    anchor = Vector2(slot * viewport.x, viewport.y - 28)
    var edge := canvas * FOOT - anchor
    if pulling:
      lift = clampf(-edge.y / 130.0, 0, 1)
    elif hole_age >= 0.22:
      lift = move_toward(lift, 0.0, 5.0 * delta)
    if burrow:
      # Keep the hole horizontal through the holder's rotation, zoom
      # and reparenting. Coordinates below are in viewport space.
      var parent := burrow.get_parent() as CanvasItem
      var host := parent.get_global_transform_with_canvas()
      if not is_zero_approx(host.determinant()):
        burrow.transform = host.affine_inverse() * Transform2D(0.0, anchor)
        burrow.pose(time, lift, hole_age, edge, true)
  # The play tween carries the card upwards for the first 0.25 s in
  # v0.115.0. Follow the boot until then. Freeze the entire spray in
  # viewport space as the card spins and shrinks on its way to discard.
  var spray := Transform2D.IDENTITY
  if burst_age <= 0.25:
    launch = canvas
  elif burst_age < DURATION:
    spray = canvas.affine_inverse() * launch
  pose(time, pressure, lift, burst_age, spray)
