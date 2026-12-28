extends "res://Sts2DynamicCardsCode/wither/wither_frame.gd"

const CLASP := preload("res://preview/wither/clasp.gdshader")
const Pressure := preload("res://previewCode/wither/pressure.gd")
const DRAW_TIME := .96

# One shared strip mesh, in paint order. UV and CUSTOM1 carry the three
# sets of original finger landmarks so a change of form can travel outwards.
enum Part { VEIN, CONTACT, SHADOW, WRIST, PALM, DIGIT, SPARK, CHIP, SHARD }
static var _clasp_mesh: ArrayMesh
var clasp := MeshInstance2D.new()
var pressure := Pressure.new()
var ink := ShaderMaterial.new()
var previous := 0

class Strips:
  var vertices := PackedVector2Array()
  var tex := PackedVector2Array()
  var parts := PackedFloat32Array()
  var variants := PackedFloat32Array()
  var indices := PackedInt32Array()

  # The first pair of every strip starts a new ribbon.
  func point(p: Vector2, kind: int, side: int, finger: int, row: int, edge: int,
      uv := Vector2.ZERO, extra := Vector4.ZERO) -> void:
    vertices.append(p)
    tex.append(uv)
    parts.append_array(PackedFloat32Array([kind, side, finger, row]))
    variants.append_array(PackedFloat32Array([extra.x, extra.y, extra.z, extra.w]))
    if row > 0 and edge == 1:
      var i := vertices.size() - 4
      indices.append_array(PackedInt32Array([i, i+1, i+2, i+1, i+3, i+2]))

  # Branches stay on the bevel. The longest splinters break the outside
  # silhouette, never the text box or the title banner.
  func branch(side: int, path: Array, width: float, threshold: float, hook := false) -> void:
    var count := path.size()
    # Two extra spans form a thin shaft and a wider joint before each bend.
    for row in (count-1)*3+1:
      var t := float(row)/(3*(count-1))
      var joint := mini(floori(row/3.0),count-2)
      var u := float(row-3*joint)/3.
      var center: Vector2 = path[joint].lerp(path[joint+1],u)
      var axis: Vector2 = path[joint+1] - path[joint]
      if u == 0. and joint > 0:
        axis += path[joint] - path[joint-1]
      var n := axis.normalized().orthogonal()
      var girth := 1.0 if row%3 == 0 else .66
      var radius := width * girth * smoothstep(.0,.16,t) * (1.-smoothstep(.51,1.,t))
      for e in 2:
        var offset := n * radius * (e*2.-1.)
        point(center, Part.VEIN, side, int(hook), row, e, Vector2(e*2.-1.,t),
          Vector4(offset.x,offset.y,threshold,girth))

  func bevel(side: int) -> void:
    # Broken ribs grow out of the two lower corners into a tapered spine.
    branch(side,[Vector2(145,27),Vector2(139,72),Vector2(145,94),Vector2(138,136),
      Vector2(148,165),Vector2(141,191),Vector2(130,204)],3.4,.12)
    branch(side,[Vector2(142,160),Vector2(152,187),Vector2(142,204),Vector2(115,208),
      Vector2(81,202),Vector2(63,209),Vector2(18,204)],3.6,.16)
    branch(side,[Vector2(142,131),Vector2(154,159),Vector2(153,181),
      Vector2(163,197),Vector2(159,211),Vector2(147,222)],7.6,.32,true)
    branch(side,[Vector2(154,193),Vector2(137,210),Vector2(118,210),
      Vector2(99,219),Vector2(82,218),Vector2(61,209)],8.4,.39,true)
    branch(side,[Vector2(141,194),Vector2(128,207),Vector2(123,223),
      Vector2(102,231)],6.1,.81,true)
    branch(side,[Vector2(146,-9),Vector2(139,-51),Vector2(147,-89),
      Vector2(142,-119),Vector2(150,-146),Vector2(145,-162)],3.1,.18)
    branch(side,[Vector2(142,-93),Vector2(148,-119),Vector2(157,-131),
      Vector2(160,-151)],5.5,.64,true)
    branch(side,[Vector2(144,-185),Vector2(135,-202),Vector2(119,-211),
      Vector2(98,-211),Vector2(71,-203)],5.7,.45,true)

  func hand_strips(side: int, kind: int, maps: Array[PackedVector2Array]) -> void:
    var digits := 1 if kind in [Part.WRIST, Part.PALM] else Grip.DIGIT_COUNT
    var rows := Grip.ROWS
    match kind:
      Part.CONTACT: rows = 9
      Part.SPARK: rows = 2
      Part.WRIST: rows = 6
      Part.PALM: rows = Grip.DIGIT_COUNT
      Part.CHIP:
        rows = 2
        digits = 24
      Part.SHARD:
        rows = 2
        digits = 16
    for finger in digits:
      for row in rows:
        for e in 2:
          var p := Vector2(e*2.-1., float(row)/(rows-1))
          var uv := Vector2.ZERO
          var extra := Vector4.ZERO
          match kind:
            Part.DIGIT:
              var j := (finger*Grip.ROWS + row)*2 + e
              uv = maps[0][j]
              extra = Vector4(maps[1][j].x,maps[1][j].y,maps[2][j].x,maps[2][j].y)
            Part.WRIST:
              uv = Vector2(458.,404.).lerp(Vector2(579.,630.),p.y) + Vector2(-45.,24.)*p.x
              uv /= Grip.ART_SIZE
            Part.PALM:
              uv = Grip.JOINTS[row][e] / Grip.ART_SIZE
          point(p,kind,side,finger,row,e,uv,extra)

  func build(maps: Array[PackedVector2Array]) -> ArrayMesh:
    for side: int in [-1,1]:
      bevel(side)
      for kind in range(Part.CONTACT, Part.SHARD+1):
        hand_strips(side,kind,maps)
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = vertices
    data[Mesh.ARRAY_TEX_UV] = tex
    data[Mesh.ARRAY_CUSTOM0] = parts
    data[Mesh.ARRAY_CUSTOM1] = variants
    data[Mesh.ARRAY_INDEX] = indices
    var result := ArrayMesh.new()
    var flags := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (
      Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
    result.custom_aabb = BOUNDS
    return result

func _ready() -> void:
  super()
  if not _clasp_mesh:
    _clasp_mesh = Strips.new().build(grip.uv_sets)
  ink.shader = CLASP
  ink.set_shader_parameter("flesh_map", grip.portraits[0])
  ink.set_shader_parameter("bone", grip.portraits[1])
  ink.set_shader_parameter("talon", grip.portraits[2])
  clasp.mesh = _clasp_mesh
  clasp.material = ink
  add_child(pressure)
  add_child(clasp)

func present(time: float, n: int, since_upgrade: float, draw_age: float, strike: float,
    focus: float, refined: bool) -> void:
  pose(time,n,since_upgrade)
  pressure.pose(time,strike,grip.stage,focus,refined)
  clasp.visible = refined
  grip.visible = not refined
  if not refined:
    return
  ink.set_shader_parameter("phase",time)
  ink.set_shader_parameter("form_index",grip.stage)
  ink.set_shader_parameter("previous",previous)
  ink.set_shader_parameter("upgrade",minf(2.,since_upgrade))
  ink.set_shader_parameter("draw_age",draw_age)
  ink.set_shader_parameter("strike",strike)
  ink.set_shader_parameter("focus",focus)
