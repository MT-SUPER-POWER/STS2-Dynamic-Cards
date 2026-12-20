extends Node2D

const PortraitShader := preload("res://preview/slimed/slimed_portrait.gdshader")
const GelShader := preload("res://preview/slimed/slimed_gel.gdshader")
var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var flow := ShaderMaterial.new()
var gel := ShaderMaterial.new()

func bind(portrait: TextureRect) -> void:
	surface = portrait
	original = portrait.texture
	original_material = portrait.material
	artwork = load("res://images/packed/card_portraits/status/slimed.png")
	flow.shader = PortraitShader
	gel.shader = GelShader
	var sheet := ColorRect.new()
	sheet.position = Vector2(-256, -232)
	sheet.size = Vector2(512, 640)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.material = gel
	add_child(sheet)

func pose(clock: float, foot: Vector2, lift: float, age: float, snapped: bool, enabled: bool) -> void:
	if visible != enabled or (surface.material == flow) != enabled:
		visible = enabled
		surface.texture = artwork if enabled else original
		surface.material = flow if enabled else original_material
	if not enabled:
		return
	var elapsed := maxf(age, 0.0)
	var wobble := sin(18.0 * elapsed) * exp(-4.0 * elapsed)
	flow.set_shader_parameter("phase", clock)
	flow.set_shader_parameter("stretch", lift + 0.72 * wobble)
	gel.set_shader_parameter("phase", clock)
	gel.set_shader_parameter("foot", foot)
	gel.set_shader_parameter("angle", global_rotation)
	gel.set_shader_parameter("lift", lift)
	gel.set_shader_parameter("recoil", wobble)
	gel.set_shader_parameter("snap", elapsed if snapped else -1.0)
