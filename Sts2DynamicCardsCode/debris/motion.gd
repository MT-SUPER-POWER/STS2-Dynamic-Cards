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

var _bodies := PackedVector4Array()
var _rim := PackedVector4Array()
var _axes := PackedVector4Array()
var _border := PackedVector3Array()
var _bodies_stale := false
var _rim_stale := false
var gpu_idle := false
var meteor_pos := Vector2.ZERO

var bodies: PackedVector4Array:
  get:
    if _bodies_stale:
      _sync_idle_art()
    return _bodies

var rim: PackedVector4Array:
  get:
    if _rim_stale:
      _sync_idle_orbit()
    return _rim

var axes: PackedVector4Array:
  get:
    if _rim_stale:
      _sync_idle_orbit()
    return _axes

var border: PackedVector3Array:
  get:
    if _rim_stale:
      _sync_idle_orbit()
    return _border

var hits := PackedVector4Array()
var total := Parts.COUNT + Rocks.PIECES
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
    _border.append(Vector3(0,0,radius))
  if _inertia_weights.is_empty():
    _inertia_weights.resize(total)
    _spin_kicks.resize(total)
    _art_bounds_x.resize(Parts.COUNT)
    _art_bounds_y.resize(Parts.COUNT)
    for i in total:
      var radius := homes[i].z if i < Parts.COUNT else _border[i - Parts.COUNT].z
      _inertia_weights[i] = .6 + .38 * smoothstep(4., 34., radius)
      _spin_kicks[i] = sin(i * 4.) * .014
      if i < Parts.COUNT:
        _art_bounds_x[i] = LIMIT.x - radius * .57
        _art_bounds_y[i] = LIMIT.y - radius * .57
  _axes.resize(Rocks.PIECES)
  traces.resize(Rocks.LENGTH * Rocks.TAILS.size())
  _bodies.resize(Parts.COUNT)
  _rim.resize(_border.size())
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
  gpu_idle = false
  _bodies_stale = false
  _rim_stale = false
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
  if _rim_stale:
    _sync_idle_orbit()
  holding = true
  rebound = 0.
  _sleeping = false
  gpu_idle = false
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
  if art and _bodies_stale:
    _sync_idle_art()
  if frame and _rim_stale:
    _sync_idle_orbit()
  var speed := clampf(travel.length() / maxf(.006,dt), 1., 1400.)
  var direction := travel.normalized()
  for i in range(0 if art else Parts.COUNT,total if frame else Parts.COUNT):
    var p := _bodies[i] if i < Parts.COUNT else _rim[i-Parts.COUNT]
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
    gpu_idle = false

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
  if shock > 0.:
    shock *= exp(-delta*6.)
    if shock < 1e-6:
      shock = 0.
  if frame and arrival < 3:
    if clock-delta<.144 and clock>=.144:
      hit(Vector2(-24.+16.*sin(variant),-209.),1.82,clock-.144)
    while arrival < 3 and clock >= Rocks.HITS[arrival]:
      hit(Rocks.CONTACTS[arrival],1.42,clock-Rocks.HITS[arrival])
      arrival += 1
  var impulse := _inertia(xform,delta,has_inv,inv)
  var dt := minf(.1,delta)
  var target_lift := 1. if holding else 0.
  if lift != target_lift:
    lift = move_toward(lift, target_lift, dt*(4.8 if holding else 7.))
  if lift > 0.:
    tumble += lift*dt*3.9
  var target_drift := (pointer-ORIGIN).limit_length(165.)/165.
  var ddx := target_drift.x - drift.x
  var ddy := target_drift.y - drift.y
  if ddx * ddx + ddy * ddy > 1e-8:
    var alpha := 1. - exp(-dt * 4.)
    drift.x += ddx * alpha
    drift.y += ddy * alpha
  else:
    drift = target_drift
  var land := rebound > 0. and rebound <= delta
  if rebound > 0.:
    rebound = maxf(0.,rebound-delta)
  if land:
    hit(Vector2(-86.,-9.),1.18)
    hit(Vector2(49.,-7.),1.)
    if frame:
      hit(Vector2(130.,190.),1.1)
      hit(Vector2(-124.,196.),.94)
  var has_impulse := not impulse.is_zero_approx()
  var coasting := not land and not has_impulse
  if not coasting:
    _sleeping = false
  var count := 0 if (coasting and _sleeping) else ceili(dt/STEP)
  if count:
    if _rim_stale and frame:
      _sync_idle_orbit()
    var h := dt / count
    var any_active := false
    var r_arr := rates
    var s_arr := shifts
    var iw := _inertia_weights
    var sk := _spin_kicks
    var imp_x := impulse.x
    var imp_y := impulse.y
    var imp_z := impulse.z
    if art:
      var h_arr := homes
      var bx_arr := _art_bounds_x
      var by_arr := _art_bounds_y
      var ox_origin := ORIGIN.x
      var oy_origin := ORIGIN.y
      for i in Parts.COUNT:
        var speed := r_arr[i]
        var offset := s_arr[i]
        var sx := speed.x
        var sy := speed.y
        var sz := speed.z
        var ox := offset.x
        var oy := offset.y
        var oz := offset.z
        if coasting and (sx*sx + sy*sy + sz*sz) < .0004 and (ox*ox + oy*oy + oz*oz) < .0001:
          continue
        any_active = true
        var home := h_arr[i]
        if has_impulse:
          var inertia := iw[i]
          sx += (imp_x - home.y * imp_z) * inertia
          sy += (imp_y + home.x * imp_z) * inertia
          sz += (imp_z + imp_x * sk[i]) * inertia
        if land:
          sx += 18.*cos(i*2.)
          sy += -96.-home.z*2.
          sz += sin(i*3.)*2.7
        var sh := (56. if i == SCREW else 83.) * h
        var dh := (6.4 if i == SCREW else 8.6) * h
        var ts2 := sx * sx + sy * sy
        if ts2 > 104976.:
          var scale_v := 324. / sqrt(ts2)
          sx *= scale_v
          sy *= scale_v
        sz = clampf(sz, -15., 15.)
        for sub in count:
          sx -= ox * sh + sx * dh
          sy -= oy * sh + sy * dh
          sz -= oz * sh + sz * dh
          ox += sx * h
          oy += sy * h
          oz += sz * h
        var bx := bx_arr[i]
        var by := by_arr[i]
        var px := home.x + ox - ox_origin
        var py := home.y + oy - oy_origin
        if absf(px) > bx or absf(py) > by:
          var ex := clampf(px, -bx, bx)
          var ey := clampf(py, -by, by)
          var nx := px - ex
          var ny := py - ey
          var nlen := sqrt(nx * nx + ny * ny)
          if nlen > 0.:
            nx /= nlen
            ny /= nlen
          var incident := sx * nx + sy * ny
          if incident > 0.:
            sx -= nx * incident * 1.53
            sy -= ny * incident * 1.53
            if incident > 57. and clock > shake_at:
              hit(Vector2(ox_origin + ex + nx * home.z * .53, oy_origin + ey + ny * home.z * .53), .9)
              shake_at = clock + .045
          ox -= px - ex
          oy -= py - ey
        s_arr[i] = Vector3(ox, oy, oz)
        r_arr[i] = Vector3(sx, sy, sz)
    if frame:
      var b_arr := _border
      var need_home := land or (has_impulse and imp_z != 0.)
      var rsh := 83. * h
      var rdh := 8.6 * h
      for j in Rocks.PIECES:
        var i := Parts.COUNT + j
        var speed := r_arr[i]
        var offset := s_arr[i]
        var sx := speed.x
        var sy := speed.y
        var sz := speed.z
        var ox := offset.x
        var oy := offset.y
        var oz := offset.z
        if coasting and (sx*sx + sy*sy + sz*sz) < .0004 and (ox*ox + oy*oy + oz*oz) < .0001:
          continue
        any_active = true
        if has_impulse:
          var inertia := iw[i]
          if need_home:
            var home := b_arr[j]
            sx += (imp_x - home.y * imp_z) * inertia
            sy += (imp_y + home.x * imp_z) * inertia
          else:
            sx += imp_x * inertia
            sy += imp_y * inertia
          sz += (imp_z + imp_x * sk[i]) * inertia
        if land:
          sx += 18.*cos(i*2.)
          sy += -96.-b_arr[j].z*2.
          sz += sin(i*3.)*2.7
        var ts2 := sx * sx + sy * sy
        if ts2 > 104976.:
          var scale_v := 324. / sqrt(ts2)
          sx *= scale_v
          sy *= scale_v
        sz = clampf(sz, -15., 15.)
        for sub in count:
          sx -= ox * rsh + sx * rdh
          sy -= oy * rsh + sy * rdh
          sz -= oz * rsh + sz * rdh
          ox += sx * h
          oy += sy * h
          oz += sz * h
        s_arr[i] = Vector3(ox, oy, oz)
        r_arr[i] = Vector3(sx, sy, sz)
    if coasting and not any_active and art and frame:
      _sleeping = true
      shifts.fill(Vector3.ZERO)
      rates.fill(Vector3.ZERO)
  _pose(art,frame)

