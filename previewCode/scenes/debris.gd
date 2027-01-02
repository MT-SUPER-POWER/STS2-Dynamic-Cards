extends "res://previewCode/shared/single_card.gd"

const Debris := preload("res://previewCode/debris/debris.gd")
const Landing := preload("res://previewCode/debris/crash_landing.gd")
const PLAY_LINE := 118.
const HITBOX := Rect2(-150,-211,300,422)

@export var hand := false
@export var combat := false
var frame := Debris.new()
var landing: Landing
var copies: Array[Debris] = []
var slots: Array[Debris] = []
var hover: Debris
var selected: Debris
var held_at := Vector2.ZERO
var start := Vector2.ZERO
var drag := Vector2.ZERO
var throw_from := Vector2.ZERO
var throw_scale := 1.
var pointer := Vector2.ZERO
var previous := Vector2.ZERO
var slow := false
var show_art := true
var show_frame := true
var demo := -1.
var label: Label

func _ready() -> void:
  if not mount_game():
    frame.free()
    return
  combat = combat or OS.get_cmdline_user_args().has("--combat")
  if combat:
    build_room()
  else:
    build_backdrop(Color(.47,.108,.27))
  show_card("debris",frame)
  if caption:
    caption.hide()
  frame.bind(card)
  copies.append(frame)
  label = make_label(26,LABEL)
  label.visible = hint.visible
  hand = combat or hand or OS.get_cmdline_user_args().has("--hand")
  pointer = get_local_mouse_position()
  get_window().focus_exited.connect(_release_mouse)
  automatic = false
  deal()

func deal() -> void:
  if selected:
    selected.restore()
  selected = null
  hover = null
  clock = 0.
  demo = 0. if automatic else -1.
  previous = pointer
  if hand and copies.size()==1:
    for i in range(1,Landing.CAPACITY):
      var view := make_card(self,"debris")
      var next := Debris.new()
      view.get_node("%OverlayContainer").add_child(next)
      next.bind(view)
      copies.append(next)
    landing = Landing.new()
    add_child(landing)
    landing.bind(self,combat)
  elif not hand:
    if landing:
      landing.free()
      landing = null
    while copies.size()>1:
      var extra: Debris = copies.pop_back()
      extra.view.free()
  slots.assign(copies)
  for i in copies.size():
    var fx := copies[i]
    fx.view.visible = true
    fx.view.z_index = i
    fx.view.modulate = Color.WHITE
    fx.enter(i,hand)
  layers()
  _layout(0.)

func layers() -> void:
  for fx in copies:
    fx.layers(effects and show_art,effects and show_frame)

func pick(p: Vector2) -> Debris:
  # Prefer the slot under the cursor over its overlapping neighbour. Keep
  # the raised card selected if the pointer moves up to inspect its art.
  var best: Debris
  var distance := INF
  for fx in slots:
    if not fx.view.visible or fx.view.modulate.a < .2:
      continue
    var local := fx.view.get_transform().affine_inverse() * p
    var weight := absf(local.x)
    # A raised card leaves a gap under it. Keep its old lower hit area so
    # hovering the bottom of the fan cannot repeatedly raise and drop it.
    var at_foot := fx == hover and weight < 80. and local.y>=211. and (combat or p.y<size.y*.5+320.)
    if (HITBOX.has_point(local) or at_foot) and weight < distance:
      best = fx
      distance = weight
  return best

func grab(fx: Debris, at: Vector2) -> void:
  selected = fx
  hover = null
  selected.motion.take()
  held_at = fx.view.position
  start = at
  drag = Vector2.ZERO

func pull(p: Vector2) -> void:
  drag = (p-start).clamp(Vector2(-440,-295),Vector2(440,74))

func cancel() -> void:
  if selected and selected.flight < 0.:
    selected.motion.put_back()
    selected = null
  automatic = false
  demo = -1.

func _release_mouse() -> void:
  # A focus change can swallow the mouse-up of a real drag. A scripted
  # lift has no mouse capture to release and should finish in the background.
  if selected and selected.flight < 0. and demo < 0.:
    cancel()

func release() -> void:
  # The only simulated spend is an accepted, manual one-energy play.
  if drag.y > -PLAY_LINE:
    cancel()
    return
  var view := selected.view
  throw_from = view.position
  throw_scale = view.scale.x
  var heading := Vector2(clampf(drag.x*.003,-.68,.68),-1.)
  selected.play(heading)
  slots.erase(selected)

