extends RefCounted

# All gusts cross the card from left to right. The interval between puffs,
# the width of the front and the amount of sand it carries vary per card.
const LIMIT := 430.
const PERIODS := [3.15,4.25,3.74]
var passes := PackedVector4Array()
var _key: int

func _init(visual_key := 0) -> void:
  _key = visual_key if visual_key else hash(get_instance_id() ^ Time.get_ticks_usec())
  passes.resize(PERIODS.size())

func unit(lane: int, event: int, property: int) -> float:
  return float(hash(Vector4i(_key,lane,event,property)) & 0xffffff)/16777216.

# A local clock makes pausing, rewinding and switching cost continuous.
# Each packet is (centre x, drift y, width scale, density).
func sample(time: float) -> void:
  for lane in PERIODS.size():
    var cycle: float = PERIODS[lane]
    var tick := time/cycle + unit(lane,-1,0)
    var event := floori(tick)
    # Reserve at least five percent of the cycle on both sides of
    # the reset. Even the fastest pass fades completely before wrapping.
    var start := .05+.05*unit(lane,event,0)
    var span := .64+.21*unit(lane,event,1)
    var u := clampf((tick-event-start)/span,0.,1.)
    var x := lerpf(-LIMIT,LIMIT,u)
    var y := (unit(lane,event,2)-.5)*31. + 5.*sin(4.*u+lane)
    var size := .80+.33*unit(lane,event,3)
    var fade := smoothstep(0.,.18,u)*(1.-smoothstep(.82,1.,u))
    passes[lane] = Vector4(x,y,size,fade*(.64+.36*unit(lane,event,4)))
