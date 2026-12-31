extends Control

# Simulated source, pile and card positions. The impact, streak and real
# card overlays all come from the same resources as the in-game version.
const Impact := preload("res://Sts2DynamicCardsCode/debris/impact.gd")
const CAPACITY := 10
const HIT := 1.28
const FIRST := HIT+.195
const STEP := Impact.STEP
const PEAK := Impact.PEAK
const SETTLED := FIRST+(CAPACITY-1)*STEP+.42

var source: Control
var pile := Sprite2D.new()
var caption: Label
var impact := Impact.new()
var target := Vector2.ZERO
var direction := Vector2.ZERO
var age := -HIT

func bind(stage) -> void:
  mouse_filter = MOUSE_FILTER_IGNORE
  source = stage.make_card(self,"crash_landing")
  pile.texture = load("res://images/packed/combat_ui/draw_pile.png")
  add_child(pile)
  caption = stage.make_label(24,Color("ffe1ad"))
  caption.reparent(self,false)
  caption.text = "抽牌堆"
  caption.size = Vector2(158,44)
  caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
  add_child(impact)
  impact.relay.z_index = 16

func center(index: float, count: int) -> Vector2:
  var x := index - (count - 1)*.5
  var spacing := minf(202.,(size.x-551.)/maxf(1.,count-1.))
  return size*.5 + Vector2(41.+x*spacing,21.+x*x*3.6)

func present(clock: float, area: Vector2, enabled: bool) -> void:
  size = area
  age = clock-HIT
  target = Vector2(163.,size.y-238.)
  direction = Vector2(-1.07,1.).normalized()
  # Small local recoil at contact. Never move the viewport or cursor.
  var bump := Vector2(sin(age*111.),cos(age*89.))*14.*exp(-maxf(.0,age)*11.) if age>=0. and enabled else Vector2.ZERO
  var site := target+bump
  var recover := smoothstep(1.96,2.4,age)
  var pile_scale := 1. if age<0. or not enabled else 1.-smoothstep(.0,.115,age)+recover
  pile.position = site+Vector2(0,8.)
  pile.rotation = -.08*(1.-pile_scale)
  pile.scale = Vector2.ONE*(.95*pile_scale+.024*cos(clock*2.8))
  pile.visible = pile_scale>.04
  pile.modulate.a = pile_scale
  caption.position = site+Vector2(0,112)-caption.size*.5
  caption.modulate.a = pile_scale
  source.visible = clock < .94
  if source.visible:
    var lift := 1.-pow(1.-minf(1.,clock/.33),3.)
    var play := smoothstep(.6,.94,clock)
    source.position = size*.5 + Vector2(-71.*(1.-lift)+play*239.,185.-lift*229.-play*184.)
    source.rotation = -.13*(1.-lift)+.20*play
    source.scale = Vector2.ONE*(.86+lift*.42-.63*play)
    source.modulate = Color(1.+play,1.+.44*play,1.,1.-play)
  impact.visible = enabled
  if enabled:
    var distance := minf(.0,age)*(2510.+age*951.)
    impact.present(age,site,direction,distance,1.)
  _relay(clock,enabled)

func _relay(clock: float, enabled: bool) -> void:
  var elapsed := clock-FIRST
  var wave := (elapsed-PEAK)/STEP
  var last := float(CAPACITY-1)
  impact.relay.visible = enabled and elapsed>=0. and wave<last+.7
  if not impact.relay.visible:
    return
  var front := center(clampf(wave,.0,last),CAPACITY) - Vector2(0,147)
  var tangent := Vector2(156.,7.2*(wave-last*.5))
  if wave<0.:
    var f := elapsed/PEAK
    var arc := Vector2(139.,front.y+44.)
    tangent = (arc-target).lerp(front-arc,f)
    front = target.bezier_interpolate(arc,front-Vector2(98,0),front,f)
  impact.trail(front,tangent,elapsed,1.-smoothstep(last,last+.7,wave))