func _demo(dt: float) -> void:
  var before := demo
  demo += dt
  if before < 2. and demo >= 2.:
    grab(slots[slots.size()/2],Vector2.ZERO)
  if demo >= 2. and demo < 3.54:
    var t := demo-2.
    drag = Vector2(sin(t*11.)*118.*smoothstep(.2,.57,t),-78.)*smoothstep(.0,.36,t)
  if before < 3.54 and demo >= 3.54:
    selected.motion.put_back()
    selected = null
  if before < 5.2 and demo >= 5.2:
    grab(slots[slots.size()/2],Vector2.ZERO)
  if demo>=5.2 and demo < 6. and selected:
    var t := smoothstep(5.2,6.,demo)
    drag = Vector2(-61.*sin(t*PI*1.28),-171.*t)
  if demo >= 6.:
    drag = Vector2(67,-171)
    release()
    demo = -1.

func _layout(dt: float) -> void:
  var center := size * .5
  if hand:
    landing.present(clock,size,effects and show_frame)
  var focused := slots.find(hover)
  for i in slots.size():
    var fx := slots[i]
    var view := fx.view
    var slot := copies.find(fx)
    var age := clock - Landing.FIRST - slot*Landing.STEP if hand else clock
    var dx := i-(slots.size()-1)*.5
    var base := center - Vector2(0,33)
    var scale_to := minf(1.82,(size.y-195.)/450.)
    var turn := 0.
    if hand:
      base = landing.center(i,slots.size())
      turn = dx*.042
      scale_to = .83
      if focused>=0 and i!=focused:
        base.x += signf(i-focused)*55.*exp(-.82*(absi(i-focused)-1))
      if fx == hover:
        base.y = center.y-65.
        turn = 0.
        scale_to = 1.19
    if hand and age<.39:
      # The top edge meets its fragment at the peak of ignition. The
      # follow-through is local to these preview cards, never a game holder.
      var rise := 1.-pow(1.-clampf(age/Landing.PEAK,0.,1.),2.4)
      var recoil := sin(PI*smoothstep(Landing.PEAK,.33,age))
      base += Vector2(-41.,179.)*(1.-rise)+Vector2(6.,19.)*recoil
      turn -= (1.-rise)*.18 - .033*recoil
      scale_to *= .65+.35*rise-.031*recoil
    if fx == selected:
      var lift := smoothstep(0.,1.,fx.motion.lift)
      base = held_at+Vector2(drag.x,drag.y*(1. if hand else .62))-Vector2(0,24.*lift)
      base.y = maxf(base.y,273. if hand else 388.)
      base.x = clampf(base.x,207.,size.x-207.)
      scale_to = 1.03 if hand else 1.48
      turn = clampf(drag.x/1400.,-.155,.155)
    view.z_index = 21 if fx==selected else (18 if fx==hover else i+1)
    var ease := 1. if clock<.001 or age<.39 else 1.-exp(-dt*(36. if fx==selected else 16.))
    view.position = view.position.lerp(base,ease)
    view.rotation = lerp_angle(view.rotation,turn,ease)
    view.scale = view.scale.lerp(Vector2.ONE*scale_to,ease)
    view.visible = age>=0.
    view.modulate.a = smoothstep(0.,.091 if hand else .095,age)
    if age>=0.:
      # In an overlapping hand only the inspected card feels the cursor.
      var active := not hand or fx==hover or fx==selected
      fx.advance(minf(dt,age),pointer if active else view.position,previous if active else view.position)

func _play(dt: float) -> void:
  var t := selected.flight+dt
  var view := selected.view
  var travel := smoothstep(0.,.28,t)
  var dest := Vector2(throw_from.x,maxf(throw_from.y-18.,392.))
  if hand:
    dest.x = lerpf(throw_from.x,size.x*.5,.46)
    dest.y -= 110.
  view.position = throw_from.lerp(dest,travel)+selected.heading*(t*41.)
  view.rotation = lerp_angle(view.rotation,0.,travel)
  view.scale = Vector2.ONE*lerpf(throw_scale,1.16 if hand else 1.52,travel)
  view.z_index = 25
  if not selected.burning:
    view.modulate.a = 1.-smoothstep(.1,.45,t)
  selected.advance(dt,pointer,previous)
  if t>=Debris.DURATION:
    selected.restore()
    view.visible = false
    selected = null
    if slots.is_empty() or automatic:
      deal()

