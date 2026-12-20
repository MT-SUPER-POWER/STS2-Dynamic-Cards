shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform vec2 foot;
uniform float angle;
uniform float lift;
uniform float recoil;
uniform float snap;

// Soft unions preserve a continuous meniscus between the drops and their film.
float weld(float a, float b, float radius) {
	float k = max(radius - abs(a-b),0.) / radius;
	return min(a,b) - k*k*radius*.25;
}

float oval(vec2 p, vec2 r) {
	// The long axis of a flat pool must not stretch its halo across the screen.
	float radius = min(r.x,r.y);
	vec2 segment = r - radius;
	float capsule = length(p-clamp(p,-segment,segment)) - radius;
	return mix(capsule,(length(p/r)-1.) * radius,.63);
}

float drop(vec2 q, float h, float r) {
	float bulb = length(q - vec2(0.,h)) - r;
	float y = clamp(q.y / h,0.,1.);
	float neck = length(q - vec2(0.,y*h)) - r*(.47 + 1.5*(y-.65)*(y-.65));
	return weld(bulb,neck,r*.8);
}

float edge(vec2 p) {
	float side = sign(p.x);
	float t = phase * 1.95 + side * 2.1;
	float flow = sin(t - .055*p.y);
	float x = abs(p.x);
	// Overhangs on the two sides of the portrait, clear of the type plaque.
	vec2 q = vec2(x-89., p.y-14.);
	float d = oval(q,vec2(35.,7.3 + 1.3*flow));
	float h = 30. + side*10. + 11.*sin(t) + 12.*lift + 11.*recoil;
	d = weld(d,drop(q - vec2(4.+side*9.+flow*2.,0.),h,8.4),11.);
	d = weld(d,drop(q - vec2(-17.+side*6.,0.),13.+5.*cos(t),4.3),7.);
	// Offset the two side streams so their drips do not fall in sync.
	float column = x - 142. - 2.1*flow;
	float start = -143.;
	float trail = length(vec2(column,p.y - clamp(p.y,start,159.))) - 4.3 - 2.7*flow;
	d = weld(d,trail,11.);
	d = weld(d,oval(vec2(x-140.,p.y+23.-28.*sin(t*.62)), vec2(10.,34.)),13.);
	d = weld(d,oval(vec2(x-129.,p.y-12.),vec2(18.,10.)),13.);
	d = weld(d,drop(vec2(x-158.-flow*1.7,p.y+44.-side*34.),39.+17.*sin(t) + 8.*lift,6.),12.);
	float bead = fract(phase*.39 + .28*side);
	float y = -126.+bead*302.;
	d = weld(d,length(vec2(x-145.,p.y-y))-9.*sin(bead*3.14159),6.);
	// A bead peels off the outer lip and falls clear of the text panel.
	float fall = fract(phase*.51 + side*.38);
	vec2 bead_pos = vec2(157.+12.*sin(fall*2.2),-13.+side*34.+180.*fall*fall);
	float size = 7.*smoothstep(0.,.31,fall)-15.*smoothstep(.78,1.,fall);
	d = weld(d,length(vec2(x,p.y)-bead_pos)-size+4.*(1.-smoothstep(.1,.19,fall)),9.);
	// Arc around the bottom corners, with a thin irregular strip between them.
	float arc = length(max(vec2(x-112.,p.y-171.),vec2(0.))) - 31.;
	float strip = abs(arc + 2.*sin(p.x*.083 + phase*1.95)*cos(x*.053-phase)) -
		(5.+2.2*cos(x*.117 + phase*2.)+3.*recoil);
	return weld(d,max(strip,154.-p.y),8.);
}

// A strand has two fixed endpoints. As it stretches, the middle narrows
// first. After rupture both free ends pull back to their respective anchors.
float strand(vec2 p, vec2 root, vec2 anchor, float width, float delay) {
	vec2 axis = anchor - root;
	float len = max(length(axis),.01);
	vec2 dir = axis / len;
	float u = clamp(dot(p-root,dir)/len,0.,1.);
	float age = snap-delay;
	float gap = smoothstep(0.,.27,age)*(1.-smoothstep(.66,.86,snap));
	float cut = .48 + .08*sin(root.x);
	if (u < cut) {
		u = min(u,cut*(1.-gap));
	} else {
		u = max(u,mix(cut,1.,gap));
	}
	float ends = abs(2.*u - 1.);
	float volume = clamp(25./len,.1,1.);
	float radius = width * (.1 + .56 * volume + .64 * ends*ends*ends);
	vec2 line = root + u*axis;
	line.x += sin(u*3.14159)*(6.*sin(phase*3.+root.x) + 10.*recoil);
	float d = length(p-line) - radius;
	d = weld(d,oval(p - root,vec2(width*1.5,width*.58)),width*.64);
	d = weld(d,oval(p - anchor,vec2(width*2.1,width*.48)),width*.68);
	if (age > 0. && age < .51) {
		vec2 debris = mix(root,anchor,cut) + vec2(sin(root.x)*88.,386.*age-68.)*age;
		d = min(d,length(p-debris) - width*.32*(1.-smoothstep(.25,.51,age)));
		d = min(d,length(p-debris-vec2(34.,-83.)*age) - 2.7*(1.-smoothstep(.15,.42,age)));
	}
	return d;
}

void fragment() {
	vec2 p = UV * vec2(512.,640.) - vec2(256.,232.);
	float d = edge(p);
	if (p.y > 140.) {
		vec2 tangent = vec2(cos(angle),-sin(angle));
		vec2 floor_delta = p-foot;
		vec2 floor_pos = vec2(dot(floor_delta,tangent),dot(floor_delta,vec2(-tangent.y,tangent.x)));
		float pool = oval(floor_pos, vec2(117.+7.*sin(phase*2.),6.5+recoil*3.));
		d = weld(d,pool,7.);
		d = weld(d,strand(p,vec2(-96.,199.),foot-95.*tangent,11.,.08),9.);
		d = weld(d,strand(p,vec2(-25.,199.),foot-46.*tangent,19.,.14),10.);
		d = weld(d,strand(p,vec2(14.,200.),foot+4.*tangent,8.,.0),7.);
		d = weld(d,strand(p,vec2(91.,199.),foot+73.*tangent,14.,.04),9.);
	}
	// Toon shading across the thickness, with a moving reflection on wet edges.
	vec2 gradient = vec2(dFdx(d),dFdy(d));
	float light = dot(normalize(gradient + vec2(.0001)),vec2(-.56,-.83));
	float deep = smoothstep(-13.,-2.,d);
	float ripple = sin(.087*p.x-.047*p.y+phase*2.) * cos(.042*p.x+.08*p.y-phase*1.3);
	vec3 c = mix(vec3(.14,.39,.045),vec3(.59,.85,.026),.51 + .28*ripple + .19*deep);
	c = mix(c,vec3(.8,1.,.13),smoothstep(.32,.42,light)*deep*.86);
	c = mix(c,vec3(.83,1.,.25),smoothstep(.35,.5,-light)*(1.-smoothstep(1.,3.3,abs(d+2.8)))*.88);
	float glint = smoothstep(.69,.85,light) * (1.-smoothstep(.3,1.5,abs(d+2.6)));
	c += vec3(.55,.55,.73)*glint;
	c = mix(c,vec3(.05,.19,.046),smoothstep(-1.35,.16,d));
	float film = 1.-smoothstep(.25,1.3,d);
	float glow = .26*exp(-max(0.,d)*.105)*(1.-smoothstep(21.,39.,d));
	COLOR *= vec4(mix(vec3(.41,.77,.058),c,film), max(glow,film));
}
