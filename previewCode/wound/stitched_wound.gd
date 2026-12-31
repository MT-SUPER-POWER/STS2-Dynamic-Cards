extends Node2D

# Preview only. The centre knot fails first, followed by the upper left
# and lower right. Only a new draw releases a knot.
const Dressing := preload("dressing.gd")
const Print := preload("res://preview/wound/closed_cut.gdshader")
const Cord := preload("res://preview/wound/cord.gdshader")
const Linen := preload("res://preview/wound/linen.gdshader")
const ORDER := [1, 0, 2]
const SNAP := .265
const SEAL := .32
const QUIET := 2.
const START := Vector2(-103.,-139.)
const END := Vector2(100.,-21.)
var surface: TextureRect
var original: Texture2D
var original_material: Material
var art := ShaderMaterial.new()
var cords := ShaderMaterial.new()
var cloth := ShaderMaterial.new()
var stage := 1
var cut_age := QUIET
var hurt_age := QUIET
var hurt_by_touch := false
var healing := false
var scar := 0.
var tension := Vector3.ONE
var gaps := Vector3.ZERO
var stain := 0.
var _wound: Texture2D
var _touching := false
var _contact := .5
var _arrival := false
var _breaking := -1
var _pull_from := Vector3.ZERO
var _tint_from := 0.
var _last_position := Vector2.INF
var _velocity := .0
var _speed := .0
var _swing := .0
var _strain := .0

func bind(target: TextureRect) -> void:
  surface = target
  original = target.texture
  original_material = target.material
  _wound = load("res://images/packed/card_portraits/status/wound.png")
  art.shader = Print
  cords.shader = Cord
  cloth.shader = Linen
  cloth.set_shader_parameter("grain", load("res://images/vfx/noise_cloud_seamless.png"))
  var fibre := MeshInstance2D.new()
  fibre.mesh = Dressing.thread_mesh()
  fibre.material = cords
  add_child(fibre)
  var linen := MeshInstance2D.new()
  linen.mesh = Dressing.cloth_mesh()
  linen.material = cloth
  add_child(linen)

func restore(draws: int) -> void:
  stage = clampi(draws, 1, 4)
  cut_age = QUIET
  hurt_age = QUIET
  hurt_by_touch = false
  healing = false
  scar = .0
  _arrival = false
  _breaking = -1
  _touching = false
  _last_position = Vector2.INF
  _velocity = .0
  _speed = .0
  _swing = .0
  _strain = .0
  gaps = Vector3.ZERO
  for i in stage - 1:
    gaps[ORDER[i]] = 1.
  stain = _wet(stage)

func cut(draws: int) -> void:
  restore(draws)
  cut_age = .0
  _arrival = stage == 1
  if stage > 1:
    _breaking = ORDER[stage - 2]
    gaps[_breaking] = 0.
    stain = _wet(stage-1)

func reopen() -> void:
  # Later draws still pull the open cut, but cannot break a fourth stitch.
  restore(4)
  cut_age = .0

func hurt() -> void:
  if not healing:
    hurt_by_touch = false
    hurt_age = .0

func heal() -> void:
  if healing:
    return
  _pull_from = gaps
  _tint_from = stain
  healing = true
  hurt_age = QUIET
  cut_age = QUIET

func _wet(count: int) -> float:
  return [.0, .0, .11, .61, 1.][count]

func _touch(point: Vector2) -> void:
  var at := Geometry2D.get_closest_point_to_segment(point, START, END)
  var distance := at.distance_to(point)
  if distance > 27.:
    _touching = false
  elif distance < 18. and not _touching:
    _touching = true
    if hurt_age > .33:
      hurt()
      hurt_by_touch = true
      _contact = START.distance_to(at) / START.distance_to(END)