func _pose(art := true, frame := true) -> void:
  var time := clock + variant
  flare = 0.0 if clock >= .54 else smoothstep(.03,.19,clock)*(1.-smoothstep(.21,.54,clock))
  heat = minf(1.35,.19+.086*cos(time*2.7)+.76*lift+.95*exp(-maxf(0.,clock-.32)*2.15)+shock)
  gpu_idle = _sleeping and clock >= 1.9 and lift == 0.0
  if gpu_idle:
    if art:
      _bodies_stale = true
    if frame:
      _orbit_idle()
    return
  if art:
    _bodies_stale = false
    var amp_speck := 3.7 + 4.9 * lift
    var amp_big := amp_speck * .52
    var lift_scale := .075 * lift
    var has_lift := lift > 0.
    var dx_big := drift.x * (0.52 * 3.6 - 0.8)
    var dy_big := drift.y * (0.52 * 3.6 - 0.8)
    var dx_speck := drift.x * (3.6 - 0.8)
    var dy_speck := drift.y * (3.6 - 0.8)
    var spin_amp := .058 + .15 * lift
    var scale_big := 1. + .52 * lift * .14
    var scale_speck := 1. + lift * .14
    var entering := clock < .474
    var screw_spin := .105 * sin(time * .93 + tumble) - .24 * lift
    var h_arr := homes
    var b_arr := _bodies
    var s_arr := shifts
    var ap := _art_phase
    var ar := _art_rate
    var asr := _art_spin_rate
    var asin_arr := _art_sin
    var acos_arr := _art_cos
    var aea := _art_entry_a
    var aeb := _art_entry_b
    var ox_origin := ORIGIN.x
    var oy_origin := ORIGIN.y
    var ef_x := entry_from.x
    var ef_y := entry_from.y
    var c_val := clock
    var t_val := tumble
    for i in Parts.CHIP:
      var base := h_arr[i]
      var angle := c_val * ar[i] + ap[i] + t_val
      var px := base.x + cos(angle) * amp_big
      var py := base.y + sin(angle * .81) * amp_big
      if has_lift:
        px += (px - ox_origin) * lift_scale
        py += (py - oy_origin) * lift_scale
      px += dx_big
      py += dy_big
      var spin := screw_spin if i == SCREW else spin_amp * sin(angle)
      if entering:
        var entry := 1. - smoothstep(aea[i], aeb[i], c_val)
        if entry > 0.:
          px += (ef_x + acos_arr[i] * 28.) * entry
          py += (ef_y + asin_arr[i] * 28.) * entry
          spin += entry * 1.42 * acos_arr[i]
      var sh := s_arr[i]
      b_arr[i] = Vector4(px + sh.x, py + sh.y, spin + sh.z, base.z * scale_big)
    for i in range(Parts.CHIP, Parts.COUNT):
      var base := h_arr[i]
      var phase := ap[i]
      var angle := c_val * ar[i] + phase + t_val
      var px := base.x + cos(angle) * amp_speck
      var py := base.y + sin(angle * .81) * amp_speck
      if has_lift:
        px += (px - ox_origin) * lift_scale
        py += (py - oy_origin) * lift_scale
      px += dx_speck
      py += dy_speck
      var spin := phase + c_val * asr[i] + t_val * asin_arr[i]
      if entering:
        var entry := 1. - smoothstep(aea[i], aeb[i], c_val)
        if entry > 0.:
          px += (ef_x + acos_arr[i] * 28.) * entry
          py += (ef_y + asin_arr[i] * 28.) * entry
          spin += entry * 1.42 * acos_arr[i]
      var sh := s_arr[i]
      b_arr[i] = Vector4(px + sh.x, py + sh.y, spin + sh.z, base.z * scale_speck)
  if frame:
    _orbit()

