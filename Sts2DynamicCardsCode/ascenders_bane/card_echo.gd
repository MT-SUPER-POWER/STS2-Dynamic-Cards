extends Node2D

# Quick exhaust returns the real NCard to its pool after 0.2s. Keep only
# the visible face under our coils. Never clone a card, a model or scripts.
var _sky: ShaderMaterial
var _mist: ShaderMaterial
var _sky_speed: float
var _shadow: TextureRect
var _has_shadow := false

func _init(parts: Node, surface: TextureRect, rim: ShaderMaterial, sky_speed: float) -> void:
  show_behind_parent = true
  _sky_speed = sky_speed
  _shadow = _texture(parts.get_node("Shadow"))
  _has_shadow = _shadow.visible
  _shadow.hide()
  var portrait: TextureRect = parts.get_node("PortraitCanvasGroup/Portrait")
  var paint := _texture(portrait)
  if surface and surface.material is ShaderMaterial:
    paint.texture = surface.texture
    _sky = surface.material.duplicate()
    paint.material = _sky
  _texture(parts.get_node("Frame"))
  _text(parts.get_node("DescriptionLabel"))
  _texture(parts.get_node("PortraitBorder"))
  var wisps := ColorRect.new()
  _mist = rim.duplicate()
  wisps.material = _mist
  wisps.size = rim.get_shader_parameter("bounds")
  wisps.position = -wisps.size * 0.5
  wisps.mouse_filter = Control.MOUSE_FILTER_IGNORE
  add_child(wisps)
  _texture(parts.get_node("TitleBanner"))
  _text(parts.get_node("TitleLabel"))
  var source: NinePatchRect = parts.get_node("TypePlaque")
  var plaque := NinePatchRect.new()
  plaque.texture = source.texture
  for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
    plaque.set_patch_margin(side, source.get_patch_margin(side))
  _place(plaque, source)
  _text(source.get_node("TypeLabel"), plaque)

func leave_hand() -> void:
  _shadow.visible = _has_shadow

func advance(clock: float) -> void:
  _mist.set_shader_parameter("phase", clock)
  if _sky:
    _sky.set_shader_parameter("phase", clock * _sky_speed)

func _texture(source: TextureRect) -> TextureRect:
  var image := TextureRect.new()
  image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
  image.stretch_mode = source.stretch_mode
  image.texture = source.texture
  _place(image, source)
  return image

func _place(image: Control, source: Control) -> void:
  image.mouse_filter = Control.MOUSE_FILTER_IGNORE
  image.material = source.material
  image.modulate = source.modulate
  image.self_modulate = source.self_modulate
  image.visible = source.visible
  add_child(image)
  image.size = source.size
  image.position = source.position

func _text(source: Control, parent: Node = self) -> void:
  # Copy only native leaf labels, including the current language and font
  # overrides. Foreign children, input handlers and scripts stay on NCard.
  if not source.visible or source.get_child_count() != 0:
    return
  var label := source.duplicate(0) as Control
  label.mouse_filter = Control.MOUSE_FILTER_IGNORE
  label.focus_mode = Control.FOCUS_NONE
  if label is RichTextLabel:
    var bar: VScrollBar = label.get_v_scroll_bar()
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.focus_mode = Control.FOCUS_NONE
  parent.add_child(label)
  label.set_anchors_preset(Control.PRESET_TOP_LEFT)
  label.size = source.size
  label.position = source.position
