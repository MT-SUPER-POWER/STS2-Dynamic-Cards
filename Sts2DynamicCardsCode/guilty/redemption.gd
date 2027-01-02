extends Node2D

# The map copy follows the native 0.50 s presentation / 0.40 s sweep.
# Continue the light on the display layer after the paper is gone.
const START := .50
const GONE := .90
const END := 2.5
const IDLE_MOTES := 40
const SKY := Rect2(-214, -308, 428, 494)
const Dawn := preload("res://Sts2DynamicCards/guilty/dawn.gdshader")
const Dissolve := preload("res://Sts2DynamicCards/guilty/dissolve.gdshader")
const Afterglow := preload("res://Sts2DynamicCards/guilty/afterglow.gdshader")
const Motes := preload("res://Sts2DynamicCards/guilty/motes.gdshader")

var dissolve := ShaderMaterial.new()
var dawn := ShaderMaterial.new()
var light := ColorRect.new()
var glow := ShaderMaterial.new()
var sparks := ShaderMaterial.new()
var hand := ColorRect.new()
var dust := MultiMeshInstance2D.new()
var _card: Control
var _portrait: CanvasGroup
var _original: Material
var _grouped := false

func bind(card: Control, art: Texture2D) -> void:
  _card = card
  _portrait = card.get_node("%PortraitCanvasGroup") as CanvasGroup
  dissolve.shader = Dissolve
  dissolve.set_shader_parameter("smoke", load("res://images/vfx/noise_cloud_seamless.png"))
  dawn.shader = Dawn
  dawn.set_shader_parameter("field", Vector4(SKY.position.x, SKY.position.y, SKY.size.x, SKY.size.y))
  light.position = SKY.position
  light.size = SKY.size
  light.mouse_filter = Control.MOUSE_FILTER_IGNORE
  light.material = dawn
  add_child(light)
  glow.shader = Afterglow
  glow.set_shader_parameter("painting", art)
  hand.position = Vector2(-208,-328)
  hand.size = Vector2(416,430)
  hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
  hand.material = glow
  add_child(hand)

  var mesh := MultiMesh.new()
  mesh.transform_format = MultiMesh.TRANSFORM_2D
  var quad := QuadMesh.new()
  quad.size = Vector2(2,2)
  mesh.mesh = quad
  mesh.instance_count = 262
  mesh.custom_aabb = AABB(Vector3(-250,-480,-1), Vector3(500,760,2))
  for i in mesh.instance_count:
    mesh.set_instance_transform_2d(i,Transform2D.IDENTITY)
  dust.multimesh = mesh
  sparks.shader = Motes
  dust.material = sparks
  add_child(dust)

func release_card() -> void:
  if is_instance_valid(_card):
    _group(false)
  _card = null
  _portrait = null
  _original = null

# An empty Control can temporarily composite its own descendants like a
# CanvasGroup. No screenshots, cloned cards or changes to individual labels.
func _group(active: bool) -> void:
  if active == _grouped: return
  _grouped = active
  if active:
    _original = _card.material
    _card.material = dissolve
  elif _card.material == dissolve:
    _card.material = _original
  # A revealed, unblurred portrait can draw into the outer group.
  if is_instance_valid(_portrait):
    var inner := RenderingServer.CANVAS_GROUP_MODE_DISABLED if active else RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT
    RenderingServer.canvas_item_set_canvas_group_mode(_portrait.get_canvas_item(),inner,
        _portrait.clear_margin,true,_portrait.fit_margin,_portrait.use_mipmaps)
  var mode := RenderingServer.CANVAS_GROUP_MODE_TRANSPARENT if active else RenderingServer.CANVAS_GROUP_MODE_DISABLED
  RenderingServer.canvas_item_set_canvas_group_mode(_card.get_canvas_item(),mode,5.,true,2.)
  # Cancelling mid-sweep skips the usual hide/show. Clear the rectangle
  # generated for the empty group before restoring the normal card.
  if not active: _card.queue_redraw()

func pose(seconds: float, phase: float, strength: float, release: float, left: Vector4, right: Vector4) -> void:
  if is_instance_valid(_card):
    if get_parent() == _card.get_parent():
      transform = _card.get_transform()
      z_index = _card.z_index
    _group(seconds >= START and seconds < GONE)
    if _grouped:
      dissolve.set_shader_parameter("sweep",clampf(inverse_lerp(START,GONE,seconds),0.,1.))
  visible = strength > .001 and seconds < END
  if not visible: return
  light.visible = seconds < .82
  if light.visible:
    dawn.set_shader_parameter("cycle", phase)
    dawn.set_shader_parameter("strength", strength * (1.-smoothstep(.54,.82,seconds)))
    dawn.set_shader_parameter("release", release)
    dawn.set_shader_parameter("left_card", left)
    dawn.set_shader_parameter("right_card", right)
  hand.visible = seconds >= .46 and seconds < 1.6
  if hand.visible: glow.set_shader_parameter("seconds",seconds)
  dust.multimesh.visible_instance_count = IDLE_MOTES if seconds < 0. else -1
  sparks.set_shader_parameter("cycle",phase)
  sparks.set_shader_parameter("strength",strength)
  sparks.set_shader_parameter("seconds",seconds)
  sparks.set_shader_parameter("left_card",left)
  sparks.set_shader_parameter("right_card",right)

func _exit_tree() -> void:
  if is_instance_valid(_card): _group(false)
