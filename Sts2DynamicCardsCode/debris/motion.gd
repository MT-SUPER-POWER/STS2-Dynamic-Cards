extends RefCounted

const Parts := preload("wreckage.gd")
const Rocks := preload("rocks.gd")
static var homes := Parts.positions()
const STEP := 1.0/100.0
const ORIGIN := Vector2(0,-73)
const LIMIT := Vector2(121,81)
const SCREW := Parts.SCREW
const RIM_DRIFT := 10.

var bodies := PackedVector4Array()
var rim := PackedVector4Array()
var hits := PackedVector4Array()
var border := PackedVector3Array()
var total := Parts.COUNT + Rocks.PIECES
var axes := PackedVector4Array()
var traces := PackedVector4Array()
var newest := 0
var sample_time := -1.
var arrival := 0
var orbit_phase := .0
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
  assert(homes.size() == Parts.COUNT)
  for j in Rocks.PIECES:
    var radius: float = Rocks.BODIES[j].y if j < Rocks.BODIES.size() else 7.5 + sin(j*1.7)*3.9
    border.append(Vector3(0,0,radius))
  axes.resize(Rocks.PIECES)
  traces.resize(Rocks.LENGTH * Rocks.TAILS.size())
  bodies.resize(Parts.COUNT)
  rim.resize(border.size())
  hits.resize(6)
  shifts.resize(total)
  rates.resize(total)

func enter(slot: int, from_pile := false) -> void:
  variant = fmod(slot * 2.399963, TAU)
  entry_from = Vector2(166,-141)
  if from_pile:
    entry_from = Vector2(-111,183) if slot==0 else Vector2(-212,46)
  clock = 0.
  _reset_traces()
  orbit_phase = 0.
  arrival = 0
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
  _pose()

func hit(at: Vector2, force: float, elapsed := 0.) -> void:
  hits[hit_index] = Vector4(at.x,at.y,clock-elapsed,force)
  hit_index = (hit_index + 1) % hits.size()
  shock = maxf(shock,.32*force*exp(-elapsed*6.))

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
  shock *= exp(-delta*6.)
  if frame:
    if clock-delta<.144 and clock>=.144:
      hit(Vector2(-24.+16.*sin(variant),-209.),1.82,clock-.144)
    while arrival < Rocks.HITS.size() and clock >= Rocks.HITS[arrival]:
      hit(Rocks.CONTACTS[arrival],1.42,clock-Rocks.HITS[arrival])
      arrival += 1
  var impulse := _inertia(xform,delta)
  var dt := minf(.1,delta)
  lift = move_toward(lift,1. if holding else 0.,dt*(4.8 if holding else 7.))
  tumble += lift*dt*3.9
  drift = drift.lerp((pointer-ORIGIN).limit_length(165.)/165.,1.-exp(-dt*4.))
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
      var home: Vector3 = homes[i] if i < Parts.COUNT else border[i-Parts.COUNT]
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
  _pose(art,frame)

func _pose(art := true, frame := true) -> void:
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
    _orbit()

func _reset_traces() -> void:
  newest = 0
  traces.fill(Vector4.ZERO)
  sample_time = -1.

func settle(seed_value: float) -> void:
  # Inspection, rewards and settings open directly at rest.
  variant = fposmod(seed_value,TAU)
  clock = 3.6
  arrival = Rocks.HITS.size()
  shock = 0.
  _reset_traces()
  _pose()

func _orbit() -> void:
  var shift_in := smoothstep(.42,1.9,clock)
  orbit_phase = clock/Rocks.PERIOD + .017*lift + shift_in*variant*.047
  var record := clock-sample_time >= .021
  if record:
    newest = (newest+1)%Rocks.LENGTH
    sample_time = clock
  for j in Rocks.PIECES:
    var base := border[j]
    var shift := shifts[Parts.COUNT+j]
    var pos := Rocks.position(j,clock,orbit_phase,variant)
    var move := (Vector2(shift.x,shift.y)*.63).limit_length(RIM_DRIFT)
    var center := Vector2(pos.x,pos.y)*(1.+lift*.023)+move
    var current := rim[j]
    var tangent := center-Vector2(current.x,current.y)
    if tangent.length_squared() < .0001:
      tangent = Vector2(axes[j].x,axes[j].y)
    tangent = tangent.normalized()
    if tangent == Vector2.ZERO:
      tangent = Vector2.DOWN
    var hot := clampf(.29+.16*sin(orbit_phase*TAU*2.+j*.79)+.63*heat,.13,1.25)
    var spin := orbit_phase*TAU*(2+j%3)+j*.95+shift.z*.8
    var radius := base.z*(1.+pos.z*.0014)
    if j==2:
      radius *= 1.+.88*(1.-smoothstep(.18,.57,clock))
    if j>=9:
      var source := 0 if j<13 else (1 if j<15 else 2)
      radius *= smoothstep(.0,.066,clock-Rocks.HITS[source])
    else:
      radius *= smoothstep(.0,.105,clock)
    border[j] = Vector3(center.x,center.y,base.z)
    rim[j] = Vector4(center.x,center.y,spin,radius)
    axes[j] = Vector4(tangent.x,tangent.y,pos.z,hot)
  if record:
    for i in Rocks.TAILS.size():
      var j: int = Rocks.TAILS[i]
      var point := Vector4(rim[j].x,rim[j].y,axes[j].z,1.)
      var at := i*Rocks.LENGTH
      if traces[at+newest].w==0. and traces[at+(newest+Rocks.LENGTH-1)%Rocks.LENGTH].w==0.:
        for k in Rocks.LENGTH:
          traces[at+k] = point
      traces[at+newest] = point
