extends Control

# Reuse the selected card in its own slot. The four additional cards and
# their light layers live under this control only while comparing stages.
const Frame := preload("res://previewCode/guilty/painted_frame.gd")
class Sample:
  var card: Control
  var effect: Frame
  var caption: Label

var samples: Array[Sample] = []

func setup(demo) -> void:
  mouse_filter = MOUSE_FILTER_IGNORE
  for remaining in range(5,0,-1):
    var sample := Sample.new()
    if remaining==demo.remaining:
      sample.card = demo.card
      sample.effect = demo.edge
    else:
      sample.card = demo.make_card(self,"guilty")
      sample.effect = Frame.new()
      sample.card.get_node("%OverlayContainer").add_child(sample.effect)
      sample.effect.bind_card(sample.card,true,true,self)
      sample.effect.set_freedom((5.-remaining)*.25)
      demo.set_guilty_text(sample.card,remaining)
    sample.caption = demo.make_label(24,demo.LABEL)
    sample.caption.reparent(self,false)
    sample.caption.text = "剩 %d 场" % remaining
    samples.append(sample)

func pick(point: Vector2) -> int:
  for i in samples.size():
    var view := samples[i].card
    if Rect2(-150,-211,300,422).has_point(view.get_transform().affine_inverse()*point):
      return 5-i
  return 0

func layout(demo, clock: float) -> void:
  var master: Frame = demo.edge
  var slot: float = demo.size.x / samples.size()
  var zoom := minf(slot/414.,(demo.size.y-136.)/548.)
  if demo.hand_size: zoom = minf(zoom,.68)
  for i in samples.size():
    var sample := samples[i]
    var fx := sample.effect
    var center := Vector2(slot*(i+.5),demo.size.y*.5-39.)
    sample.card.position = center
    sample.card.scale = Vector2.ONE*zoom
    sample.caption.position = center+Vector2(-500.,279.*zoom)
    if fx!=master:
      fx.classic = master.classic
      fx.visible = master.visible
      fx.mode = master.mode
      fx.animate_art = master.animate_art
      fx.spectral.focus = master.spectral.focus
      fx.spectral.wandering = master.spectral.wandering
      if fx.spectral.painted!=master.spectral.painted:
        fx.spectral.painted = master.spectral.painted
    fx.pose(clock,0.,null,null,demo.fog_only)
