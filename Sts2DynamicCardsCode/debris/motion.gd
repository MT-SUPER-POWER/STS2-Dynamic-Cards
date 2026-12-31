extends RefCounted

const Parts := preload("wreckage.gd")
const Rocks := preload("rocks.gd")
static var homes := Parts.positions()
static var _inertia_weights := PackedFloat64Array()
static var _spin_kicks := PackedFloat64Array()
static var _art_bounds_x := PackedFloat64Array()
static var _art_bounds_y := PackedFloat64Array()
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
var _sleeping := true
var traces_dirty := true
var hits_dirty := true
var _art_phase := PackedFloat64Array()
var _art_sin := PackedFloat64Array()
var _art_cos := PackedFloat64Array()
var _art_rate := PackedFloat64Array()
var _art_spin_rate := PackedFloat64Array()
var _art_entry_a := PackedFloat64Array()
var _art_entry_b := PackedFloat64Array()

func _init() -> void:
  assert(homes.size() == Parts.COUNT)
  Rocks.ensure_orbit_tables()
  for j in Rocks.PIECES:
    var radius: float = Rocks.BODIES[j].y if j < Rocks.BODIES.size() else 7.5 + sin(j*1.7)*3.9
    border.append(Vector3(0,0,radius))
  if _inertia_weights.is_empty():
    _inertia_weights.resize(total)
    _spin_kicks.resize(total)
    _art_bounds_x.resize(Parts.COUNT)
    _art_bounds_y.resize(Parts.COUNT)
    for i in total:
      var radius := homes[i].z if i < Parts.COUNT else border[i - Parts.COUNT].z
      _inertia_weights[i] = .6 + .38 * smoothstep(4., 34., radius)
      _spin_kicks[i] = sin(i * 4.) * .014
      if i < Parts.COUNT:
        _art_bounds_x[i] = LIMIT.x - radius * .57
        _art_bounds_y[i] = LIMIT.y - radius * .57
  axes.resize(Rocks.PIECES)
  traces.resize(Rocks.LENGTH * Rocks.TAILS.size())
  bodies.resize(Parts.COUNT)
  rim.resize(border.size())
  hits.resize(6)
  shifts.resize(total)
  rates.resize(total)
  _art_phase.resize(Parts.COUNT)
  _art_sin.resize(Parts.COUNT)
  _art_cos.resize(Parts.COUNT)
  _art_rate.resize(Parts.COUNT)
  _art_spin_rate.resize(Parts.COUNT)
  _art_entry_a.resize(Parts.COUNT)
  _art_entry_b.resize(Parts.COUNT)
  _cache_variant()

func _cache_variant() -> void:
  for i in Parts.COUNT:
    var phase := i * 4.13 + variant
    var sp := sin(phase)
    var cp := cos(phase)
    _art_phase[i] = phase
    _art_sin[i] = sp
    _art_cos[i] = cp
    _art_rate[i] = .82 + .26 * sp
    _art_spin_rate[i] = .46 + .36 * sp
    _art_entry_a[i] = .018 * posmod(i, 6)
    _art_entry_b[i] = .43 + .043 * cp

func enter(slot: int, from_pile := false) -> void:
  variant = fmod(slot * 2.399963, TAU)
  _cache_variant()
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
  _sleeping = true
  hits_dirty = true
  shifts.fill(Vector3.ZERO)
  rates.fill(Vector3.ZERO)
  hits.fill(Vector4(0,0,-10,0))
  _pose()

func hit(at: Vector2, force: float, elapsed := 0.) -> void:
  hits[hit_index] = Vector4(at.x,at.y,clock-elapsed,force)
  hit_index = (hit_index + 1) % hits.size()
  hits_dirty = true
  shock = maxf(shock,.32*force*exp(-elapsed*6.))

func take() -> void:
  holding = true
  rebound = 0.
  _sleeping = false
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
    _sleeping = false

func _inertia(xform: Transform2D, dt: float, has_inv := false, inv := Transform2D.IDENTITY) -> Vector3:
  if tracking and xform == last_transform and velocity.is_zero_approx():
    return Vector3.ZERO
  var before := last_transform
  last_transform = xform
  var distance := xform.origin - before.origin
  var angle := 0.0 if (before.x == xform.x and before.y == xform.y) else angle_difference(before.get_rotation(), xform.get_rotation())
  # Treat a scene switch, a dropped frame and a newly shown card as a cut.
  if not tracking or dt <= .0001 or dt > .11 or distance.length_squared() > 90000. or absf(angle) > .68 or clock < .38:
    tracking = true
    velocity = Vector3.ZERO
    return Vector3.ZERO
  var inv_xform := inv if has_inv else xform.affine_inverse()
  var linear := (inv_xform.basis_xform(distance) / dt).limit_length(1950.)
  var current := Vector3(linear.x,linear.y,clampf(angle/dt,-7.,7.))
  var kick := velocity - current
  velocity = current
  var thrust := (Vector2(kick.x,kick.y)*.29).limit_length(320.)
  if holding and absf(kick.x)>330. and clock>=shake_at:
    shake_at = clock+.083
    hit(Vector2(signf(kick.x)*119.,-77.+31.*sin(clock*15.)),clampf(absf(kick.x)/860.,.6,1.4))
  return Vector3(thrust.x,thrust.y,kick.z*.53)

