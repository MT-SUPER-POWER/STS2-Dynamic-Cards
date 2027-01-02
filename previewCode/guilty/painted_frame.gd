extends "res://Sts2DynamicCardsCode/guilty/guilty_frame.gd"

const Weave := preload("res://preview/guilty/weave.gdshader")
const HandInk := preload("res://preview/guilty/hand_ink.gdshader")
const ReachingHands := preload("res://previewCode/guilty/reaching_hands.gd")
var classic := false:
  set(value):
    if value==classic: return
    classic = value
    if spectral: (spectral as ReachingHands).flowing = not classic
    if frame_mat: _apply_style()

func _create_hands() -> SpectralHands:
  var model := ReachingHands.new()
  model.flowing = not classic
  return model

func _build_frame() -> void:
  super._build_frame()
  _apply_style()

# Keep the clock and rig when comparing the two approaches.
# The lower hands use the same left and right materials as the side grips.
func _apply_style() -> void:
  frame_mat.shader = GuiltyFrameShader if classic else Weave
  for i in 2:
    var skin := spectral.actors[i].get_node("mesh_Hand_L") as MeshInstance3D
    var brush := skin.material_override as ShaderMaterial
    brush.shader = SpectralHands.PAINT if classic else HandInk
    brush.set_shader_parameter("side",1. if i==0 else -1.)
    brush.set_shader_parameter("painted",spectral.painted)

func pose(clock: float, nestled: float, left: CanvasItem = null, right: CanvasItem = null, fog_only := false) -> void:
  super.pose(clock,nestled,left,right,fog_only)
  if classic or not frame_sheet or not frame_sheet.visible: return
  var grip := fposmod(clock*HAND_RATE,LOOP)/LOOP
  frame_mat.set_shader_parameter("grip_cycle",grip)
  frame_mat.set_shader_parameter("show_light",not fog_only)
  if not spectral.painted or not toon_hand_rect.visible: return
  # A loaded hand catches the light. Fade both the wrist and the hand at
  # the same rate, without shifting the planted pads or stopping the slip.
  var opacity: Vector4 = toon_comp_mat.get_shader_parameter("opacity")
  for i in 4:
    var turn := .5+.5*cos(grip*TAU+SpectralHands.PHASE[i])
    var pressure := maxf(.8*spectral.wakes[i].y,turn)
    var accent := lerpf(.71 if i<2 else .47,1.,pressure)
    if i==3: accent *= 1.-.37*smoothstep(.05,.35,freedom)
    opacity[i] *= lerpf(accent,1.,smoothstep(.72,1.,freedom))
  toon_comp_mat.set_shader_parameter("opacity",opacity)
  frame_mat.set_shader_parameter("hand_opacity",opacity)
