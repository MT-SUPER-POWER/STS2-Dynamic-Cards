extends RefCounted

const Shapes := preload("rock_shapes.gd")
const Surface := preload("res://Sts2DynamicCards/debris/rocks.gdshader")

# Orbital lag, radius, lateral offset, index of the Blender mesh.
const BODIES := [
  Vector4(.0,16.,0.,0.), Vector4(.047,4.2,3.,3.), Vector4(.068,5.8,-12.,1.),
  Vector4(.092,3.6,5.,2.), Vector4(.134,2.45,-3.,1.), Vector4(.594,11.6,-5.,3.),
  Vector4(.636,4.8,7.,0.), Vector4(.849,10.8,5.,1.), Vector4(.884,5.9,3.,2.)]
const PATH := [
  Vector3(158,-117,0),Vector3(201,-25,71),Vector3(149,119,157),
  Vector3(-12,192,196),Vector3(-142,155,89),Vector3(-203,65,-13),
  Vector3(-169,-91,-97),Vector3(-46,-238,-122),Vector3(73,-237,-68)]
const PATH_LOOP := [
  Vector3(73,-237,-68),
  Vector3(158,-117,0),Vector3(201,-25,71),Vector3(149,119,157),
  Vector3(-12,192,196),Vector3(-142,155,89),Vector3(-203,65,-13),
  Vector3(-169,-91,-97),Vector3(-46,-238,-122),Vector3(73,-237,-68),
  Vector3(158,-117,0),Vector3(201,-25,71)]
const CONTACTS := [Vector2(148,-117),Vector2(-147,147),Vector2(98,200)]
const OUTWARDS := [Vector2(.93,-.35), Vector2(-1.,.14), Vector2(.11,1.)]
const FLAKE_SHIFTS := [-.166,.052,.142,-.206,-.064,.074,.031,-.083]
const FLAKE_PHASES := [0.,.484,.27]
const HITS := [0.,.23333,.48333]
const TAILS := [0,2,5,7]
const LENGTH := 20
const PIECES := 17
const PERIOD := 4.2

static var formation: ArrayMesh
static var impact: ArrayMesh
static var orbit_rate := PackedFloat64Array()
static var orbit_offset := PackedFloat64Array()
static var orbit_scale := PackedFloat64Array()
static var seg_c0x := PackedFloat64Array()
static var seg_c1x := PackedFloat64Array()
static var seg_c2x := PackedFloat64Array()
static var seg_c3x := PackedFloat64Array()
static var seg_c0y := PackedFloat64Array()
static var seg_c1y := PackedFloat64Array()
static var seg_c2y := PackedFloat64Array()
static var seg_c3y := PackedFloat64Array()
static var seg_c0z := PackedFloat64Array()
static var seg_c1z := PackedFloat64Array()
static var seg_c2z := PackedFloat64Array()
static var seg_c3z := PackedFloat64Array()

static func ensure_orbit_tables() -> void:
  if not orbit_rate.is_empty():
    return
  orbit_rate.resize(PIECES)
  orbit_offset.resize(PIECES)
  orbit_scale.resize(PIECES)
  for i in BODIES.size():
    var body: Vector4 = BODIES[i]
    orbit_rate[i] = 1.
    orbit_offset[i] = -body.x
    orbit_scale[i] = 1. + body.z * .005
  for j in PIECES - BODIES.size():
    var idx := BODIES.size() + j
    var source := 0 if j < 4 else (1 if j < 6 else 2)
    orbit_rate[idx] = 1. + .017 * sin(j * 3.45)
    orbit_offset[idx] = FLAKE_PHASES[source] - .08 * source + FLAKE_SHIFTS[j]
    orbit_scale[idx] = 1. + (10. * sin(1.41 * j) + 4.) * .005
  seg_c0x.resize(9)
  seg_c1x.resize(9)
  seg_c2x.resize(9)
  seg_c3x.resize(9)
  seg_c0y.resize(9)
  seg_c1y.resize(9)
  seg_c2y.resize(9)
  seg_c3y.resize(9)
  seg_c0z.resize(9)
  seg_c1z.resize(9)
  seg_c2z.resize(9)
  seg_c3z.resize(9)
  for n in 9:
    var p0: Vector3 = PATH_LOOP[n]
    var p1: Vector3 = PATH_LOOP[n + 1]
    var p2: Vector3 = PATH_LOOP[n + 2]
    var p3: Vector3 = PATH_LOOP[n + 3]
    var c1 := (-p0 + p2) * .5
    var c2 := (2. * p0 - 5. * p1 + 4. * p2 - p3) * .5
    var c3 := (-p0 + 3. * p1 - 3. * p2 + p3) * .5
    seg_c0x[n] = p1.x
    seg_c1x[n] = c1.x
    seg_c2x[n] = c2.x
    seg_c3x[n] = c3.x
    seg_c0y[n] = p1.y
    seg_c1y[n] = c1.y
    seg_c2y[n] = c2.y
    seg_c3y[n] = c3.y
    seg_c0z[n] = p1.z
    seg_c1z[n] = c1.z
    seg_c2z[n] = c2.z
    seg_c3z[n] = c3.z