func step(delta: float, xform: Transform2D, art: bool, frame: bool, pointer: Vector2,
    has_inv := false, inv := Transform2D.IDENTITY) -> void:
  clock += delta
  shock *= exp(-delta*6.)
  if frame:
    if clock-delta<.144 and clock>=.144:
      hit(Vector2(-24.+16.*sin(variant),-209.),1.82,clock-.144)
    while arrival < Rocks.HITS.size() and clock >= Rocks.HITS[arrival]:
      hit(Rocks.CONTACTS[arrival],1.42,clock-Rocks.HITS[arrival])
      arrival += 1
  var impulse := _inertia(xform,delta,has_inv,inv)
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
  var has_impulse := not impulse.is_zero_approx()
  var coasting := not land and not has_impulse
  if not coasting:
    _sleeping = false
  if count and not (coasting and _sleeping):
    var h := dt / count
    var any_active := false
    for i in range(0 if art else Parts.COUNT, total if frame else Parts.COUNT):
      # Idle orbits use the analytical pose below, so settled objects need
      # no integration. The next contact wakes only the affected pieces.
      var speed := rates[i]
      var offset := shifts[i]
      if coasting and speed.length_squared()<.0004 and offset.length_squared()<.0001:
        continue
      any_active = true
      var is_art := i < Parts.COUNT
      var home: Vector3
      if has_impulse or land or is_art:
        home = homes[i] if is_art else border[i-Parts.COUNT]
      if has_impulse:
        var inertia := _inertia_weights[i]
        speed += Vector3(
          impulse.x - home.y * impulse.z,
          impulse.y + home.x * impulse.z,
          impulse.z + impulse.x * _spin_kicks[i]
        ) * inertia
      if land:
        speed += Vector3(18.*cos(i*2.),-96.-home.z*2.,sin(i*3.)*2.7)
      var spring := 56. if i == SCREW else 83.
      var damping := 6.4 if i == SCREW else 8.6
      var ts2 := speed.x * speed.x + speed.y * speed.y
      if ts2 > 104976.:
        var scale_v := 324. / sqrt(ts2)
        speed.x *= scale_v
        speed.y *= scale_v
      speed.z = clampf(speed.z,-15.,15.)
      for sub in count:
        speed -= (offset*spring+speed*damping)*h
        offset += speed*h
      if is_art:
        # Restrict the pivot to the window. The radius is deliberately
        # smaller than the long axis of the pipe and the screw.
        var bx := _art_bounds_x[i]
        var by := _art_bounds_y[i]
        var px := home.x + offset.x - ORIGIN.x
        var py := home.y + offset.y - ORIGIN.y
        if absf(px) > bx or absf(py) > by:
          var ex := clampf(px, -bx, bx)
          var ey := clampf(py, -by, by)
          var normal := Vector2(px - ex, py - ey).normalized()
          var incident := speed.x * normal.x + speed.y * normal.y
          if incident>0.:
            speed.x -= normal.x * incident * 1.53
            speed.y -= normal.y * incident * 1.53
            if incident>57. and clock>shake_at:
              hit(Vector2(ORIGIN.x + ex + normal.x * home.z * .53, ORIGIN.y + ey + normal.y * home.z * .53),.9)
              shake_at = clock+.045
          offset.x -= px - ex
          offset.y -= py - ey
      shifts[i] = offset
      rates[i] = speed
    if coasting and not any_active and art and frame:
      _sleeping = true
  _pose(art,frame)

func _pose(art := true, frame := true) -> void:
  var time := clock + variant
  flare = smoothstep(.03,.19,clock)*(1.-smoothstep(.21,.54,clock))
  heat = minf(1.35,.19+.086*cos(time*2.7)+.76*lift+.95*exp(-maxf(0.,clock-.32)*2.15)+shock)
  if art:
    var amp_speck := 3.7 + 4.9 * lift
    var amp_big := amp_speck * .52
    var lift_scale := .075 * lift
    var dx_big := drift.x * (0.52 * 3.6 - 0.8)
    var dy_big := drift.y * (0.52 * 3.6 - 0.8)
    var dx_speck := drift.x * (3.6 - 0.8)
    var dy_speck := drift.y * (3.6 - 0.8)
    var spin_amp := .058 + .15 * lift
    var scale_big := 1. + .52 * lift * .14
    var scale_speck := 1. + lift * .14
    var entering := clock < .474
    var screw_spin := .105 * sin(time * .93 + tumble) - .24 * lift
    for i in Parts.COUNT:
      var base := homes[i]
      var phase := _art_phase[i]
      var angle := clock * _art_rate[i] + phase + tumble
      var speck := i >= Parts.CHIP
      var amp := amp_speck if speck else amp_big
      var px := base.x + cos(angle) * amp
      var py := base.y + sin(angle * .81) * amp
      if lift > 0.:
        px += (px - ORIGIN.x) * lift_scale
        py += (py - ORIGIN.y) * lift_scale
      px += dx_speck if speck else dx_big
      py += dy_speck if speck else dy_big
      var spin: float
      if i == SCREW:
        spin = screw_spin
      elif speck:
        spin = phase + clock * _art_spin_rate[i] + tumble * _art_sin[i]
      else:
        spin = spin_amp * sin(angle)
      if entering:
        var entry := 1. - smoothstep(_art_entry_a[i], _art_entry_b[i], clock)
        if entry > 0.:
          px += (entry_from.x + _art_cos[i] * 28.) * entry
          py += (entry_from.y + _art_sin[i] * 28.) * entry
          spin += entry * 1.42 * _art_cos[i]
      var sh := shifts[i]
      px += sh.x
      py += sh.y
      spin += sh.z
      bodies[i] = Vector4(px, py, spin, base.z * (scale_speck if speck else scale_big))
  if frame:
    _orbit()

