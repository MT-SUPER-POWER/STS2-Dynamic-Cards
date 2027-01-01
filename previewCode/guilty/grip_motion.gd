extends RefCounted

# A stop is (first touch, last hold, place on the rail, depth of the
# following dip into the mist). The last hold can cross the loop seam.
# As in Wither, loosen first, then move, then take the weight again.
const LOOP := 10.
const Finger := preload("finger_chain.gd")
const STOPS := [
  [Vector4(2.02,3.06,39.,.89),Vector4(5.96,7.07,20.,.94),
    Vector4(9.18,10.26,-5.,.90)],
  [Vector4(.32,1.27,21.,.95),Vector4(4.06,5.08,39.,.47),
    Vector4(6.24,7.05,9.,.77),Vector4(8.45,9.37,-11.,.32)],
  [Vector4(1.03,1.94,24.,.86),Vector4(3.85,4.97,-9.,.55),
    Vector4(6.46,7.18,18.,.93),Vector4(9.18,10.24,-8.,.22)],
  [Vector4(1.01,1.88,6.,.33),Vector4(2.60,3.31,25.,.91),
    Vector4(4.88,5.61,-12.,.48),Vector4(7.01,8.09,20.,.85),
    Vector4(9.45,10.15,-9.,.45)],
]

var age := 0.
var duration := 0.
var place := 0.
var travel := 0.
var drift := 0.
var loose := 0.
var depth := 0.
var pressure := 0.

static func window(t: float, a: float, b: float, c: float, d: float) -> float:
  return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func sample(i: int, clock: float, freedom: float) -> void:
  var stops: Array = STOPS[i]
  var first: Vector4 = stops[0]
  var t := first.x+fposmod(clock-first.x,LOOP)
  var a: Vector4 = stops[-1]
  var b := first + Vector4(LOOP,LOOP,0.,0.)
  for k in range(1,stops.size()):
    if t < stops[k].x:
      a = stops[k-1]
      b = stops[k]
      break
  var span := b.x-a.y
  var progress := clampf((t-a.y)/span,0.,1.)
  var shift := smoothstep(.19,.91,progress)
  # A short hold after unloading gives the last fingertip time to peel.
  loose = window(progress,.0,.36,.66,1.)
  var busy := window(progress,.15,.47,.53,.95)
  # Switch clocks midway through the free flight. Both the previous
  # release and the approaching index probe are then at rest.
  var land := progress > .49
  var stop := b if land else a
  age = t-stop.x
  duration = stop.y-stop.x
  place = stop.z
  travel = lerpf(a.z,b.z,shift)
  drift = (b.z-a.z)/48.*busy
  depth = 1.-a.w*busy
  pressure = window(age,.03,.34,duration-.16,duration+.12)
  if i == 0:
    # The last hand reaches into the light, recoils and loses purchase.
    var open := smoothstep(.61,1.,freedom)
    var reach := window(clock,7.66,8.86,8.97,9.86)
    var slip := window(clock,8.86,9.17,9.28,9.84)
    travel = lerpf(travel,5.*sin(TAU*clock/LOOP)+26.*reach-9.*slip,open)
    pressure = lerpf(pressure,.78*slip,open)
    loose = lerpf(loose,.45+.42*reach,open)
    depth = lerpf(depth,.84+.15*reach-.18*slip,open)
    drift *= 1.-open

