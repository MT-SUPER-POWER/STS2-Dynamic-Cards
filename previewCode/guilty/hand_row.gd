extends RefCounted

# Standalone fan, measured in 1920x1080 game units. HandPosHelper supplies
# the resting poses. NPlayerHand.RefreshLayout raises the focused slot to
# half a hitbox above the bottom and opens up space on either side.
const SMALL = [Vector3(-340,10,-8),Vector3(-170,-30,-4),Vector3(0,-50,0),
  Vector3(170,-30,4),Vector3(340,10,8)]
const FULL = [Vector3(-610,38,-15),Vector3(-472,5,-12),Vector3(-340,-21,-9),
  Vector3(-200,-41,-6),Vector3(-64,-50,-3),Vector3(64,-50,3),Vector3(200,-41,6),
  Vector3(340,-21,9),Vector3(472,5,12),Vector3(610,38,15)]
const HIT := Rect2(-150,-211,300,422)
var others: Array[Control] = []
var cards: Array[Control] = []
var focus := -1
var slot := 0

func show_count(demo, count: int) -> void:
  for view in others: view.hide()
  focus = -1
  cards.clear()
  demo.card.z_index = 0
  demo.card.rotation = 0.
  if count == 0: return
  slot = 2 if count == 5 else 4
  while others.size() < count-1:
    var id := "strike_ironclad" if others.size() % 2 == 0 else "defend_ironclad"
    others.append(demo.make_card(demo,id))
  for i in count:
    var view: Control = demo.card if i == slot else others[i if i < slot else i-1]
    view.show()
    cards.append(view)
  layout(demo.size,0.)

func layout(size: Vector2, dt: float) -> void:
  var poses := SMALL if cards.size() == 5 else FULL
  var zoom := .8 if cards.size() == 5 else .68
  var base := Vector2(size.x*.5,size.y)
  var step := 1. if dt<=0. else 1.-exp(-24.*dt)
  for i in cards.size():
    var card := cards[i]
    var p: Vector3 = poses[i]
    var pos := base + Vector2(p.x,p.y)
    if focus>=0:
      pos.x += signf(i-focus)*maxf(0.,100.-25.*absi(i-focus))
    var up := i == focus
    if up: pos.y=base.y-209.
    card.position = card.position.lerp(pos,step)
    card.rotation = lerp_angle(card.rotation,0. if up else deg_to_rad(p.z),step)
    card.scale = card.scale.lerp(Vector2.ONE*(1. if up else zoom),step)
    card.z_index = 15 if up else i+1

func hover(p: Vector2) -> void:
  if focus >= 0 and HIT.has_point(cards[focus].get_transform().affine_inverse()*p):
    return
  focus = -1
  for i in range(cards.size()-1,-1,-1):
    if HIT.has_point(cards[i].get_transform().affine_inverse()*p):
      focus = i
      break
