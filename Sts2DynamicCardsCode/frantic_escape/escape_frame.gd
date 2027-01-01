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
var displayed_cost := 1
var _cost_label: Label

func configure(surface: TextureRect, portrait: TextureRect) -> void:
  _cost_label = portrait.get_node_or_null("%EnergyLabel") as Label
  bind(portrait.get_node("%EnergyIcon") if show_frame else null, surface != null)
  if surface:
    surface.texture = artwork
    surface.material = wind
  if show_frame:
    # The far jaw, sand and rear pair sit behind the game's frame.
    # The foreground remains owned by our overlay.
    burrow = Burrow.new()
    burrow.show_behind_parent = true
    burrow.hide()
    portrait.get_node("%Frame").add_child(burrow)
    burrow.bind(worm, self)
    burrow.foreground.hide()
    visibility_changed.connect(sync_extras)
    sync_extras()

# The distant dust, cost and pit are siblings of the overlay. Hiding
# the overlay alone must not leave them on a pooled or concealed card.
func sync_extras() -> void:
  var shown := is_visible_in_tree()
  if is_instance_valid(background_wind):
    background_wind.visible = shown
  if is_instance_valid(socket):
    socket.visible = shown
  if is_instance_valid(burrow) and is_instance_valid(burrow.foreground):
    burrow.visible = shown and burrow.foreground.visible

func detach() -> void:
  if visibility_changed.is_connected(sync_extras):
    visibility_changed.disconnect(sync_extras)
  for extra in [burrow, socket, background_wind]:
    if is_instance_valid(extra):
      extra.hide()
      extra.queue_free()

# v0.115.0 NCard.UpdateEnergyCostVisuals has resolved global and local
# modifiers already. Never invoke those game hooks a second time here.
func sample_cost() -> void:
  var text := _cost_label.text if is_instance_valid(_cost_label) else ""
  var amount := text.to_int() if text.is_valid_int() else -1
  displayed_cost = amount if amount >= 0 else 1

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
  var drift := 0.
  if pulling or lift > 0 or (burrow and burrow.visible):
    var viewport := get_viewport_rect().size
    anchor = Vector2(slot * viewport.x, viewport.y - Burrow.FLOOR_MARGIN)
    var edge := canvas * FOOT - anchor
    if pulling:
      lift = clampf(-edge.y / 130.0, 0, 1)
    elif hole_age >= 0.22:
      lift = move_toward(lift, 0.0, 5.0 * delta)
    drift = clampf(edge.x/145.,-1.,1.) * lift
    if burrow:
      # Keep the hole horizontal through the holder's rotation, zoom
      # and reparenting. Coordinates below are in viewport space.
      var parent := burrow.get_parent() as CanvasItem
      var host := parent.get_global_transform_with_canvas()
      if not is_zero_approx(host.determinant()):
        burrow.transform = host.affine_inverse() * Transform2D(0.0, anchor)
        burrow.pose(time, lift, hole_age, edge, true, canvas.x)
  # The play tween carries the card upwards for the first 0.25 s in
  # v0.115.0. Follow the boot until then. Freeze the entire spray in
  # viewport space as the card spins and shrinks on its way to discard.
  var spray := Transform2D.IDENTITY
  if burst_age <= 0.25:
    launch = canvas
  elif burst_age < DURATION:
    spray = canvas.affine_inverse() * launch
  pose(time, pressure, lift, burst_age, spray, drift, displayed_cost)