func _process(delta: float) -> void:
  var dt := delta*(.28 if slow else 1.)
  clock += dt
  var ready := not hand or clock>=Landing.SETTLED
  if demo>=0. and ready:
    _demo(dt)
  if hand and ready and not selected and demo<0. and pointer != previous:
    hover = pick(pointer)
  _layout(dt)
  if selected and selected.flight>=0.:
    _play(dt)
  if atmosphere:
    atmosphere.set_shader_parameter("phase",clock)
    atmosphere.set_shader_parameter("lift",1. if selected else 0.)
  previous = pointer
  if not hint.visible:
    return
  var low_hand := combat and hand
  hint.position = Vector2((size.x-hint.size.x)*.5,12. if low_hand else size.y-72.)
  label.position = Vector2((size.x-label.size.x)*.5,65. if low_hand else size.y-128.)
  var status := "迫降  ·  %d 张碎屑" % slots.size() if hand else "划过拨动    按住晃动    上拖打出"
  if not ready:
    if not effects or not (show_art or show_frame):
      status = "迫降  ·  原版卡面"
    elif clock<Landing.HIT:
      status = "打出迫降  ·  陨石坠落"
    elif clock<Landing.FIRST:
      status = "迫降  ·  爆炸飞散"
    else:
      var shown := clampi(floori((clock-Landing.FIRST)/Landing.STEP)+1,0,Landing.CAPACITY)
      status = "迫降  ·  填充手牌  %d / %d" % [shown,Landing.CAPACITY]
  elif selected:
    if selected.flight>=0.:
      status = "消耗  ·  高速烧蚀" if effects and (show_art or show_frame) else "消耗"
    else:
      status = ("松开打出  ·  花费 1 点能量" if drag.y<=-PLAY_LINE else "继续上拖打出    松开放回") + "    右键取消"
  elif not effects or not show_art or not show_frame:
    status = "原版" if not effects or not (show_art or show_frame) else ("仅卡图" if show_art else "仅卡框")
  label.text = status
  hint.text = "D  %s     回车  打出     H  %s     A  卡图     F  卡框     V  %s     S  %s     空格  %s" % [
    "重播迫降" if hand else "入手", "单卡" if hand else "迫降", "原版" if effects else "动效",
    "常速" if slow else "慢放", "手动" if automatic else "演示"]

func _input(event: InputEvent) -> void:
  if event is not InputEventMouseMotion and event is not InputEventMouseButton:
    return
  pointer = make_canvas_position_local(event.position)
  if hand and clock<Landing.SETTLED:
    return
  if selected and selected.flight>=0.:
    return
  if event is InputEventMouseMotion:
    if selected and demo<0.:
      if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        pull(pointer)
      else:
        cancel()
    return
  if event.canceled or (event.button_index==MOUSE_BUTTON_RIGHT and event.pressed):
    cancel()
  elif event.button_index==MOUSE_BUTTON_LEFT:
    if event.pressed:
      var target := pick(pointer)
      if target:
        cancel()
        grab(target,pointer)
    elif selected and demo<0.:
      pull(pointer)
      release()

func _unhandled_key_input(event: InputEvent) -> void:
  if not event.is_pressed() or event.is_echo():
    return
  match event.keycode:
    KEY_ESCAPE when selected and selected.flight<0.:
      cancel()
    KEY_ESCAPE:
      get_tree().quit()
    KEY_H,KEY_D,KEY_R:
      if event.keycode==KEY_H:
        hand = not hand
      if event.keycode==KEY_R:
        slow = false
        show_art = true
        show_frame = true
        effects = true
      automatic = false
      deal()
    KEY_A,KEY_F,KEY_V:
      if selected and selected.flight>=0.:
        return
      if event.keycode==KEY_V:
        effects = not effects
      else:
        effects = true
        if event.keycode==KEY_A:
          show_art = not show_art
        else:
          show_frame = not show_frame
      layers()
    KEY_ENTER,KEY_KP_ENTER:
      if selected and selected.flight>=0.:
        return
      cancel()
      demo = 5.19
    KEY_S:
      slow = not slow
    KEY_SPACE:
      if automatic or demo>=0.:
        cancel()
      else:
        automatic = true
        deal()