func _sync_idle_art() -> void:
  _bodies_stale = false
  var time := clock + variant
  var dx_big := drift.x * (0.52 * 3.6 - 0.8)
  var dy_big := drift.y * (0.52 * 3.6 - 0.8)
  var dx_speck := drift.x * (3.6 - 0.8)
  var dy_speck := drift.y * (3.6 - 0.8)
  var screw_spin := .105 * sin(time * .93 + tumble)
  var h_arr := homes
  var b_arr := _bodies
  var ap := _art_phase
  var ar := _art_rate
  var asr := _art_spin_rate
  var asin_arr := _art_sin
  var c_val := clock
  var t_val := tumble
  for i in Parts.CHIP:
    var base := h_arr[i]
    var angle := c_val * ar[i] + ap[i] + t_val
    var px := base.x + cos(angle) * 1.924 + dx_big
    var py := base.y + sin(angle * .81) * 1.924 + dy_big
    var spin := screw_spin if i == SCREW else .058 * sin(angle)
    b_arr[i] = Vector4(px, py, spin, base.z)
  for i in range(Parts.CHIP, Parts.COUNT):
    var base := h_arr[i]
    var phase := ap[i]
    var angle := c_val * ar[i] + phase + t_val
    var px := base.x + cos(angle) * 3.7 + dx_speck
    var py := base.y + sin(angle * .81) * 3.7 + dy_speck
    var spin := phase + c_val * asr[i] + t_val * asin_arr[i]
    b_arr[i] = Vector4(px, py, spin, base.z)

