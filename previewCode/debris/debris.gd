extends "res://Sts2DynamicCardsCode/debris/debris_frame.gd"

# Stand-in for the game's exhaust viewport. Keep this out of the mod.
const DURATION := Flight.DURATION
var flight := -1.
var burning: Sprite2D
var capture: SubViewport

func play(direction: Vector2) -> void:
  if flight>=0.:
    return
  flight = 0.
  heading = direction.normalized()
  motion.holding = false
  if not show_art and not show_frame:
    return
  capture = SubViewport.new()
  capture.disable_3d = true
  capture.transparent_bg = true
  capture.gui_disable_input = true
  capture.size = Vector2i(768,960)
  capture.render_target_update_mode = SubViewport.UPDATE_ONCE
  add_child(capture)
  var origin := Node2D.new()
  origin.position = Vector2(capture.size)*.5
  origin.scale = Vector2.ONE*2.
  capture.add_child(origin)
  var body: Control = view.get_node("%CardContainer")
  RenderingServer.canvas_item_set_parent(body.get_canvas_item(),origin.get_canvas_item())
  burn = Flight.new()
  view.add_child(burn)
  burn.set_process(false)
  burn.setup(self,capture.get_texture(),Vector2(capture.size)*.5)
  burning = burn.sheet

func restore() -> void:
  flight = -1.
  if capture:
    var body: Control = view.get_node("%CardContainer")
    RenderingServer.canvas_item_set_parent(body.get_canvas_item(),body.get_parent().get_canvas_item())
    burn.free()
    burn = null
    burning = null
    capture.free()
    capture = null
    layers(show_art,show_frame)
  departed = false

func advance(dt: float, at: Vector2, previous: Vector2) -> void:
  if flight<0.:
    super.advance(dt,at,previous)
    return
  flight += dt
  if burn:
    burn.advance(dt)