var points := PackedVector2Array()
var coords := PackedVector2Array()
var normals := PackedColorArray()
var tris := PackedInt32Array()

static func make(single := false) -> MeshInstance2D:
  var batch := MeshInstance2D.new()
  if single:
    if not impact:
      impact = new()._build(true)
    batch.mesh = impact
  else:
    if not formation:
      formation = new()._build(false)
    batch.mesh = formation
  batch.material = ShaderMaterial.new()
  batch.material.shader = Surface
  batch.material.set_shader_parameter("bolide", single)
  if not single:
    _configure_spin(batch.material,hash(batch.get_instance_id()))
  return batch

# Pick a stable orientation and rate for each piece once, when its view is
# created. This never advances the game's RNG. Motion still owns the orbit.
static func _configure_spin(material: ShaderMaterial, salt: int) -> void:
  var tilt := PackedVector4Array()
  var roll := PackedVector4Array()
  var phases := PackedVector4Array()
  for i in PIECES:
    var bits := hash(salt+i)
    var x := float(bits & 1023)/1024.
    var y := float((bits>>10) & 1023)/1024.
    var z := float((bits>>20) & 1023)/1024.
    var lean := Vector3(2.*x-1.,2.*y-1.,.29+.36*z).normalized()
    var axis := Vector3(lean.y,-lean.x,.4+.41*x).normalized()
    tilt.append(Vector4(lean.x,lean.y,lean.z,.64+.63*z))
    roll.append(Vector4(axis.x,axis.y,axis.z,-1. if y<.42 else 1.))
    phases.append(Vector4(TAU*x,TAU*y,TAU*z,.13+.19*y))
  material.set_shader_parameter("tilt_axes",tilt)
  material.set_shader_parameter("roll_axes",roll)
  material.set_shader_parameter("spin_phases",phases)

static func path(t: float, spread: float) -> Vector3:
  var u := fposmod(t+.017*sin(t*TAU-.39)+.00647,1.)*9.
  var n := mini(floori(u),8)
  var p: Vector3 = PATH_LOOP[n+1].cubic_interpolate(PATH_LOOP[n+2],PATH_LOOP[n],PATH_LOOP[n+3],u-n)
  return p*(1.+spread*.005)

