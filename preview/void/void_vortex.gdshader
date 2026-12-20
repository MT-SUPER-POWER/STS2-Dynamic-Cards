shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float pull;
uniform float flash;
uniform float echo;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Rotate the inner current on the oblique axis of the painted funnel.
	// The stationary outer blades keep the edges of the illustration intact.
	vec2 size = vec2(250.,190.);
	vec2 center = vec2(133.,107.);
	vec2 p = UV * size - center;
	mat2 lean = mat2(vec2(0.866,-0.5), vec2(0.5,0.866));
	vec2 q = transpose(lean) * p / vec2(1.,0.78);
	float r = length(q);
	float angle = atan(q.y,q.x);
	float sway = 0.11 * sin(phase * 1.45 + r * 0.039);
	float surge = pull * 0.95 + flash * 0.14;
	float turn = phase * 0.75 + sway + surge + 0.22 * sin(phase * 1.8 - r * 0.036);
	mat2 spin = mat2(vec2(cos(turn),-sin(turn)),vec2(sin(turn),cos(turn)));
	float bend = 1. + (0.09 + 0.65 * pull - 0.15 * flash) * (1. - smoothstep(0.,80.,r));
	vec2 uv = (center + lean * (spin * q * vec2(1.,0.78) * bend)) / size;
	vec2 outer = UV + vec2(p.y,-p.x) * (sway + 0.13 * pull) * (1. - smoothstep(75.,112.,r)) / size;
	vec3 ink = mix(texture(TEXTURE,uv).rgb, texture(TEXTURE,outer).rgb, smoothstep(67.,99.,r));
	float ember = smoothstep(0.04,0.19,ink.r-ink.b);
	float rim = smoothstep(0.04,0.26,ink.b-ink.r);
	ink += vec3(0.17,0.08,0.36) * rim * (0.58 + 0.42 * sin(angle * 3. - phase * 2. + r * 0.05));
	ink += vec3(0.43,0.032,0.083) * ember * (0.71 + 0.25 * sin(phase*2.8) + pull);

	// Swallow the light, pinch shut, then throw a thin shock front outwards.
	float aperture = 19. - 12. * pull + 8. * flash + 1.7 * sin(phase * 2.1);
	float irregular = sin(angle * 3. - turn * 3.) * 1.6 + sin(angle * 7. + turn * 2.) * 0.9;
	float d = r - aperture + irregular;
	float fire = 0.48 + 0.35 * sin(3. * angle - 3. * turn + d * 0.18);
	float ring = exp(-abs(d) * 0.24) * fire + 0.39 * exp(-abs(d) * 0.064);
	ink += vec3(1.,0.08,0.20) * ring * (0.54 + pull + flash * 1.6);
	ink = mix(vec3(0.009,0.002,0.021),ink,smoothstep(-3.,0.,d));
	float wave = abs(r - 15. - 124. * echo + irregular * 1.7);
	ink += (vec3(1.,0.08,0.24) * exp(-wave * 0.24) + vec3(0.6,0.12,0.48) * exp(-wave * 0.07)) * flash;
	COLOR = vec4(ink,1.) * tint;
}
