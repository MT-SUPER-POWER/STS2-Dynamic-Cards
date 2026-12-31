extends RefCounted

# Nominal local v0.115.0 path with no damage modifiers or other turn-end
# effects. All times are relative to lifting the card, never to a VFX callback.
const Mirror := preload("res://previewCode/bad_luck/silver_mirror.gd")
# CardPileCmd.AppendPileLerpTween runs movement and scale in parallel.
# CardPileCmd.Add awaits the whole tween before BadLuck's fixed Cmd.Wait.
const SCALE_TIME := .25
const WAIT := .25
const HIT := SCALE_TIME + WAIT
const FRACTURED := .27 # time for the longest cut through the lower text
const RELEASE := .20  # first visible gaps in the standalone glass animation
const HP := 80
const LOSS := 13
const SCALE := .8
enum Mode { NORMAL, FAST, EXHAUST }

# Show the selected card clear of the fan before simulating hand exhaust.
# Only the second interval models NCardExhaustQuickVfx's anticipation.
const SELECT_TIME := .20
const QUICK_TIME := .20
const DROP := SELECT_TIME + QUICK_TIME
const RAISE := 316.
const RAISED_SCALE := 1.05

# A fixed sample from NCardFlyVfx._Ready's ranges. Integrating the speed
# analytically keeps scrubbing and low FPS independent of game RNG.
const SPEED := 1.175
const ACCEL := 2.25
const DISTANCE := 1.375
const ARC := 750.
const FLIGHT := (sqrt(SPEED*SPEED + 2.*ACCEL*DISTANCE)-SPEED)/ACCEL

var mode := Mode.NORMAL
var fast: bool:
  get: return mode == Mode.FAST
var exhaust: bool:
  get: return mode == Mode.EXHAUST
var time := -1.
var raised := .0 # selection at rest, held as the starting pose during playback

func lift_time() -> float:
  if exhaust:
    return SELECT_TIME
  return .1 if fast else .25

func discard_time() -> float:
  # CreatureCmd.Damage ends with CustomScaledWait(.1, .2). This is
  # independent of how many shards are still moving in the play area.
  return HIT + (.1 if fast else .2)

func arrival_time() -> float:
  return discard_time()+FLIGHT

func end_time() -> float:
  return DROP+Mirror.GONE-RELEASE if exhaust else arrival_time()

func health() -> int:
  return HP-LOSS if not exhaust and time >= HIT else HP

func pile_count() -> int:
  return 1 if not exhaust and time >= arrival_time() else 0

func play_position(size: Vector2) -> Vector2:
  return size*.5 + Vector2.UP*100.

func discard_position(size: Vector2) -> Vector2:
  return size-Vector2(54.,55.)

func fraction(t: float) -> float:
  if exhaust:
    return .0
  var s := maxf(t-discard_time(), .0)
  return clampf((SPEED*s + .5*ACCEL*s*s)/DISTANCE, .0, 1.)

func arc_point(size: Vector2, u: float) -> Vector2:
  var p := play_position(size).lerp(discard_position(size),u)
  p.y -= 2.*ARC*u*(1.-u)
  return p

func paper_position(size: Vector2) -> Vector2:
  var origin := Vector2(size.x*.5,size.y-50.-RAISE*raised)
  if exhaust:
    return origin + Vector2.UP*RAISE*(1.-raised)*cubic(time/SELECT_TIME)
  if time >= discard_time():
    return arc_point(size, fraction(time))
  return origin.lerp(play_position(size), cubic(time/lift_time()))

func paper_scale() -> float:
  var start := lerpf(SCALE,RAISED_SCALE,raised)
  if time < .0:
    return start
  if exhaust:
    return lerpf(start,RAISED_SCALE,cubic(time/SELECT_TIME))
  if time >= arrival_time():
    return SCALE*.1*(1.-smoothstep(.0,.08,time-arrival_time()))
  if time >= discard_time():
    return SCALE*lerpf(1.,.1,minf(1.,fraction(time)*3.))
  return lerpf(1.,SCALE,cubic(time/SCALE_TIME))

func glass_scale() -> float:
  if exhaust:
    return paper_scale()
  if time >= discard_time():
    return SCALE # individual pieces now control their own depth and size
  # Blend the holder scale into the play tween without a one-frame pop.
  return lerpf(lerpf(SCALE,RAISED_SCALE,raised),paper_scale(),smoothstep(.0,.065,time))