static func position(index: int, age: float, time: float, variant: float) -> Vector3:
  if index >= BODIES.size():
    # Eight smaller flakes come off the three ruptures, once per hand entry.
    var j := index-BODIES.size()
    var source := 0 if j<4 else (1 if j<6 else 2)
    var site: Vector2 = CONTACTS[source]
    var elapsed: float = maxf(0.,age-HITS[source])
    var shift: float = FLAKE_SHIFTS[j]
    var phase: float = FLAKE_PHASES[source]
    var along := phase+time*(1.+.017*sin(j*3.45))-.08*source+shift*smoothstep(.0,1.4,elapsed)
    var p := path(along,10.*sin(1.41*j)+4.)
    if elapsed > .98:
      return p
    var kick := Vector2.from_angle(j*1.52-.78)*(46.+32.*cos(j*2.1))
    kick.x = absf(kick.x)*signf(site.x)
    var start := site+kick*(1.-pow(1.-minf(1.,elapsed/.42),2.))
    return Vector3(start.x,start.y,52.).lerp(p,smoothstep(.12,.65+.09*(j%4),elapsed))
  var body: Vector4 = BODIES[index]
  var p := path(time-body.x,body.z)
  # One satellite skims the visible top of a fanned hand. Let it turn
  # into the same orbit as the rest instead of bouncing on every lap.
  if index==2 and age<.61:
    var u := clampf(age/.144,.0,1.)
    var contact := Vector3(-24.+16.*sin(variant),-209.,51.)
    if u<1.:
      return contact+Vector3(-132.,-99.,0.)*(1.-u)
    var away := smoothstep(.144,.61,age)
    return contact.lerp(p,away)+Vector3(16.,-48.,0.)*sin(PI*away)
  # One grazing contact, then a stable orbit. Keep the rest of the loop clear.
  if index == 0 or index == 5 or index == 7:
    var source := 0 if index==0 else (1 if index==5 else 2)
    var elapsed: float = age-HITS[source]
    if elapsed < .45:
      var site: Vector2 = CONTACTS[source]
      var outward: Vector2 = OUTWARDS[source]
      var contact := site+outward*body.y*.58
      var pos := Vector3(contact.x,contact.y,37.)
      if elapsed < 0.:
        var drift := outward*385.+Vector2(0.,-275.)
        return pos-Vector3(drift.x,drift.y,.0)*elapsed
      var leave := outward*(39.+9.*sin(variant))
      return (pos+Vector3(leave.x,leave.y,13.)*sin(PI*elapsed/.45)).lerp(p,smoothstep(.0,.45,elapsed))
  return p

func _point(v: Vector3, code: int, n: Vector3) -> void:
  points.append(Vector2(v.x,v.y))
  coords.append(Vector2(v.z,code))
  normals.append(Color(n.x*.5+.5,n.y*.5+.5,n.z*.5+.5))

func _quad(kind: int) -> void:
  var first := points.size()
  for p in [Vector3(-1,-1,0), Vector3(1,-1,0), Vector3(1,1,0), Vector3(-1,1,0)]:
    _point(p,kind,Vector3.ZERO)
  tris.append_array([first,first+1,first+2, first,first+2,first+3])

func _geometry(slot: int, outline: bool) -> void:
  # The fourth component of each body selects the very same geometry as
  # the falling meteor. Duplicate face normals keep the planes hard-edged.
  var vs := PackedVector3Array()
  var faces: Array
  if slot < BODIES.size():
    var kind := int(BODIES[slot].w)
    var raw: Array = Shapes.POINTS[kind]
    for i in range(0,raw.size(),3):
      vs.append(Vector3(raw[i],raw[i+1],raw[i+2])*.0001)
    faces = Shapes.FACES[kind]
  else:
    # A bent shard of enamel has two faces and thin exposed side walls.
    for side in [1.,-1.]:
      var a := sin(5.61*slot)
      vs.append_array([Vector3(-.86,-.78,.14*side),Vector3(.22+a*.4,-1.,.18*side),
        Vector3(.83,.11,.04*side),Vector3(-.62+.17*a,.97,.16*side)])
    faces = [0,1,2,2,3,0, 4,6,5,6,4,7]
    for i in 4:
      var k := (i+1)%4
      faces.append_array([i,i+4,k+4,i,k+4,k])
  for i in range(0,faces.size(),3):
    var a := vs[faces[i]]
    var b := vs[faces[i+1]]
    var c := vs[faces[i+2]]
    var n := (b-a).cross(c-a).normalized()
    var first := points.size()
    for v in [a,b,c]:
      _point(v,slot+(32 if outline else 0),n)
    tris.append_array([first,first+1,first+2])

func _build(single: bool) -> ArrayMesh:
  if not single:
    for tail in TAILS.size():
      for lane in 2:
        for step in LENGTH:
          var first := points.size()
          for side in [-1,1]:
            _point(Vector3(step,side,lane),96+tail,Vector3.ZERO)
          if step:
            tris.append_array([first-2,first-1,first, first,first-1,first+1])
    for i in BODIES.size():
      _quad(64+i)
  for i in PIECES:
    if single and i not in [0,2,5,7]:
      continue
    _geometry(i,true)
    _geometry(i,false)
  var arrays := []
  arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_VERTEX] = points
  arrays[Mesh.ARRAY_TEX_UV] = coords
  arrays[Mesh.ARRAY_COLOR] = normals
  arrays[Mesh.ARRAY_INDEX] = tris
  var result := ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  result.custom_aabb = AABB(Vector3(-520,-610,-1),Vector3(1040,1250,2))
  return result
