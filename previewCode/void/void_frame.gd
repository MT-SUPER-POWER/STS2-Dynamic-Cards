extends Node2D

# Standalone visual study. No timers or random draws, so scrubbing is reversible.
const Vortex := preload("res://preview/void/void_vortex.gdshader")
const Rim := preload("res://preview/void/void_rim.gdshader")
const CORE := Vector2(8,-61)
const VIOLET := Color("958aff")
const CRIMSON := Color("ff3157")
const GOLD := Color("ffb02c")

var surface: TextureRect
var original: Texture2D
var original_material: Material
var artwork: Texture2D
var vortex := ShaderMaterial.new()
var rim := ShaderMaterial.new()
var glow: Texture2D
var flare: Texture2D
var shine := Node2D.new()
var time := 0.0
var travel := 0.0
var pull := 0.0
var flash := 0.0

func bind(portrait: TextureRect) -> void:
	surface = portrait
	original = surface.texture
	original_material = surface.material
	artwork = load("res://images/packed/card_portraits/status/void.png")
	glow = load("res://images/vfx/light.png")
	flare = load("res://images/vfx/common/common_clean_flare_1.png")
	vortex.shader = Vortex
	rim.shader = Rim
	var current := ColorRect.new()
	current.position = Vector2(-192,-256)
	current.size = Vector2(384,512)
	current.mouse_filter = Control.MOUSE_FILTER_IGNORE
	current.material = rim
	current.show_behind_parent = true
	add_child(current)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	shine.material = additive
	shine.draw.connect(_shine)
	add_child(shine)

func pose(clock: float, age: float, enabled: bool) -> void:
	if visible != enabled or (surface.material == vortex) != enabled:
		visible = enabled
		surface.material = vortex if enabled else original_material
		surface.texture = artwork if enabled else original
	if not enabled:
		return
	time = clock
	travel = age / 0.83
	pull = smoothstep(0.,0.84,age) * (1. - smoothstep(0.85,1.27,age))
	flash = smoothstep(0.81,0.94,age) * (1. - smoothstep(0.95,1.55,age))
	for shader in [vortex,rim]:
		shader.set_shader_parameter("phase",clock)
		shader.set_shader_parameter("pull",pull)
		shader.set_shader_parameter("flash",flash)
	vortex.set_shader_parameter("echo",smoothstep(0.89,1.43,age))
	queue_redraw()
	shine.queue_redraw()

func _draw() -> void:
	# Obsidian flakes travel along a rounded rectangle. Each has a dark face
	# and an independently lit bevel that turns towards the source of light.
	for i in 23:
		var seed := 2.4 * i
		var angle := seed + time * (0.24 + 0.032 * cos(i * 3.9)) + 0.26 * pull
		var ray := Vector2.from_angle(angle)
		var distance := pow(pow(abs(ray.x),7.) + pow(abs(ray.y),7.),-1./7.)
		var pos := ray * distance * Vector2(152,216)
		pos += ray * (11. * sin(time*1.67 + i*5.3) + 10. * flash - 6. * pull)
		var span := 4. + 11. * (0.5 + 0.5 * sin(seed*8.))
		var axis := Vector2.from_angle(angle + PI/2. + 0.48 * sin(i*1.4 + time*2.3))
		var normal := axis.orthogonal() * (0.29 + 0.17 * cos(i*4.9 + time*3.))
		var head := pos + axis * span
		var tail := pos - axis * span
		var tip := pos + (normal + axis * 0.31) * span
		var tint := VIOLET.lerp(CRIMSON,flash)
		draw_colored_polygon([tail,head,tip],Color("161131"))
		draw_colored_polygon([tail,head,pos - (normal + axis*0.2)*span],tint.darkened(0.58 + 0.29 * cos(i*1.7 + time*3.)))
		draw_line(tip,head,Color(tint,0.66),1.,true)

func _trail(t: float, side: float) -> Vector2:
	var radius := 204. * pow(1. - t,1.12)
	var angle := PI + t * (2.9 + 6.7 * t)
	radius *= 1. + side * 0.084 * sin(t * 12. + side * 0.85)
	return CORE + Vector2.from_angle(angle) * Vector2(1.,0.44 + 0.22*t) * radius

func _shine() -> void:
	for i in 58:
		var seed := 4.76 * i
		var life := fposmod(time * (0.27 + 0.06 * cos(seed)) + 0.618 * i,1.)
		var direction := Vector2.from_angle(seed + 4.8 * life + 1.35 * pull)
		var radius := 10. + (1. - life) * 117. * (1. - 0.56 * pull)
		var orbit := Vector2(1.,0.57)
		var pos := CORE + direction * orbit * radius
		var tangent := (direction.orthogonal() + direction * 0.42) * orbit
		var color := VIOLET.lerp(GOLD,pull if i%3 == 0 else 0.)
		color = color.lerp(CRIMSON,flash).lightened(0.44)
		color.a = sin(life*PI) * (0.4 + 0.33 * sin(seed+time*4.) + 0.26 * pull)
		shine.draw_line(pos,pos+tangent*(1.7+pull*9.),color,1.3,true)
		if i % 4 == 0:
			shine.draw_texture_rect(glow,Rect2(pos-Vector2(6,6),Vector2(12,12)),false,color)
	if travel > 0. and travel < 1.48:
		# The head falls through first, then each luminous filament follows it.
		for strand in [-1.,0.,1.]:
			var points := PackedVector2Array()
			var colors := PackedColorArray()
			for j in 44:
				var f := j / 43.
				var t := clampf(travel - (1.-f) * 0.46,0.,1.)
				points.append(_trail(t,strand))
				var light := f * smoothstep(0.,0.13,t) * (1. - smoothstep(0.89,1.,t))
				colors.append(Color(GOLD.lerp(Color("ffffb8"),f*f),light))
			shine.draw_polyline_colors(points,colors,3.8 if strand == 0. else 1.3,true)
		var head := _trail(clampf(travel,0.,1.),0.)
		var strength := smoothstep(0.,0.12,travel) * (1. - smoothstep(0.98,1.22,travel))
		shine.draw_texture_rect(glow,Rect2(head-Vector2(38,38),Vector2(76,76)),false,Color(GOLD,strength))
		shine.draw_texture_rect(flare,Rect2(head-Vector2(32,18),Vector2(64,36)),false,Color(1.,0.91,0.45,strength))
	if flash > 0.:
		shine.draw_texture_rect(flare,Rect2(CORE-Vector2(102,23),Vector2(204,46)),false,Color(CRIMSON,flash))
