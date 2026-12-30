extends RefCounted

const Parts := preload("wreckage.gd")
static var homes := Parts.positions()
# Small pockets of basalt and dust. Preserve the silhouette of the stock card.
const BORDER := [
  Vector3(-138,63,6.5), Vector3(-144,51,1.6), Vector3(-142,75,3.8),
  Vector3(137,-79,1.9), Vector3(141,-92,4.6), Vector3(144,-98,1.4),
  Vector3(140,143,6.), Vector3(135,130,1.7), Vector3(143,155,3.)
]
const STEP := 1.0/100.0
const ORIGIN := Vector2(0,-73)
const LIMIT := Vector2(121,81)
const SCREW := Parts.SCREW

var bodies := PackedVector4Array()
var rim := PackedVector4Array()
var hits := PackedVector4Array()
var total := Parts.COUNT + BORDER.size()
var shifts := PackedVector3Array()
var rates := PackedVector3Array()
var last_transform: Transform2D
var velocity := Vector3.ZERO
var tracking := false
var clock := 0.0
var variant := 0.0
var entry_from := Vector2(166,-141)
var lift := 0.0
var tumble := 0.0
var heat := 0.0
var flare := 0.0
var rebound := 0.0
var holding := false
var shock := 0.0
var shake_at := 0.0
var hit_index := 0
var drift := Vector2.ZERO

func _init() -> void:
  assert(BORDER.size() == Parts.RIM.size() and homes.size() == Parts.COUNT)
  bodies.resize(Parts.COUNT)
  rim.resize(Parts.COUNT)
  hits.resize(6)
  shifts.resize(total)
  rates.resize(total)

func enter(slot: int, from_pile := false) -> void:
  variant = fmod(slot * 2.399963, TAU)
  entry_from = Vector2(166,-141)
  if from_pile:
    entry_from = Vector2(-111,183) if slot==0 else Vector2(-212,46)
  clock = 0.
  lift = 0.
  tumble = 0.
  rebound = 0.
  holding = false
  tracking = false
  velocity = Vector3.ZERO
  shock = 0.
  shake_at = 0.
  hit_index = 0
  shifts.fill(Vector3.ZERO)
  rates.fill(Vector3.ZERO)
  hits.fill(Vector4(0,0,-10,0))
  _pose(0.)

func hit(at: Vector2, force: float) -> void:
  hits[hit_index] = Vector4(at.x,at.y,clock,force)
  hit_index = (hit_index + 1) % hits.size()
  shock = maxf(shock,.32*force)

func take() -> void:
  holding = true
  rebound = 0.
  for i in range(total):
    var angle := i * 2.4 + variant
    rates[i] += Vector3(39.*cos(angle),-48.+28.*sin(angle),3.4*cos(angle))

func put_back() -> void:
  if not holding:
    return
  holding = false
  rebound = .145
  tracking = false

# A swept pointer segment prevents tunnelling between low-rate mouse samples.
# Transform motion is handled separately and never counts as pointer input.
func brush(from: Vector2, to: Vector2, dt: float, art: bool, frame: bool) -> void:
  var travel := to - from
  if holding or travel.length_squared() < .04 or travel.length() > 290. or clock < .28:
    return
  var speed := clampf(travel.length() / maxf(.006,dt), 1., 1400.)
  var direction := travel.normalized()
  for i in range(0 if art else Parts.COUNT,total if frame else Parts.COUNT):
    var p := bodies[i] if i < Parts.COUNT else rim[i-Parts.COUNT]
    var center := Vector2(p.x,p.y)
    var near := Geometry2D.get_closest_point_to_segment(center,from,to)
    var away := center - near
    var falloff := 1. - smoothstep(0., 27. + p.w*.85, away.length())
    if falloff <= 0.:
      continue
    var weight := 1. - .57*smoothstep(4.,36.,p.w)
    var impulse := minf(220.,travel.length()*(8.+speed*.004))*falloff*weight
    var dv := (away.normalized()*.63+direction*.78)*impulse
    var spin := clampf(direction.cross(away)*.09 + direction.x*.6,-1.,1.)
    rates[i] += Vector3(dv.x,dv.y,spin*impulse*.056)

func _inertia(xform: Transform2D, dt: float) -> Vector3:
  var before := last_transform
  last_transform = xform
  var distance := xform.origin - before.origin
  var angle := angle_difference(before.get_rotation(), xform.get_rotation())
  # Treat a scene switch, a dropped frame and a newly shown card as a cut.
  if not tracking or dt <= .0001 or dt > .11 or distance.length() > 300. or absf(angle) > .68 or clock < .38:
    tracking = true
    velocity = Vector3.ZERO
    return Vector3.ZERO
  var linear := (xform.affine_inverse().basis_xform(distance) / dt).limit_length(1950.)
  var current := Vector3(linear.x,linear.y,clampf(angle/dt,-7.,7.))
  var kick := velocity - current
  velocity = current
  var thrust := (Vector2(kick.x,kick.y)*.29).limit_length(320.)
  if holding and absf(kick.x)>330. and clock>=shake_at:
    shake_at = clock+.083
    hit(Vector2(signf(kick.x)*119.,-77.+31.*sin(clock*15.)),clampf(absf(kick.x)/860.,.6,1.4))
  return Vector3(thrust.x,thrust.y,kick.z*.53)