func _reset_traces() -> void:
  newest = 0
  traces.fill(Vector4.ZERO)
  sample_time = -1.
  traces_dirty = true

func settle(seed_value: float) -> void:
  # Inspection, rewards and settings open directly at rest.
  variant = fposmod(seed_value,TAU)
  _cache_variant()
  clock = 3.6
  arrival = Rocks.HITS.size()
  shock = 0.
  _sleeping = true
  hits_dirty = true
  _reset_traces()
  _pose()

func _orbit() -> void:
  var settled := clock >= 1.9
  var shift_in := 1.0 if settled else smoothstep(.42,1.9,clock)
  orbit_phase = clock/Rocks.PERIOD + .017*lift + shift_in*variant*.047
  var record := clock-sample_time >= .021
  if record:
    newest = (newest+1)%Rocks.LENGTH
    sample_time = clock
    traces_dirty = true
  var orbit_tau := orbit_phase * TAU
  var orbit_tau2 := orbit_tau * 2.
  var lift_expand := 1. + lift * .023
  var heat_base := .29 + .63 * heat
  var path_loop := Rocks.PATH_LOOP
  var rates_tbl := Rocks.orbit_rate
  var offsets_tbl := Rocks.orbit_offset
  var scales_tbl := Rocks.orbit_scale
  for j in Rocks.PIECES:
    var base_r := border[j].z
    var shift := shifts[Parts.COUNT+j]
    var pos: Vector3
    if settled:
      var t := orbit_phase * rates_tbl[j] + offsets_tbl[j]
      var u := fposmod(t + .017 * sin(t * TAU - .39) + .00647, 1.) * 9.
      var n := mini(floori(u), 8)
      pos = path_loop[n + 1].cubic_interpolate(path_loop[n + 2], path_loop[n], path_loop[n + 3], u - n) * scales_tbl[j]
    else:
      pos = Rocks.position(j,clock,orbit_phase,variant)
    var cx := pos.x * lift_expand
    var cy := pos.y * lift_expand
    if shift.x != 0. or shift.y != 0.:
      var mx := shift.x * .63
      var my := shift.y * .63
      var m2 := mx * mx + my * my
      if m2 > 100.:
        var ms := RIM_DRIFT / sqrt(m2)
        mx *= ms
        my *= ms
      cx += mx
      cy += my
    var current := rim[j]
    var tx := cx - current.x
    var ty := cy - current.y
    var tlen2 := tx * tx + ty * ty
    if tlen2 < .0001:
      var prev_ax := axes[j]
      tx = prev_ax.x
      ty = prev_ax.y
      tlen2 = tx * tx + ty * ty
    if tlen2 > 0.:
      var inv_t := 1. / sqrt(tlen2)
      tx *= inv_t
      ty *= inv_t
    else:
      tx = 0.
      ty = 1.
    var hot := clampf(heat_base + .16 * sin(orbit_tau2 + j * .79), .13, 1.25)
    var spin := orbit_tau * (2 + j % 3) + j * .95 + shift.z * .8
    var radius := base_r * (1. + pos.z * .0014)
    if not settled:
      if j==2:
        radius *= 1.+.88*(1.-smoothstep(.18,.57,clock))
      if j>=9:
        var source := 0 if j<13 else (1 if j<15 else 2)
        radius *= smoothstep(.0,.066,clock-Rocks.HITS[source])
      else:
        radius *= smoothstep(.0,.105,clock)
    border[j] = Vector3(cx,cy,base_r)
    rim[j] = Vector4(cx,cy,spin,radius)
    axes[j] = Vector4(tx,ty,pos.z,hot)
  if record:
    for i in Rocks.TAILS.size():
      var j: int = Rocks.TAILS[i]
      var point := Vector4(rim[j].x,rim[j].y,axes[j].z,1.)
      var at := i*Rocks.LENGTH
      if traces[at+newest].w==0. and traces[at+(newest+Rocks.LENGTH-1)%Rocks.LENGTH].w==0.:
        for k in Rocks.LENGTH:
          traces[at+k] = point
      traces[at+newest] = point
