extends Control

# Standalone, seekable combat illustration. Nothing here calls a game command.
const Turn := preload("res://previewCode/bad_luck/turn_end.gd")
const UI := "res://images/packed/combat_ui/"
const CREAM := Color("fff6de")
const MINT := Color("bafafa")
var turn := Turn.new()
var neighbors: Array[Control] = []
var hp: Label
var damage: Label
var button: Label
var count: Label
var pile_label: Label
var heart: Texture2D
var pile: Texture2D
var badge: Texture2D
var end_turn: Texture2D
var bar_bg := StyleBoxFlat.new()
var bar_fg := StyleBoxFlat.new()
var bar_loss := StyleBoxFlat.new()
var hovered := false
var hover_from := .0
var hover_to := .0
var hover_at := -1.

func _label(demo, text: String, pixels: int, ink: Color, width: float) -> Label:
  var label: Label = demo.make_label(pixels, ink)
  label.reparent(self,false)
  label.text = text
  label.size = Vector2(width, pixels*1.7)
  label.pivot_offset = label.size*.5
  label.mouse_filter = MOUSE_FILTER_IGNORE
  return label

func bind(demo) -> void:
  mouse_filter = MOUSE_FILTER_IGNORE
  size = demo.size
  heart = load("res://images/packed/common_ui/top_bar/top_bar_heart.png")
  pile = load(UI+"discard_pile.png")
  badge = load(UI+"pile_button_count.png")
  end_turn = load(UI+"end_turn_button.png")
  for style in [bar_bg,bar_fg,bar_loss]:
    style.set_corner_radius_all(9)
  bar_bg.bg_color = Color("1c0d17")
  bar_bg.border_color = Color("090813")
  bar_bg.set_border_width_all(3)
  bar_loss.bg_color = Color("ffc685")
  bar_fg.bg_color = Color("b6223f")
  hp = _label(demo,"80 / 80",27,CREAM,250.)
  hp.add_theme_color_override("font_outline_color",Color("610920"))
  damage = _label(demo,"−13",56,Color("ff9376"),154.)
  damage.add_theme_color_override("font_outline_color",Color("47101b"))
  button = _label(demo,"结束回合",27,CREAM,225.)
  count = _label(demo,"0",27,CREAM,50.)
  count.add_theme_color_override("font_outline_color",Color("8d201c"))
  pile_label = _label(demo,"弃牌堆",25,CREAM,100.)
  demo._prime_label(hp,"80 / 80 67")
  demo._prime_label(damage,damage.text)
  demo._prime_label(button,"结束回合 重新演示 结算中 演示消耗 消耗中")
  demo._prime_label(count,"01")
  # Normal starter cards have no competing turn-end effects.
  for id in ["strike_ironclad","defend_ironclad","strike_ironclad","defend_ironclad"]:
    var neighbor: Control = demo.make_card(self,id)
    move_child(neighbor,neighbors.size())
    neighbors.append(neighbor)
  demo.frame.top_level = true

func restore(demo) -> void:
  demo.frame.top_level = false
  demo.frame.transform = Transform2D.IDENTITY
  demo.card.rotation = .0
  demo.card.modulate = Color.WHITE
  demo.card.show()

func button_rect() -> Rect2:
  return Rect2(size-Vector2(316.,272.),Vector2(220.,94.))

func _health_center() -> Vector2:
  return Vector2(size.x*.211,size.y*.526)

func can_replay() -> bool:
  return turn.time < .0 or turn.time >= (Turn.DROP if turn.exhaust else turn.discard_time())

func reset_hand() -> void:
  hover_at = -1.
  hover_to = .0
  hover_from = .0
  turn.raised = .0

func hover_card(point: Vector2, clock: float) -> void:
  # Keep the original slot active as the glass rises away from the mouse.
  var top := size.y-50.-211.*Turn.SCALE
  if hover_to > .0:
    top = size.y-50.-Turn.RAISE-211.*Turn.RAISED_SCALE
  var inside := absf(point.x-size.x*.5) < 150.*Turn.SCALE and point.y > top
  var goal := 1. if inside else .0
  if goal != hover_to:
    hover_from = turn.raised
    hover_to = goal
    hover_at = clock

func _hand_inertia(clock: float) -> Vector2:
  if hover_at < .0:
    return Vector2.ZERO
  var age := maxf(.0,clock-hover_at)
  turn.raised = lerpf(hover_from,hover_to,Turn.cubic(age/Turn.SELECT_TIME))
  if age > .85:
    return Vector2.ZERO
  var height := (hover_to-hover_from)*Turn.RAISE
  return Turn.recoil(age,Turn.SELECT_TIME,height)/turn.glass_scale()