func step(delta: float, xform: Transform2D, art: bool, frame: bool, pointer: Vector2) -> void:
  clock += delta
  var impulse := _inertia(xform,delta)
  var dt := minf(.1,delta)
  lift = move_toward(lift,1. if holding else 0.,dt*(4.8 if holding else 7.))
  tumble += lift*dt*3.9
  drift = drift.lerp((pointer-ORIGIN).limit_length(165.)/165.,1.-exp(-dt*4.))
  shock *= exp(-dt*6.)
  var land := rebound > 0. and rebound <= delta
  if rebound > 0.:
    rebound = maxf(0.,rebound-delta)
  if land:
    hit(Vector2(-86.,-9.),1.18)
    hit(Vector2(49.,-7.),1.)
    if frame:
      hit(Vector2(130.,190.),1.1)
      hit(Vector2(-124.,196.),.94)
  var count := ceili(dt/STEP)
  if count:
    var coasting := not land and impulse.is_zero_approx()
    for i in range(0 if art else Parts.COUNT, total if frame else Parts.COUNT):
      # Idle orbits use the analytical pose below, so settled objects need
      # no integration. The next contact wakes only the affected pieces.
      if coasting and rates[i].length_squared()<.0004 and shifts[i].length_squared()<.0001:
        continue
      var home: Vector3 = homes[i] if i < Parts.COUNT else BORDER[i-Parts.COUNT]
      var radius := home.z
      var inertia := .6+.38*smoothstep(4.,34.,radius)
      var push := Vector2(impulse.x-home.y*impulse.z,impulse.y+home.x*impulse.z)
      var speed := rates[i] + Vector3(push.x,push.y,impulse.z+impulse.x*sin(i*4.)*.014)*inertia
      if land:
        speed += Vector3(18.*cos(i*2.),-96.-radius*2.,sin(i*3.)*2.7)
      var offset := shifts[i]
      var h := dt / count
      var spring := 56. if i == SCREW else 83.
      var damping := 6.4 if i == SCREW else 8.6
      var tangent_speed := Vector2(speed.x,speed.y).limit_length(324.)
      speed = Vector3(tangent_speed.x,tangent_speed.y,clampf(speed.z,-15.,15.))
      for sub in count:
        speed -= (offset*spring+speed*damping)*h
        offset += speed*h
      if i < Parts.COUNT:
        # Restrict the pivot to the window. The radius is deliberately
        # smaller than the long axis of the pipe and the screw.
        var bounds := LIMIT - Vector2.ONE*radius*.57
        var pos := Vector2(home.x,home.y) + Vector2(offset.x,offset.y) - ORIGIN
        var edge := pos.clamp(-bounds,bounds)
        if edge != pos:
          var normal := (pos-edge).normalized()
          var incident := Vector2(speed.x,speed.y).dot(normal)
          if incident>0.:
            speed -= Vector3(normal.x,normal.y,0)*incident*1.53
            if incident>57. and clock>shake_at:
              hit(ORIGIN+edge+normal*radius*.53,.9)
              shake_at = clock+.045
          offset -= Vector3(pos.x-edge.x,pos.y-edge.y,0)
      shifts[i] = offset
      rates[i] = speed
  _pose(delta,art,frame)

func _pose(dt: float, art := true, frame := true) -> void:
  var time := clock + variant
  flare = smoothstep(.03,.19,clock)*(1.-smoothstep(.21,.54,clock))
  heat = minf(1.35,.19+.086*cos(time*2.7)+.76*lift+.95*exp(-maxf(0.,clock-.32)*2.15)+shock)
  if art:
    for i in Parts.COUNT:
      var base := homes[i]
      var phase := i*4.13 + variant
      var angle := clock*(.82+.26*sin(phase))+phase+tumble
      var speck := i>=Parts.CHIP
      var depth := 1. if speck else .52
      var pos := Vector2(base.x,base.y)
      pos += Vector2(cos(angle),sin(angle*.81))*(3.7+4.9*lift)*depth
      pos += (pos-ORIGIN)*.075*lift + drift*(depth*3.6-.8)
      var spin := (.058+.15*lift)*sin(angle)
      if i == SCREW:
        spin = .105*sin(time*.93+tumble)-.24*lift
      elif speck:
        spin = phase+clock*(.46+.36*sin(phase))+tumble*sin(phase)
      var entry := 1.-smoothstep(.018*posmod(i,6),.43+.043*cos(phase),clock)
      pos += (entry_from+Vector2.from_angle(phase)*28.)*entry
      pos += Vector2(shifts[i].x,shifts[i].y)
      spin += shifts[i].z+entry*1.42*cos(phase)
      bodies[i] = Vector4(pos.x,pos.y,spin,base.z*(1.+depth*lift*.14))
  if frame:
    for j in BORDER.size():
      var i := Parts.COUNT+j
      var base: Vector3 = BORDER[j]
      var normal := Vector2(signf(base.x),0)
      var angle := time*(.72+.35*cos(j*1.8)) + j*2.4
      var reach := sin(angle)
      var pos := Vector2(base.x,base.y)
      pos += normal*(absf(reach)*(4.+lift*2.)-2.)
      pos += normal.orthogonal()*cos(angle)*4.
      if j%2==0 and reach*sin(angle-dt*(.72+.35*cos(j*1.8))) < 0. and clock>.7:
        hit(pos,.67)
      var entry := 1.-smoothstep(.01*(j%9),.49,clock)
      pos += Vector2(shifts[i].x,shifts[i].y)*.44 + entry_from*.09*entry
      pos.x = normal.x*clampf(absf(pos.x),129.,148.-base.z)
      var spin := j*4.2+time*(.49+.54*sin(j*3.6))+shifts[i].z+entry*2.4
      rim[j] = Vector4(pos.x,pos.y,spin,base.z*(1.-entry))
