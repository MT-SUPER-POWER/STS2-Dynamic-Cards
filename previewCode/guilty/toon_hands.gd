extends SubViewport

# Sculpted 3D white-mesh hands (hand.glb) rendered through a true 2D comic
# cel-shaded + inverted-hull ink-outline shader at exact 1:1 alignment with
# the card overlay (500 x 620 px, camera size 6.2 -> 1 world unit = 100 px).

const TOON_SHADER := preload("res://preview/guilty/toon_hand.gdshader")
const OUTLINE_SHADER := preload("res://preview/guilty/toon_hand_outline.gdshader")
const MODEL_PATH := "res://preview/guilty/hand.glb"

# [side, pos_x_px, pos_y_px, roll_deg, yaw_deg, pitch_deg, scale, min_remaining_to_show, phase]
# Wrist stays tucked at the outer bezel edge so forearms exit into the wrap mist
# instead of poking back across the dark text box.
const HAND_SLOTS := [
  [-1.0, -148.0,  22.0,  -4.0, -20.0,  6.0, 0.50, 1, 0.0],  # Mid-left: persists & releases at 1 fight
  [ 1.0,  148.0,  -8.0,   4.0, -18.0,  6.0, 0.48, 2, 1.8],  # Mid-right: right beside portrait/badge
  [-1.0, -144.0, 128.0,   6.0, -24.0, 10.0, 0.44, 3, 3.2],  # Lower-left: sleek lower-side grasp
  [ 1.0,  144.0, 120.0,  -6.0, -22.0,  8.0, 0.44, 4, 4.7],  # Lower-right: sleek lower-side grasp
]

static var _shared_mesh: Mesh

var _actors: Array[MeshInstance3D] = []
var _fill_mats: Array[ShaderMaterial] = []
var _outline_mats: Array[ShaderMaterial] = []

static func load_hand_mesh() -> Mesh:
  if _shared_mesh != null:
    return _shared_mesh
  var doc := GLTFDocument.new()
  var state := GLTFState.new()
  var bytes := FileAccess.get_file_as_bytes(MODEL_PATH)
  if doc.append_from_buffer(bytes, "", state) != OK:
    push_error("Cannot load Guilty hand.glb")
    return null
  var scene_root := doc.generate_scene(state)
  var found := scene_root.find_children("*", "MeshInstance3D", true, false)
  var src: MeshInstance3D = scene_root if scene_root is MeshInstance3D else found[0]
  _shared_mesh = src.mesh
  scene_root.free()
  return _shared_mesh

func setup() -> void:
  size = Vector2i(500, 620)
  own_world_3d = true
  transparent_bg = true
  gui_disable_input = true
  msaa_3d = Viewport.MSAA_4X
  render_target_update_mode = UPDATE_DISABLED

  var cam := Camera3D.new()
  cam.projection = Camera3D.PROJECTION_ORTHOGONAL
  cam.size = 6.2 # 620 px / 100
  cam.position = Vector3(0.0, 0.0, 12.0)
  add_child(cam)

  var mesh := load_hand_mesh()
  if mesh == null:
    return

  for i in HAND_SLOTS.size():
    var slot: Array = HAND_SLOTS[i]
    var actor := MeshInstance3D.new()
    actor.mesh = mesh
    actor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

    var fill := ShaderMaterial.new()
    fill.shader = TOON_SHADER
    fill.set_shader_parameter("hand_side", float(slot[0]))

    var outline := ShaderMaterial.new()
    outline.shader = OUTLINE_SHADER
    fill.next_pass = outline

    actor.material_override = fill
    add_child(actor)
    _actors.append(actor)
    _fill_mats.append(fill)
    _outline_mats.append(outline)

func pose(clock: float, freedom: float, nestled: float) -> void:
  var remaining := 5.0 - 4.0 * freedom
  var a := fposmod(clock, 10.0) / 10.0 * TAU
  for i in _actors.size():
    var actor := _actors[i]
    var slot: Array = HAND_SLOTS[i]
    var side: float = slot[0]
    var min_rem: float = float(slot[7])
    var phase: float = float(slot[8])

    # Hand 0 persists to remaining = 1; others peel off cleanly one per combat.
    var present := 1.0 if i == 0 else smoothstep(min_rem - 0.85, min_rem - 0.05, remaining)
    actor.visible = present > 0.05
    if not actor.visible:
      continue

    var breathe := sin(a * 2.0 + phase)
    var tug := (0.5 + 0.5 * sin(a * 1.0 + phase * 0.7)) * (1.0 - freedom)

    # Blend-shape articulation: tight downward grasp at 5 fights -> gracefully open hand at 1 fight.
    var base_curl := lerpf(0.76, 0.0, freedom) + 0.14 * tug
    for f in actor.mesh.get_blend_shape_count():
      var stagger := float(f) * 0.055 * sin(a * 2.0 + phase + float(f) * 0.4)
      actor.set_blend_shape_value(f, clampf(base_curl + stagger, 0.0, 1.0))

    # Slide slightly outward & down as a hand releases between fights; pull in slightly when nestled.
    var retreat := 1.0 - present
    var release_tilt := freedom if i == 0 else 0.0
    var x_px: float = float(slot[1]) + retreat * 26.0 * side - nestled * 7.0 * side + release_tilt * 4.0
    var y_px: float = float(slot[2]) + retreat * 24.0 + 4.5 * tug + 2.2 * breathe - release_tilt * 8.0

    var roll: float = float(slot[3]) + (4.2 * tug + 1.8 * breathe) * side - release_tilt * 16.0
    var yaw: float = float(slot[4]) + 4.0 * sin(a + phase) - release_tilt * 18.0
    var pitch: float = float(slot[5]) + 3.0 * breathe
    var s: float = float(slot[6]) * (1.0 - 0.05 * nestled) * lerpf(0.88, 1.0, present)

    var basis := Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch))
    basis = basis.scaled(Vector3(-side, 1.0, 1.0) * s)
    # Godot Y is up in 3D, card-local Y is down -> negate Y when converting px to world units.
    actor.transform = Transform3D(basis, Vector3(x_px * 0.01, -y_px * 0.01, float(i) * 0.4))

    var wrist_cut := lerpf(0.24, 0.30, freedom) + retreat * 0.14
    var out_w := lerpf(0.025, 0.019, freedom) / maxf(0.35, s) * 0.48
    _fill_mats[i].set_shader_parameter("freedom", freedom)
    _fill_mats[i].set_shader_parameter("wrist_cut", wrist_cut)
    _outline_mats[i].set_shader_parameter("freedom", freedom)
    _outline_mats[i].set_shader_parameter("wrist_cut", wrist_cut)
    _outline_mats[i].set_shader_parameter("outline_width", out_w)
