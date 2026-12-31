extends SubViewport

# One orthographic pass for the masks of all the hands. The card and the
# drifting banks remain 2D, so mist can pass both behind and in front of a hand.
const CEL := preload("res://preview/guilty/hand.gdshader")
const MODEL := "res://preview/guilty/hand.glb"
# Indices of the front pair used for the cast shadows inside the portrait.
const LEADING_LEFT := 5
const LEADING_RIGHT := 6

# Side, entrance, duration, starting / finishing height, scale, distance from
# the edge, visibility and resting wrist angle. Time is in seconds.
const REACHES := [
  [-1, .22, 5.2, 104.,-200., .32,   8., .57,  9.],
  [ 1, .06, 4.0,  94.,-209., .27,   9., .50, 21.],
  [ 1,1.08, 4.75,178.,-165., .36,  12., .69,  9.],
  [-1,2.29, 5.8, 230., -88., .33,  11., .54, 15.],
  [ 1,3.15, 5.3, 249., -76., .30,  12., .58, 23.],
  [-1, .64, 6.2, 170.,-131., .46,  -4., 1.0,  4.],
  [ 1,1.80, 6.5, 199.,-107., .51,  -5., .98, -5.],
  [-1,3.42, 5.7, 238., -19., .48,  -6., .95, -3.],
  [ 1,4.47, 5.2, 255.,  20., .45,  -5., .96,  6.],
]
var roots := PackedVector4Array()
var actors: Array[MeshInstance3D] = []

func setup() -> void:
  size = Vector2i(1200,1280)
  own_world_3d = true
  transparent_bg = true
  gui_disable_input = true
  msaa_3d = Viewport.MSAA_2X
  render_target_update_mode = UPDATE_ALWAYS
  var eye := Camera3D.new()
  eye.projection = Camera3D.PROJECTION_ORTHOGONAL
  eye.size = 6.4
  eye.position.z = 22.
  add_child(eye)
  # Load the Blender export directly, including its morph targets, so F6
  # and a fresh command-line preview don't require an editor import first.
  var doc := GLTFDocument.new()
  var state := GLTFState.new()
  if doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state) != OK:
    push_error("Cannot load the Guilty study mesh")
    return
  var root := doc.generate_scene(state)
  var source: MeshInstance3D = root if root is MeshInstance3D else root.find_children("*","MeshInstance3D",true,false)[0]
  var mesh: Mesh = source.mesh
  root.free()
  roots.resize(REACHES.size())
  for i in REACHES.size():
    var actor := MeshInstance3D.new()
    actor.mesh = mesh
    actor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var ink := ShaderMaterial.new()
    ink.shader = CEL
    actor.material_override = ink
    add_child(actor)
    actors.append(actor)

func set_painted(painted: bool) -> void:
  for actor in actors:
    actor.material_override.set_shader_parameter("painted", painted)

# Each hand plants twice as it climbs. Only flex the last joints while
# pulling against the edge. The wrist follows the fingertips, then releases.
func _close(t: float, start: float) -> float:
  return smoothstep(start,start+.067,t)*(1.-smoothstep(start+.118,start+.204,t))

func pose(seconds: float, nestled := 0.) -> void:
  for i in actors.size():
    var actor := actors[i]
    var line: Array = REACHES[i]
    var side: float = line[0]
    var t := clampf((seconds-line[1])/line[2],0.,1.)
    actor.visible = t>0. and t<1.
    if not actor.visible:
      roots[i] = Vector4.ZERO
      continue
    var beat := t + .023*sin(i*1.85)
    var pull := _close(beat,.224)+_close(beat,.604)
    var force := .69+.10*sin(i*1.42)
    for finger in 4:
      var delay := float(finger)*.011
      var curl := _close(beat-delay,.21)+_close(beat-delay,.59)
      actor.set_blend_shape_value(finger,.06 + force*curl)

    var rise := .37*smoothstep(.0,.23,beat)+.32*smoothstep(.40,.62,beat)
    rise += .19*smoothstep(.77,1.,beat)
    var follow := smoothstep(.235,.34,beat) + smoothstep(.615,.72,beat)
    var y := lerpf(line[3],line[4],rise+.06*follow) + 1.7*sin(i+7.*t)
    var contact := smoothstep(.11,.236,beat)*(1.-smoothstep(.35,.455,beat))
    contact += smoothstep(.49,.616,beat)*(1.-smoothstep(.73,.835,beat))
    var outer := float(line[6])
    var x := 141.+outer+3.5*sin(8.*t+1.7*i)-8.*contact-9.*nestled
    # Keep the open fingertips on the rail alongside the description.
    x = lerpf(x,maxf(x,138.),smoothstep(26.,82.,y))
    var roll := .56*float(line[8])+3.*sin(t*TAU*2.)-4.8*pull
    var yaw := -11.+5.*sin(6.*t+i*1.71)-7.*pull
    var axes := Basis(Vector3.BACK,deg_to_rad(roll))*Basis(Vector3.UP,deg_to_rad(yaw))
    var scale_factor := .81*float(line[5])*(.93+.07*sin(PI*t))
    axes = axes.scaled(Vector3(-side,1.,1.)*scale_factor)
    actor.transform = Transform3D(axes,Vector3(side*x*.01,-y*.01,float(i)*.24))
    var present := smoothstep(.0,.24,t)*(1.-smoothstep(.68,.99,t))
    var strength := present*float(line[7])
    actor.material_override.set_shader_parameter("weight_in_mist",strength)
    var wrist := actor.transform * Vector3(-.80,-.26,-.15)
    roots[i] = Vector4(wrist.x*100.,-wrist.y*100.,87.*scale_factor,strength)
