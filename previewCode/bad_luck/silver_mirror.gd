extends Node2D

const Guides := preload("res://previewCode/bad_luck/print_guides.gd")
const Silvering := preload("res://previewCode/bad_luck/silvering.gd")
const PortraitCracks := preload("res://previewCode/bad_luck/portrait_cracks.gd")
const CleanPrint := preload("res://preview/bad_luck/reflection.gdshader")
const Silver := preload("res://preview/bad_luck/silver.gdshader")
const Foreground := preload("res://preview/bad_luck/foreground.gdshader")
const Ribbon := preload("res://preview/bad_luck/ribbon.gdshader")
const Faults := preload("res://previewCode/bad_luck/fractures.gd")
const GlassMesh := preload("res://previewCode/bad_luck/glass_mesh.gd")
const Falling := preload("res://preview/bad_luck/fall.gdshader")
const Fringe := preload("res://preview/bad_luck/fringe.gdshader")
const LooseGlass := preload("res://previewCode/bad_luck/loose_glass.gd")
const LooseSurface := preload("res://preview/bad_luck/loose_glass.gdshader")
const CONTACT := .25
const SPREAD := CONTACT + PortraitCracks.DURATION
const GONE := 1.10
const SHEET := Vector2i(336, 428)
const SCALE := 3
var sheet: SubViewport
var front := Sprite2D.new()
var surface := ShaderMaterial.new()
var ribbon := ShaderMaterial.new()
var faults := Faults.new()
var stage := SubViewport.new()
var falling := Sprite2D.new()
var glass := ShaderMaterial.new()
var hand: ColorRect
var fingers := ShaderMaterial.new()
var original: Array[CanvasItem] = []
var chips: Array[MeshInstance2D] = []
var show_chips := true

func _viewport(parent: Node, dimensions: Vector2i) -> SubViewport:
  var view := SubViewport.new()
  view.size = dimensions
  view.disable_3d = true
  view.transparent_bg = true
  view.render_target_update_mode = SubViewport.UPDATE_ONCE
  parent.add_child(view)
  return view

func _rect(parent: Node, dimensions: Vector2, material: ShaderMaterial) -> ColorRect:
  var rect := ColorRect.new()
  rect.size = dimensions
  rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
  rect.material = material
  parent.add_child(rect)
  return rect

func bind(card: Control) -> void:
  for path in ["CardContainer/Shadow", "%PortraitCanvasGroup", "%Frame", "%PortraitBorder",
      "%TitleBanner", "%TitleLabel", "%DescriptionLabel", "%TypePlaque"]:
    original.append(card.get_node(path))

  sheet = _viewport(self, SHEET * SCALE)
  sheet.msaa_2d = Viewport.MSAA_2X
  var art := load("res://images/packed/card_portraits/curse/bad_luck.png") as Texture2D
  var room := load("res://images/rooms/glory/glory_00.png") as Texture2D
  var background := _viewport(sheet, art.get_size())
  var mask := _viewport(background, art.get_size())
  mask.add_child(Guides.new())
  var restore := ShaderMaterial.new()
  restore.shader = CleanPrint
  restore.set_shader_parameter("painting", art)
  restore.set_shader_parameter("guides", mask.get_texture())
  _rect(background, art.get_size(), restore)
  background.add_child(Silvering.new())

  var print_face := Control.new()
  print_face.position = Vector2(sheet.size) * .5
  print_face.scale = Vector2.ONE * SCALE
  print_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
  sheet.add_child(print_face)
  surface.shader = Silver
  fingers.shader = Foreground
  for material in [surface, fingers]:
    material.set_shader_parameter("painting", art)
    material.set_shader_parameter("guides", mask.get_texture())
  surface.set_shader_parameter("portrait", background.get_texture())
  surface.set_shader_parameter("paths", PortraitCracks.new().build())
  surface.set_shader_parameter("duration", PortraitCracks.DURATION)
  surface.set_shader_parameter("room", room)
  _rect(print_face, Vector2(300, 422), surface).position = Vector2(-150, -211)
  # Render the existing inscription onto the same surface as the reflection.
  # The preview retains a single card and V restores its unmodified controls.
  for part in ["TitleBanner", "TitleLabel", "DescriptionLabel", "TypePlaque"]:
    var imprint := card.get_node("%" + part).duplicate(0) as Control
    imprint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    print_face.add_child(imprint)
    if part == "TitleBanner":
      ribbon.shader = Ribbon
      imprint.material = ribbon
    elif part == "TitleLabel":
      imprint.add_theme_color_override("font_outline_color", Color("251e42"))
      imprint.add_theme_constant_override("outline_size", 5)
    elif part == "TypePlaque":
      imprint.self_modulate = Color("cfdaed")
  faults.prepare()
  print_face.add_child(faults)
  var chips_mesh := LooseGlass.new().build()
  _add_chips(chips_mesh, room, true)
  front.texture = sheet.get_texture()
  front.scale = Vector2.ONE / SCALE
  add_child(front)
  _build_stage(room)
  hand = _rect(self, Vector2(250,190), fingers)
  hand.position = Vector2(-125,-168)
  _add_chips(chips_mesh, room, false)