func present(demo, now: float) -> void:
  size = demo.size
  turn.time = now
  var inertia := _hand_inertia(demo.clock) if now < .0 else turn.inertia(size)
  var hand_dim := Turn.cubic(now/.2)
  if turn.exhaust:
    hand_dim *= .65*(1.-smoothstep(.79,1.23,now))
  for i in neighbors.size():
    var view := neighbors[i]
    view.position = turn.neighbor_position(size,i)
    view.rotation_degrees = [-8.,-4.,4.,8.][i]
    view.scale = Vector2.ONE*Turn.SCALE
    view.modulate = Color.WHITE.lerp(Color("9291a1"),hand_dim)

  var hit := now-Turn.HIT
  var u := turn.fraction(now)
  var fade := minf(1.,3.*u)
  # V shows the original paper transform. With effects the glass carries
  # the entire print and follows the path at its own per-piece scale.
  var paper: Control = demo.card
  paper.position = turn.paper_position(size)
  paper.scale = Vector2.ONE*maxf(.001,turn.paper_scale())
  paper.rotation = turn.paper_angle(size)
  paper.visible = now < turn.end_time()+.08
  paper.modulate = Color.WHITE if demo.effects else Color.WHITE.lerp(Color.BLACK,fade)
  if turn.exhaust and not demo.effects:
    paper.modulate.a = 1.-smoothstep(Turn.SELECT_TIME,Turn.DROP,now)
  var glass_scale := turn.glass_scale()
  var fx = demo.frame
  fx.global_transform = demo.get_global_transform()*Transform2D(.0,Vector2.ONE*glass_scale,.0,paper.position)
  var focus := turn.raised*(1.-smoothstep(.0,Turn.SELECT_TIME,now))
  fx.present(demo.clock,focus,Vector2.ZERO,turn.print_clock(),demo.effects,
    turn.fall_clock(),turn.pile_path(size),turn.split(),inertia)

  hp.position = _health_center() - hp.size*.5
  hp.text = "%d / %d" % [turn.health(),Turn.HP]
  damage.visible = not turn.exhaust and hit >= .0 and hit < .78
  if damage.visible:
    damage.position = _health_center() + Vector2(-26.*hit,-65.-268.*hit+184.*hit*hit) - damage.size*.5
    damage.scale = Vector2.ONE*(1.45-.55*Turn.cubic(hit/.45))
    damage.modulate.a = 1.-smoothstep(.33,.78,hit)
  var destination := turn.discard_position(size)
  count.position = destination + Vector2(-33.5,20.5) - count.size*.5
  count.text = str(turn.pile_count())
  pile_label.position = destination + Vector2(-123.,4.) - pile_label.size*.5
  button.position = button_rect().get_center()-button.size*.5
  if now < .0:
    button.text = "演示消耗" if turn.exhaust else "结束回合"
  else:
    button.text = "重新演示" if can_replay() else ("消耗中" if turn.exhaust else "结算中")
  hovered = button_rect().has_point(get_local_mouse_position())
  button.modulate.a = 1. if can_replay() else .64
  queue_redraw()

func _draw() -> void:
  var hit := turn.time-Turn.HIT
  var dest := turn.discard_position(size)
  var h := _health_center()
  var pulse := 1.-smoothstep(.0,.31,hit) if hit >= .0 and not turn.exhaust else .0
  var stripe := Rect2(h-Vector2(129.,15.),Vector2(258.,30.))
  draw_style_box(bar_bg,stripe)
  var fill := stripe.grow(-4.)
  var fraction := float(turn.health())/Turn.HP
  draw_style_box(bar_loss,Rect2(fill.position,Vector2(fill.size.x*lerpf(1.,fraction,smoothstep(.0,.34,hit)),fill.size.y)))
  fill.size.x *= fraction
  draw_style_box(bar_fg,fill)
  var extent := Vector2(59,48)*(1.+.12*pulse)
  draw_texture_rect(heart,Rect2(h-Vector2(158.,0.)-extent*.5,extent),false,Color.WHITE*(1.+pulse))
  var tint := Color.WHITE if can_replay() else Color("9893a3")
  draw_texture_rect(end_turn,button_rect(),false,tint*1.25 if hovered else tint)
  var age := -.1 if turn.exhaust else turn.time-turn.arrival_time()
  var size_factor := 1.+(.16*sin(clampf(age/.18,.0,1.)*PI))
  draw_texture_rect(pile,Rect2(dest-Vector2(40.,40.)*size_factor,Vector2(80.,80.)*size_factor),false)
  draw_texture_rect(badge,Rect2(dest+Vector2(-57.5,-3.5),Vector2(48.,48.)),false)
  if age >= .0 and age <= .24:
    draw_arc(dest,39.+age*135.,.0,TAU,52,Color(MINT,1.-age/.24),2.5,true)
