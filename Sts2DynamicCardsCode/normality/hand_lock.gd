extends MeshInstance2D

const SEAL := preload("res://Sts2DynamicCards/normality/normality_seal.gdshader")
const Cast := preload("cast.gd")
const Corners := preload("corners.gd")
const DEFAULT_TAUT := true
const CATCH := 0.16
const DROP := 0.54
const BREAK := 0.42
const RESET := 0.22
enum Motion { CATCHING, RETURNING, FALLING, SHATTERING }

static var _mesh: ArrayMesh
static var _links: Texture2D
static var _lock: Texture2D
var clasp := ShaderMaterial.new()
var motion := Motion.CATCHING
var elapsed := 0.0
var progress := Vector3.ZERO
var cast: Cast
var corners: Corners
var taut := DEFAULT_TAUT
var soulbound := false

func _ready() -> void:
  if not _mesh:
    _mesh = _build()
    _links = load("res://images/vfx/ui/card/afflictions/bound/ui_card_bound_main.png")
    _lock = load("res://images/packed/timeline/epoch_slot_locked.png")
  mesh = _mesh
  texture = _lock
  clasp.shader = SEAL
  clasp.set_shader_parameter("seal_art", _links)
  # Give each shattering lock its own spin without consuming a random draw.
  clasp.set_shader_parameter("spin_seed", float(get_instance_id() % 23) * .273)
  material = clasp
  set_process(false)

# Delay is the arrival time at this latch. Each link of the relay starts
# on the previous card, not at the original curse.
func catch_hand(show_frame: bool, show_art: bool, delay := 0.0, bound := false,
    source: Node2D = null, flight := .16, tensioned := DEFAULT_TAUT) -> void:
  taut = tensioned
  clasp.set_shader_parameter("taut", taut)
  clasp.set_shader_parameter("rim", show_frame)
  clasp.set_shader_parameter("art", show_art)
  clasp.set_shader_parameter("companion", true)
  if show_frame:
    corners = Corners.new(taut, not show_art)
    corners.show_behind_parent = true
    add_child(corners)
    corners.protect_text(get_parent())
    if source:
      cast = Cast.new(source, flight, show_art, _links)
      add_child(cast)
  set_soulbound(bound)
  elapsed = -delay
  motion = Motion.CATCHING
  set_process(true)
  _process(0.0)

func set_soulbound(bound: bool) -> void:
  soulbound = bound
  clasp.set_shader_parameter("soulbound", bound)
  if corners:
    corners.visible = not bound

func pose(time: float, amount: Vector3, flash: float) -> void:
  progress = amount
  clasp.set_shader_parameter("phase", time)
  clasp.set_shader_parameter("catch_amount", progress)
  clasp.set_shader_parameter("flash", flash)

func release(shatter: bool, reset := false) -> void:
  _finish_cast()
  motion = Motion.RETURNING if reset else (Motion.SHATTERING if shatter else Motion.FALLING)
  if corners and not reset:
    corners.strands.hide()
  elapsed = 0.0
  clasp.set_shader_parameter("shatter", shatter and not reset)
  set_process(true)
  _process(0.0)

func _finish_cast() -> void:
  if cast:
    cast.hide()
    cast.queue_free()
    cast = null

func _process(delta: float) -> void:
  elapsed += delta
  if motion == Motion.CATCHING:
    elapsed = minf(elapsed, .50)
    if cast and not cast.pose(self, elapsed):
      _finish_cast()
    var a := smoothstep(0.0, .125, elapsed)
    var b := smoothstep(.016, .145, elapsed)
    var snap := smoothstep(.045, CATCH, elapsed)
    var flash := 1.0 - smoothstep(0.0, .12, absf(elapsed - CATCH))
    pose(elapsed, Vector3(a, b, snap), flash)
    var recoil := sin(maxf(0.,elapsed - CATCH) * 62.) * flash
    var drive := Corners.travel(clampf(elapsed,0.,CATCH), progress, recoil)
    if taut:
      clasp.set_shader_parameter("drive", drive)
    if corners:
      corners.set_strength(a)
      corners.pose(elapsed, progress, flash, drive, recoil)
    if elapsed >= 0.50:
      set_process(false)
    return
  var duration := RESET if motion == Motion.RETURNING else (BREAK if motion == Motion.SHATTERING else DROP)
  if elapsed >= duration:
    hide()
    queue_free()
    return
  if motion == Motion.RETURNING:
    var fade := 1.0 - smoothstep(0.0, RESET, elapsed)
    if corners:
      corners.set_strength(progress.x * fade)
    clasp.set_shader_parameter("catch_amount", progress * fade)
    clasp.set_shader_parameter("flash", 0.0)
  else:
    if corners:
      corners.set_strength(progress.x * (1.0 - smoothstep(0.0, .16, elapsed)))
    clasp.set_shader_parameter("release_time", elapsed)
    clasp.set_shader_parameter("flash", 1.0 - smoothstep(0.0, 0.10, elapsed))

# One shared mesh per process. Each pair of links has a pivot so the chains
# can fold at the joints or split into separate spinning pieces. The lock is
# two halves sharing a jagged seam. CUSTOM0 = strand, index, count, side.
static func _build() -> ArrayMesh:
  var vertices := PackedVector2Array()
  var corners := PackedVector2Array()
  var pieces := PackedFloat32Array()
  var indices := PackedInt32Array()
  for strand in 6:
    # Each side has two pairs above the portrait and four below it.
    var count: int = [8, 8, 6, 6, 2, 16][strand]
    for index in count:
      var start := vertices.size()
      for corner in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
        vertices.append(corner * 150.0)
        corners.append(corner)
        pieces.append_array(PackedFloat32Array([strand, index, count, -1 if index * 2 < count else 1]))
      indices.append_array(PackedInt32Array([start,start+1,start+2,start,start+2,start+3]))
  var data := []
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX] = vertices
  data[Mesh.ARRAY_TEX_UV] = corners
  data[Mesh.ARRAY_CUSTOM0] = pieces
  data[Mesh.ARRAY_INDEX] = indices
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {},
    Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  return result