# Both layers use one mesh. The solid card naturally hides passing shards
# behind it, including the gaps left when pieces of the mirror fall away.
func _add_chips(mesh: ArrayMesh, room: Texture2D, rear: bool) -> void:
  var layer := MeshInstance2D.new()
  layer.mesh = mesh
  var mat := ShaderMaterial.new()
  mat.shader = LooseSurface
  mat.set_shader_parameter("surface", sheet.get_texture())
  mat.set_shader_parameter("room", room)
  mat.set_shader_parameter("rear", rear)
  layer.material = mat
  chips.append(layer)
  add_child(layer)

func _build_stage(room: Texture2D) -> void:
  # Allocate the glass render target once during entry, then let Godot
  # suspend it until the physical pieces need to move.
  stage.size = Vector2i(1400, 1440)
  stage.transparent_bg = true
  stage.own_world_3d = true
  stage.msaa_3d = Viewport.MSAA_2X
  stage.render_target_update_mode = SubViewport.UPDATE_ONCE
  add_child(stage)
  var lens := Camera3D.new()
  lens.position.z = 770.
  lens.fov = rad_to_deg(2. * atan(stage.size.y * .25 / lens.position.z))
  lens.far = 1250.
  stage.add_child(lens)
  var shards := MeshInstance3D.new()
  shards.mesh = GlassMesh.new().build(faults)
  glass.shader = Falling
  glass.set_shader_parameter("face", sheet.get_texture())
  glass.set_shader_parameter("room", room)
  shards.material_override = glass
  shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  stage.add_child(shards)
  falling.texture = stage.get_texture()
  var fade := ShaderMaterial.new()
  fade.shader = Fringe
  falling.material = fade
  falling.scale = Vector2(.5, .5)
  falling.hide()
  add_child(falling)

func present(time: float, focus: float, look: Vector2, elapsed: float, active: bool,
    fall_clock := NAN, pile_path := Vector4.ZERO, split := .0, inertia := Vector2.ZERO) -> void:
  var touch_age := elapsed - CONTACT
  # The close-up runs continuously. In combat the cracks can finish while
  # the pieces remain still until the damage event releases the glass.
  var crack_age := elapsed - SPREAD
  var age := crack_age if is_nan(fall_clock) else fall_clock
  var carried := pile_path.z > .0
  visible = active and age < GONE
  for item in original:
    item.visible = not active
  # Both offscreen targets sleep once the glass has landed or fallen away.
  sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
  if not visible:
    stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
    hand.hide()
    falling.hide()
    for layer in chips:
      layer.hide()
    return
  # Zero velocity at the tap. The wrist eases back with a small, damped
  # overshoot instead of snapping to a fixed pose at the end of a tween.
  var reach := lerpf(.7*focus, 1., smoothstep(-CONTACT, .0, touch_age))
  var retreat := maxf(.0, touch_age-.016)
  reach *= exp(-12.*retreat)*(cos(9.*retreat)+4./3.*sin(9.*retreat))
  var motion := Vector4(time, reach, touch_age, focus)
  surface.set_shader_parameter("motion", motion)
  hand.visible = touch_age < .424
  fingers.set_shader_parameter("motion", motion)
  for layer in chips:
    layer.visible = show_chips and (carried or age < .99)
    if layer.visible:
      layer.material.set_shader_parameter("motion", motion)
      layer.material.set_shader_parameter("look", look)
      layer.material.set_shader_parameter("sheet_age", age)
      layer.material.set_shader_parameter("inertia", inertia)
      layer.material.set_shader_parameter("pile_path", pile_path)
      layer.material.set_shader_parameter("split", split)
  surface.set_shader_parameter("sheet_age", age)
  surface.set_shader_parameter("look", look)
  ribbon.set_shader_parameter("look", look)
  faults.present(crack_age, look)
  if age >= -.05:
    stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
  elif stage.render_target_update_mode != SubViewport.UPDATE_ONCE:
    stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
  # Both planes match until the first seam releases. Ease the 3D surface
  # over the flat one while their silhouettes still coincide.
  front.visible = age < .074
  falling.visible = age >= .0
  falling.self_modulate.a = 1. if carried else smoothstep(.0,.074,age)*(1.-smoothstep(.93,GONE,age))
  glass.set_shader_parameter("age", age)
  glass.set_shader_parameter("pile_path", pile_path)
  glass.set_shader_parameter("split", split)
