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

// Two slow overhangs at the bevel leave the vertical rails and type plaque clear.
float drip(vec2 p, float h, float r, float sway) {
	float u = clamp(p.y / h,0.,1.);
	p.x -= u*u*sway;
	float bulb = length(p - vec2(0.,h)) - r;
	float neck = abs(p.x) - r*(.48 + 1.7*pow(1.-u,3.));
	neck = max(neck, max(-p.y,p.y-h));
	float lip = oval(p,vec2(2.75*r,r*1.05));
	return weld(lip, weld(bulb,neck,r*.62),r*1.2);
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
	float tension = smoothstep(9.,70.,len);
	float radius = width * (.16 + 1.2/max(len,7.) + .47 * ends*ends*ends);
	vec2 line = root + u*axis;
	line.x += sin(u*PI)*tension*(3.6*sin(phase*2.6+root.x) + 7.*recoil);
	float d = length(p-line) - radius;
	if (age > 0. && age < .44) {
		vec2 debris = mix(root,anchor,cut) + vec2(sin(root.x)*40.,344.*age-38.)*age;
		float bead = width * .34 * smoothstep(0.,.08,age) - 9.*smoothstep(.24,.44,age);
		d = min(d,length(p-debris) - bead);
	}
	return d;
}

void fragment() {
	vec2 p = UV * vec2(512.,640.) - vec2(256.,232.);
	float d;
	if (p.y < 130.) {
		float motion = lift + .72*recoil;
		float sway = clamp(foot.x/34.,-1.,1.);
		float left = 18. + 5.*sin(phase*1.85+1.7) + 5.*motion;
		float right = 34. + 9.*sin(phase*1.54) + 12.*motion;
		d = min(drip(p-vec2(-60.,10.),left,5.5,1.8*sin(phase*1.45)+3.*sway),
		        drip(p-vec2(78.,10.),right,7.4,2.6*sin(phase*1.6)+7.*sway));
	} else {
		// At rest the three strands merge into one shallow contact patch.
		vec2 tangent = vec2(cos(angle),-sin(angle));
		vec2 floor_delta = p-foot;
		vec2 floor_pos = vec2(dot(floor_delta,tangent),dot(floor_delta,vec2(-tangent.y,tangent.x)));
		float pool = oval(floor_pos,vec2(73.+3.*sin(phase*1.7),4.+recoil));
		float lip = oval(p-vec2(0.,203.),vec2(76.,4.8+recoil));
		d = weld(lip,pool,8.);
		d = weld(d,strand(p,vec2(-54.,204.),foot-54.*tangent,7.,.0),7.);
		d = weld(d,strand(p,vec2(-13.,204.),foot-15.*tangent,12.,.13),9.);
		d = weld(d,strand(p,vec2(49.,204.),foot+51.*tangent,9.,.065),7.);
		float separation = length(foot-vec2(0.,211.));
		vec2 contact = p-vec2(-4.,206.) - .45*(foot-vec2(0.,211.));
		contact.y -= 1.6*sin(contact.x*.049+phase*1.7);
		float rest = oval(contact,vec2(70.,5.7));
		rest = weld(rest,length(contact-vec2(-13.+6.*sin(phase),2.))-6.4,8.);
		d = mix(rest,d,smoothstep(0.,17.,separation));
	}
	// Toon shading across the thickness, with a moving reflection on wet edges.
	vec2 gradient = vec2(dFdx(d),dFdy(d));
	float light = dot(normalize(gradient + vec2(.0001)),vec2(-.56,-.83));
	float deep = smoothstep(-13.,-2.,d);
	float ripple = sin(.048*p.x-.038*p.y+phase*1.8);
	vec3 c = mix(vec3(.16,.45,.044),vec3(.61,.84,.026),.48 + .19*ripple + .2*deep);
	c = mix(c,vec3(.74,.94,.11),smoothstep(.2,.65,light)*deep*.76);
	c = mix(c,vec3(.74,.95,.18),smoothstep(.38,.78,-light)*(1.-smoothstep(.5,2.1,abs(d+2.2)))*.85);
	float glint = smoothstep(.65,.95,light) * (1.-smoothstep(.1,1.2,abs(d+2.1)));
	c += vec3(.38,.44,.56)*glint;
	c = mix(c,vec3(.06,.21,.04),smoothstep(-1.1,.22,d));
	float film = 1.-smoothstep(.25,1.3,d);
	float glow = .09*exp(-max(0.,d)*.17)*(1.-smoothstep(6.,18.,d));
	COLOR *= vec4(mix(vec3(.41,.77,.058),c,film), max(glow,film)*smoothstep(2.,12.,p.y));
}
