extends Control

# Simulate only the positions. The blast, directed fragments, rim spray
# and the wake sample the same coordinates and shaders as combat.
const Impact := preload("res://Sts2DynamicCardsCode/debris/impact.gd")
const CAPACITY := Impact.CAPACITY
const HIT := 1.28
const FIRST := HIT+Impact.FIRST
const STEP := Impact.STEP
const PEAK := Impact.PEAK
const SETTLED := FIRST+(CAPACITY-1)*STEP+.42
const RETURN := .68

var combat := false
var source: Control
var pile := Sprite2D.new()
var discard := Sprite2D.new()
var wake := Impact.Wake.new()
var impact := Impact.new()
var target := Vector2.ZERO
var age := -HIT

func bind(stage, battle_view := false) -> void:
  combat = battle_view
  mouse_filter = MOUSE_FILTER_IGNORE
  source = stage.make_card(self,"crash_landing")
  source.z_index = 18
  add_child(wake)
  wake.z_index = 17
  for icon: Sprite2D in [pile,discard]:
    var draw_pile := icon == pile
    icon.texture = load("res://images/packed/combat_ui/"+("draw_pile.png" if draw_pile else "discard_pile.png"))
    add_child(icon)
    if combat:
      continue
    var caption: Label = stage.make_label(24,Color("ffe1ad"))
    caption.reparent(icon,false)
    caption.text = "抽牌堆" if draw_pile else "弃牌堆"
    caption.size = Vector2(158,44)
    caption.position = Vector2(-79,78)
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
  add_child(impact)
  impact.descent = .37 if combat else .78
  impact.relay.z_index = 16
  impact.burst.z_index = 19

func center(index: float, count: int) -> Vector2:
  var x := index - (count - 1)*.5
  var spacing := minf(202.,(size.x-551.)/maxf(1.,count-1.))
  if combat:
    return Vector2(size.x*.5+x*spacing,size.y-32.+x*x*5.)
  return size*.5 + Vector2(x*spacing,39.+x*x*3.6)

func present(clock: float, area: Vector2, enabled: bool) -> void:
  size = area
  age = clock-HIT
  var margin := Vector2(54,56) if combat else Vector2(107,202)
  pile.position = Vector2(margin.x,size.y-margin.y)
  discard.position = size-margin
  target = pile.position+(Impact.SITE_OFFSET if combat else Vector2(97.,-42.))
  var icon_size := .76 if combat else 1.
  var kick := sin(PI*clampf(age/.18,0.,1.)) if enabled else 0.
  pile.rotation = -.11*kick
  pile.scale = Vector2.ONE*icon_size*(1.-.12*kick)
  var pulse := sin(PI*clampf((age-RETURN)/.19,0.,1.)) if enabled else 0.
  discard.scale = Vector2.ONE*icon_size*(1.+.16*pulse)
  discard.modulate = Color(1.+.92*pulse,1.+.34*pulse,1.)
  _cast(clock,enabled)
  impact.visible = enabled and age<Impact.END
  if impact.visible:
    impact.present(age,target,Impact.ZOOM if combat else 1.)
    for i in CAPACITY:
      var turn := (i-(CAPACITY-1)*.5)*.042
      var rim := center(i,CAPACITY)+Impact.RIM.rotated(turn)*.83
      impact.aim(i,rim,Impact.FIRST+i*STEP,Impact.departure_time(i))
    impact.launch()

func _cast(clock: float, enabled: bool) -> void:
  var lift := 1.-pow(1.-minf(1.,clock/.33),3.)
  var play := smoothstep(.6,.98,clock)
  var start := size*.5 + Vector2(-71.*(1.-lift)+play*67.,185.-lift*229.-play*139.)
  var u := clampf(age/RETURN,0.,1.)
  var t := u*(.54+.46*u)
  var shrink := smoothstep(.0,.36,t)
  source.position = start.lerp(discard.position,t)-Vector2(0.,4.*t*(1.-t)*372.)
  source.rotation = -.13*(1.-lift)+.11*play+shrink*(1.12+1.28*t)
  source.scale = Vector2.ONE*(.86+lift*.42-.42*play)*(1.-.90*shrink)
  source.visible = u<1.
  source.modulate = Color.WHITE.lerp(Color(.56,.31,.22),shrink)
  if age<=0. or age>RETURN+wake.LIFETIME or not enabled:
    wake.restart()
  else:
    wake.advance(age-wake.clock,source.position)