func _inertia(dt: float) -> void:
  var pin := global_position
  var distance := pin.x - _last_position.x
  _last_position = pin
  if dt <= .0 or dt > .095 or absf(distance) > 74.:
    _velocity = .0
    _speed = .0
    _swing = .0
    _strain = .0
    return
  var speed := distance / (maxf(.4,global_scale.x)*dt)
  var impulse := clampf(speed-_velocity,-710.,710.)
  _velocity = speed
  _strain = maxf(_strain*exp(-dt*11.), smoothstep(85.,640.,absf(impulse)))
  _speed -= impulse*.35
  var steps := ceili(dt*120.)
  var tick := dt / steps
  for i in steps:
    _speed = (_speed - _swing * (285.*tick)) * exp(-10.*tick)
    _swing = clampf(_swing + _speed*tick, -14.,14.)

func present(clock: float, dt: float, enabled: bool, pointer := Vector2.INF) -> void:
  visible = enabled
  if (surface.material == art) != enabled:
    surface.texture = _wound if enabled else original
    surface.material = art if enabled else original_material
  if not enabled:
    return
  cut_age = minf(QUIET,cut_age+dt)
  hurt_age = minf(QUIET,hurt_age+dt)
  _inertia(dt)
  if healing:
    scar = minf(1.,scar+dt/SEAL)
  elif not is_zero_approx(global_transform.determinant()):
    _touch(pointer if pointer.is_finite() else get_local_mouse_position())

  var cycle := fposmod(clock*(.72+.047*stage),1.)
  var beat := smoothstep(.025,.1,cycle)*(1.-smoothstep(.1,.208,cycle))
  beat += .61*smoothstep(.209,.267,cycle)*(1.-smoothstep(.267,.41,cycle))
  var flinch := (1.-smoothstep(.025,.36,hurt_age))
  var recoil := sin(hurt_age*37.)*flinch
  var hit := maxf(flinch,_strain*.7)
  var ages := Vector3.ONE*QUIET
  var pull := smoothstep(.0,.15,cut_age)*(1.-smoothstep(.21,.48,cut_age))
  var spring := maxf(.0,cut_age-SNAP)
  var slam := exp(-spring*9.)*sin(spring*26.) if _breaking >= 0 else .0
  if _breaking >= 0 and not healing:
    gaps[_breaking] = smoothstep(.0,.079,spring)
    ages[_breaking] = spring
    stain = lerpf(_wet(stage-1),_wet(stage),smoothstep(.055,.89,spring))
  if healing:
    gaps = _pull_from * (1.-smoothstep(.0,.55,scar))
    stain = _tint_from * (1.-smoothstep(.15,.88,scar))
  for i in 3:
    var focus := 1.-smoothstep(.02,.48,absf(_contact - (.23+.27*i))) if hurt_by_touch else 1.
    var tug := .77 + beat*.145 + pull*.32 + hit*(.17+.43*focus)
    if _arrival:
      var t: float = cut_age - [.112,.023,.199][i]
      var fall := maxf(.0,t-.151)
      tug *= .09 + smoothstep(.0,.151,t) * (.91+.36*exp(-fall*11.)*cos(fall*31.))
    if i == _breaking:
      tug += .4 * pull
    if healing:
      tug = lerpf(.76,1.46,smoothstep(.02,.56,scar))
    tension[i] = maxf(.0,tug*(1.-gaps[i]))
  var jolt := (hit+.61*pull+.52*slam)*(1.-scar)
  var lag := _swing + 6.4*recoil + 6.5*slam
  var pressure := Vector4(tension.x,tension.y,tension.z,beat)
  var parted := Vector4(gaps.x,gaps.y,gaps.z,scar)
  var timing := Vector4(ages.x,ages.y,ages.z,cut_age)
  var motion := Vector4(clock,jolt,lag,stain)
  for material in [art,cords,cloth]:
    material.set_shader_parameter("pressure", pressure)
    material.set_shader_parameter("parted", parted)
    material.set_shader_parameter("timing", timing)
    material.set_shader_parameter("motion", motion)