# A tap travels from the knuckle towards the nail. Start each digit at a
# different time, then peel the outside fingers off before the palm lifts.
func articulate(f: Finger, hand: int, index: int, order: int, time: float, freedom: float, peel: float) -> void:
  var a := time*TAU/LOOP
  var lag := .044*order
  var t := age-lag
  var phase := 3.*a+.52*sin(2.*a+.47*hand)+1.61*hand-.80*index
  var idle := .5+.5*sin(phase)
  var reach := smoothstep(.65,1.,freedom) if hand == 0 else 0.
  var hold := (1.-peel)*(1.-reach)
  var end := duration-.074*order
  # The pads arrive successively. Pressure continues to build after touch.
  # The outside pads lose friction before the knuckles straighten.
  var peel_early := .125 if index >= 2 else .025
  f.contact = window(t,-.115,.135,end-.115-peel_early,end+.14-peel_early)*hold
  f.pressure = window(t,.05,.29,end-.18,end+.04)*hold
  var root := window(t,-.18,.11,end-.02,end+.19)
  var knuckle := window(t,-.075,.21,end-.12,end+.09)
  var nail := window(t,.01,.31,end-.16,end)
  var free := Vector3(.20+.32*idle,.29+.22*sin(phase-.42),.30+.24*sin(phase-.76))
  var flex := Vector3(lerpf(free.x,.93,root),lerpf(free.y,1.,knuckle),lerpf(free.z,1.,nail))
  var splay := (.28+.52*loose+.13*sin(phase-.3))*(1.-.88*root)
  var curl := .13*idle+.22*loose+.72*nail
  var lift := .085*sin(phase+.34)+loose*(.095+.02*index)
  if index == 4:
    # The thumb closes against the other fingers instead of fanning out.
    f.contact = 0.
    f.bend(Vector3(.14+.65*knuckle,.18+.64*root,.13+.61*nail)*(1.-peel),0.,-.04*lift,0.)
    return
  # A loaded neighbour carries the weight as one pad probes again. Lift
  # through the first joint, let the nail trail, then curl it back in.
  if (hand == 0 and index == 0) or (hand == 1 and index == 1):
    var probe := age/duration
    var raised := window(probe,.29,.49,.54,.78)*(1.-reach)
    var follow := window(probe,.37,.56,.60,.86)*(1.-reach)
    f.contact *= 1.-raised
    lift += .11*raised
    splay += .39*raised
    flex.y *= 1.-.63*raised
    flex.z *= 1.-.80*follow
    curl -= .56*follow
  match hand:
    0:
      # An exploratory curl before the main grip.
      var feel := window(t,-.53,-.34,-.30,-.10) if index < 2 else 0.
      lift -= .10*feel
      curl += .36*feel
      var miss := window(time-lag,8.77,9.07,9.14,9.62)
      flex = flex.lerp(Vector3(.05+.55*miss,.09+.74*miss,.10+.86*miss),reach)
      splay = lerpf(splay,.20+.29*idle-.17*miss,reach)
      curl = lerpf(curl,.08+.68*miss,reach)
    1:
      # Stronger terminal flexion on the rake; the index releases last.
      curl += .08*index/3. + .15*window(t,.28,.48,.52,.72)
      splay *= .57
    2:
      # The open hand brushes the rim rather than closing into a fist.
      var wave := window(age/duration-.085*order,.12,.34,.39,.64)
      flex *= .66-.30*wave
      curl = .60*curl+.19*wave
      splay += .30*(1.-root)+.29*wave
      if index != 1:
        lift += .095*wave
        f.contact *= .75-.58*wave
    3:
      if index < 2:
        # A walking pair: the second pad stays planted as the first lifts.
        var walk := age/duration - .42*index
        var up := window(walk,.02,.37,.39,.77)
        f.contact *= 1.-up
        f.pressure *= 1.-up
        lift += .047*up
        splay += .53*up
        flex.y *= 1.-.44*up
        flex.z *= 1.-.40*window(walk,.11,.48,.49,.82)
        curl += .12*window(walk,.02,.18,.23,.41)-.34*window(walk,.15,.47,.52,.81)
      else:
        f.contact = 0.
        flex = Vector3(.48,.49,.46)+Vector3(.17,.26,.18)*flex
        curl *= .20
        lift *= .25
  var relax := 1.-peel
  f.pressure *= f.contact
  f.bend(flex*relax,splay*relax,lift*relax,clampf(curl,0.,1.)*relax)