func _sync_idle_orbit() -> void:
  _rim_stale = false
  var op := orbit_phase
  var orbit_tau := op * TAU
  var orbit_tau2 := orbit_tau * 2.
  var heat_base := .29 + .63 * heat
  var rates_tbl := Rocks.orbit_rate
  var offsets_tbl := Rocks.orbit_offset
  var scales_tbl := Rocks.orbit_scale
  var c0x := Rocks.seg_c0x
  var c1x := Rocks.seg_c1x
  var c2x := Rocks.seg_c2x
  var c3x := Rocks.seg_c3x
  var c0y := Rocks.seg_c0y
  var c1y := Rocks.seg_c1y
  var c2y := Rocks.seg_c2y
  var c3y := Rocks.seg_c3y
  var c0z := Rocks.seg_c0z
  var c1z := Rocks.seg_c1z
  var c2z := Rocks.seg_c2z
  var c3z := Rocks.seg_c3z
  var b_arr := _border
  var rim_arr := _rim
  var ax_arr := _axes
  for j in Rocks.PIECES:
    var t := op * rates_tbl[j] + offsets_tbl[j]
    var u := fposmod(t + .017 * sin(t * TAU - .39) + .00647, 1.) * 9.
    var n := mini(floori(u), 8)
    var f := u - n
    var sc := scales_tbl[j]
    var cx := (c0x[n] + f * (c1x[n] + f * (c2x[n] + f * c3x[n]))) * sc
    var cy := (c0y[n] + f * (c1y[n] + f * (c2y[n] + f * c3y[n]))) * sc
    var cz := (c0z[n] + f * (c1z[n] + f * (c2z[n] + f * c3z[n]))) * sc
    var tx := c1x[n] + f * (2. * c2x[n] + f * (3. * c3x[n]))
    var ty := c1y[n] + f * (2. * c2y[n] + f * (3. * c3y[n]))
    var tlen2 := tx * tx + ty * ty
    if tlen2 > 1e-10:
      var inv_t := 1. / sqrt(tlen2)
      tx *= inv_t
      ty *= inv_t
    else:
      tx = 0.
      ty = 1.
    var base_r := b_arr[j].z
    var hot := clampf(heat_base + .16 * sin(orbit_tau2 + j * .79), .13, 1.25)
    var spin := orbit_tau * (2 + j % 3) + j * .95
    var radius := base_r * (1. + cz * .0014)
    b_arr[j] = Vector3(cx, cy, base_r)
    rim_arr[j] = Vector4(cx, cy, spin, radius)
    ax_arr[j] = Vector4(tx, ty, cz, hot)
  meteor_pos = Vector2(rim_arr[0].x, rim_arr[0].y)