func paper_angle(size: Vector2) -> float:
  if exhaust or time <= discard_time():
    return .0
  var u := fraction(time)
  var velocity := discard_position(size)-play_position(size)
  velocity.y -= 2.*ARC*(1.-2.*u-.05/DISTANCE)
  return (velocity.angle()+PI*.5)*(1.-exp(-12.*(time-discard_time())))

# The portrait opens before the rim. Both have finished at the instant
# of damage, or at the end of anticipation for hand exhaust.
func print_clock() -> float:
  if time < .0:
    return -1.
  var lift := SELECT_TIME if exhaust else SCALE_TIME
  var wait := QUICK_TIME if exhaust else WAIT
  if time < lift:
    return Mirror.CONTACT * time/lift
  return Mirror.CONTACT + minf(1., (time-lift)/wait)*(Mirror.PortraitCracks.DURATION+FRACTURED)

func fall_clock() -> float:
  if time < (DROP if exhaust else HIT):
    return minf(.035, print_clock()-Mirror.SPREAD)
  if time >= end_time():
    return Mirror.GONE
  if exhaust:
    return RELEASE+time-DROP
  return lerpf(RELEASE,Mirror.GONE,(time-HIT)/(arrival_time()-HIT))

func pile_path(size: Vector2) -> Vector4:
  if exhaust or time < HIT or time >= arrival_time():
    return Vector4.ZERO
  var delta := (discard_position(size)-play_position(size))/SCALE
  return Vector4(delta.x,delta.y,2.*ARC/SCALE,fraction(time))

func split() -> float:
  return .0 if exhaust else clampf((time-HIT)/(discard_time()-HIT),.0,1.)

# Two damped responses to the cubic lift. The chips interpolate by mass.
# Closed form so stepping backwards reproduces the same overshoot.
func inertia(size: Vector2) -> Vector2:
  var impact := DROP if exhaust else HIT
  if time <= .0 or time >= impact:
    return Vector2.ZERO
  var height := (RAISE if exhaust else size.y-50.-play_position(size).y) - RAISE*raised
  var settle := 1.-smoothstep(impact-.12,impact,time)
  return recoil(time,lift_time(),height)*settle/glass_scale()

static func recoil(t: float, duration: float, height: float) -> Vector2:
  var speed := 1.-smoothstep(.10,.25,duration)
  var light := _spring(t,duration,13.3+4.65*speed,.615,.123-.019*speed)
  var heavy := _spring(t,duration,10.1+4.65*speed,.535,.197-.019*speed)
  return Vector2(light,heavy)*height

static func _spring(t: float, duration: float, omega: float, damping: float, gain: float) -> float:
  var d := omega*damping
  var b := omega*sqrt(1.-damping*damping)
  var c := gain*6./(omega*omega*duration*duration)
  var x0 := c*(1.+2.*d/(omega*omega*duration))
  var v0 := (gain*3./duration-c/duration+d*x0)/b
  var s := minf(t,duration)
  var decay := exp(-d*s)
  var cx := cos(b*s)
  var sx := sin(b*s)
  var x := decay*(x0*cx+v0*sx)-x0+c*s/duration
  if t <= duration:
    return x
  var v := decay*((v0*b-d*x0)*cx-(x0*b+d*v0)*sx)+c/duration
  var r := t-duration
  return exp(-d*r)*(x*cos(b*r)+(v+d*x)/b*sin(b*r))

func neighbor_position(size: Vector2, index: int) -> Vector2:
  # HandPosHelper positions for five and four cards; the active holders
  # close the gap while the hand is being disabled.
  var direction := -1. if index < 2 else 1.
  var far := index == 0 or index == 3
  var start := Vector2(340.*direction,10.) if far else Vector2(170.*direction,-30.)
  var end := Vector2(240.*direction,-25.) if far else Vector2(80.*direction,-50.)
  var shift := start.lerp(end,1.-exp(-7.*maxf(.0,time-(DROP if exhaust else .0))))
  var lower := .0 if exhaust else 100.*cubic(time/.2)
  return Vector2(size.x*.5,size.y+lower) + shift

static func cubic(x: float) -> float:
  return 1.-pow(1.-clampf(x,.0,1.),3.)
