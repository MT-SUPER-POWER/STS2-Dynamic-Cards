shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float lift;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}

float fog(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i + vec2(1,0)),f.x),
		mix(hash(i + vec2(0,1)),hash(i + vec2(1,1)),f.x),f.y);
}

void fragment() {
	vec2 p = UV - 0.5;
	vec2 q = p * vec2(6.,4.) + vec2(0.,phase * .034);
	float smoke = 0.65 * fog(q) + 0.25 * fog(q * 2.7) + 0.1 * fog(q * 6.7);
	vec2 d = vec2(abs(p.x) - .1875, p.y + .08);
	vec3 tint = mix(vec3(.22,.47,.19),vec3(.44,.25,.71),smoothstep(-.11,.11,p.x));
	float haze = exp(-10.*dot(d * vec2(1.65,1.), d * vec2(1.65,1.)));
	vec3 bg = vec3(.024,.03,.064) + tint * (.022 + haze * (.11 + smoke * .52));
	vec2 grid = UV * vec2(25.0,14.0) + vec2(.0, phase*.15);
	float seed = hash(floor(grid));
	float dust = length(fract(grid) - .5 + .34 * vec2(sin(seed*59.0 + phase*.4),cos(seed*31.0)));
	bg += tint * (1.-smoothstep(.0,.036,dust)) * (.5+.5*sin(seed*123.0 + phase*1.4))*seed;
	vec2 ground = vec2(d.x * 4.2, (p.y - .355) * 17.);
	float near = 1. - (1. - step(0.,p.x)) * lift * .65;
	bg *= 1. - .78 * near * exp(-3. * dot(ground,ground));
	COLOR = vec4(bg,1.);
}
