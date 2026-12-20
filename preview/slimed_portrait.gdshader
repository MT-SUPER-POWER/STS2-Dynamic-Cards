shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float stretch;
varying vec4 ink;
void vertex() {
	ink = COLOR;
}

// Stagger the heavy centre tongue and the two smaller lobes. Pin the edges
// so the illustration stays joined to the bevel as the wet surface sloshes.
vec2 flow(vec2 p) {
	vec2 mask = 4.0 * p * (1.0 - p);
	float centre = exp(-64.0 * (p.x - 0.55) * (p.x - 0.55));
	float wave = sin(phase * 2.05 + 8.0 * p.x) + 0.41 * cos(phase * 3.5 - 15.0 * p.x);
	p.y -= mask.y * (0.095 * wave + centre * (0.16 * stretch - 0.05) + 0.05 * stretch);
	p.x += mask.x * (0.029 * sin(phase * 2.45 - 6.0 * p.y) + 0.018 * sin(9.0 * p.x + phase * 1.7));
	return clamp(p, vec2(0.001), vec2(0.999));
}

vec3 bubbles(vec2 p) {
	vec2 id = floor(p);
	float seed = fract(sin(dot(id, vec2(31.61, 76.04))) * 1943.31);
	vec2 q = fract(p) - 0.5 + vec2(0.21 * sin(phase * 1.9 + seed * 39.0), 0.23 * cos(seed * 20.0));
	float radius = 0.034 + 0.154 * seed * seed;
	float d = length(q);
	float rim = 1.0 - smoothstep(0.0, 0.018, abs(d - radius));
	float shine = 1.0 - smoothstep(radius * 0.09, radius * 0.36, length(q + radius * vec2(0.42,0.46)));
	return vec3(0.45,0.58,0.13) * rim * 0.39 + vec3(0.82,0.89,0.39) * shine
		- vec3(0.10,0.12,0.02) * (1.0 - smoothstep(0.0,radius,d));
}

void fragment() {
	vec2 uv = flow(UV);
	vec3 c = texture(TEXTURE, uv).rgb;
	vec2 q = UV * vec2(6.0,4.56);
	float lit = smoothstep(0.39,0.78,c.g);
	c += (bubbles(q + vec2(0., phase * 0.71)) + bubbles(1.9 * q + vec2(3.,phase * 1.18)) * 0.45) * lit;
	float glint = max(0.0,texture(TEXTURE,uv + vec2(0.018,0.032)).r - texture(TEXTURE,uv - vec2(0.009,0.014)).r);
	c += vec3(0.84,0.69,0.44) * glint * (0.54 + 0.3 * sin(phase * 3. + uv.x * 11.));
	COLOR = vec4(c,1.) * ink;
}