func sync_idle() -> void:
  if _bodies_stale:
    _sync_idle_art()
  if _rim_stale:
    _sync_idle_orbit()

func _orbit_idle() -> void:
  var op := clock / Rocks.PERIOD + variant * .047
  orbit_phase = op
  _rim_stale = true
  # Always compute meteor (j=0) for damage/steam shader uniforms.
  var c0x := Rocks.seg_c0x
  var c1x := Rocks.seg_c1x
  var c2x := Rocks.seg_c2x
  var c3x := Rocks.seg_c3x
  var c0y := Rocks.seg_c0y
  var c1y := Rocks.seg_c1y
  var c2y := Rocks.seg_c2y
  var c3y := Rocks.seg_c3y
  var u0 := fposmod(op + .017 * sin(op * TAU - .39) + .00647, 1.) * 9.
  var n0 := mini(floori(u0), 8)
  var f0 := u0 - n0
  var m_x := c0x[n0] + f0 * (c1x[n0] + f0 * (c2x[n0] + f0 * c3x[n0]))
  var m_y := c0y[n0] + f0 * (c1y[n0] + f0 * (c2y[n0] + f0 * c3y[n0]))
  meteor_pos = Vector2(m_x, m_y)
  if clock - sample_time >= .021:
    newest = (newest + 1) % Rocks.LENGTH
    sample_time = clock
    traces_dirty = true
    var c0z := Rocks.seg_c0z
    var c1z := Rocks.seg_c1z
    var c2z := Rocks.seg_c2z
    var c3z := Rocks.seg_c3z
    var m_z := c0z[n0] + f0 * (c1z[n0] + f0 * (c2z[n0] + f0 * c3z[n0]))
    var tr := traces
    var prev_idx := (newest + Rocks.LENGTH - 1) % Rocks.LENGTH
    var pt0 := Vector4(m_x, m_y, m_z, 1.)
    if tr[newest].w == 0. and tr[prev_idx].w == 0.:
      for k in Rocks.LENGTH:
        tr[k] = pt0
    tr[newest] = pt0
    var offsets_tbl := Rocks.orbit_offset
    var scales_tbl := Rocks.orbit_scale
    for i in range(1, Rocks.TAILS.size()):
      var j: int = Rocks.TAILS[i]
      var t := op + offsets_tbl[j]
      var u := fposmod(t + .017 * sin(t * TAU - .39) + .00647, 1.) * 9.
      var n := mini(floori(u), 8)
      var f := u - n
      var sc := scales_tbl[j]
      var px := (c0x[n] + f * (c1x[n] + f * (c2x[n] + f * c3x[n]))) * sc
      var py := (c0y[n] + f * (c1y[n] + f * (c2y[n] + f * c3y[n]))) * sc
      var pz := (c0z[n] + f * (c1z[n] + f * (c2z[n] + f * c3z[n]))) * sc
      var pt := Vector4(px, py, pz, 1.)
      var at := i * Rocks.LENGTH
      if tr[at + newest].w == 0. and tr[at + prev_idx].w == 0.:
        for k in Rocks.LENGTH:
          tr[at + k] = pt
      tr[at + newest] = pt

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
  var was_stale := _rim_stale
  _rim_stale = false
  var settled := clock >= 1.9
  var shift_in := 1.0 if settled else smoothstep(.42,1.9,clock)
  orbit_phase = clock/Rocks.PERIOD + .017*lift + shift_in*variant*.047
  var record := clock-sample_time >= .021
  if record:
    newest = (newest+1)%Rocks.LENGTH
    sample_time = clock
    traces_dirty = true
  var op := orbit_phase
  var orbit_tau := op * TAU
  var orbit_tau2 := orbit_tau * 2.
  var lift_expand := 1. + lift * .023
  var heat_base := .29 + .63 * heat
  var rates_tbl := Rocks.orbit_rate
  var offsets_tbl := Rocks.orbit_offset
  var scales_tbl := Rocks.orbit_scale
  var c0x := Rocks.seg_c0x
  var c1x := Rocks.seg_c1x
  var c2x := Rocks.seg_c2x
  var c3x := Rocks.seg_c3x
  var c0y := Rocks.seg_c0y
  var c1y := Rocks.seg_c1y
  var c2y := Rocks.seg_c2y
  var c3y := Rocks.seg_c3y
  var c0z := Rocks.seg_c0z
  var c1z := Rocks.seg_c1z
  var c2z := Rocks.seg_c2z
  var c3z := Rocks.seg_c3z
  var b_arr := _border
  var rim_arr := _rim
  var ax_arr := _axes
  var s_arr := shifts
  for j in Rocks.PIECES:
    var base_r := b_arr[j].z
    var shift := s_arr[Parts.COUNT+j]
    var px: float
    var py: float
    var pz: float
    var dtx := 0.
    var dty := 1.
    if settled:
      var t := op * rates_tbl[j] + offsets_tbl[j]
      var u := fposmod(t + .017 * sin(t * TAU - .39) + .00647, 1.) * 9.
      var n := mini(floori(u), 8)
      var f := u - n
      var sc := scales_tbl[j]
      px = (c0x[n] + f * (c1x[n] + f * (c2x[n] + f * c3x[n]))) * sc
      py = (c0y[n] + f * (c1y[n] + f * (c2y[n] + f * c3y[n]))) * sc
      pz = (c0z[n] + f * (c1z[n] + f * (c2z[n] + f * c3z[n]))) * sc
      if was_stale:
        dtx = c1x[n] + f * (2. * c2x[n] + f * (3. * c3x[n]))
        dty = c1y[n] + f * (2. * c2y[n] + f * (3. * c3y[n]))
    else:
      var pos := Rocks.position(j,clock,op,variant)
      px = pos.x
      py = pos.y
      pz = pos.z
    var cx := px * lift_expand
    var cy := py * lift_expand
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
    var tx: float
    var ty: float
    if was_stale and settled:
      tx = dtx
      ty = dty
    else:
      var current := rim_arr[j]
      tx = cx - current.x
      ty = cy - current.y
    var tlen2 := tx * tx + ty * ty
    if tlen2 < .0001:
      var prev_ax := ax_arr[j]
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
    var radius := base_r * (1. + pz * .0014)
    if not settled:
      if j==2:
        radius *= 1.+.88*(1.-smoothstep(.18,.57,clock))
      if j>=9:
        var source := 0 if j<13 else (1 if j<15 else 2)
        radius *= smoothstep(.0,.066,clock-Rocks.HITS[source])
      else:
        radius *= smoothstep(.0,.105,clock)
    b_arr[j] = Vector3(cx,cy,base_r)
    rim_arr[j] = Vector4(cx,cy,spin,radius)
    ax_arr[j] = Vector4(tx,ty,pz,hot)
  meteor_pos = Vector2(rim_arr[0].x, rim_arr[0].y)
  if record:
    var tr := traces
    var prev_idx := (newest+Rocks.LENGTH-1)%Rocks.LENGTH
    for i in Rocks.TAILS.size():
      var j: int = Rocks.TAILS[i]
      var point := Vector4(rim_arr[j].x,rim_arr[j].y,ax_arr[j].z,1.)
      var at := i*Rocks.LENGTH
      if tr[at+newest].w==0. and tr[at+prev_idx].w==0.:
        for k in Rocks.LENGTH:
          tr[at+k] = point
      tr[at+newest] = point
