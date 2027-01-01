shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;

uniform float charge = 0.0;

float stroke(vec2 p, vec2 a, vec2 b) {
	vec2 v = b-a;
	return length(p-a-v*clamp(dot(p-a,v)/dot(v,v),0.0,1.0));
}

// Each sector contains a stem with one of four angular inscriptions.
float rune(vec2 p, float id) {
	float d = stroke(p,vec2(0,-0.16),vec2(0,0.16));
	if (id < 1.0) {
		d = min(d,stroke(vec2(abs(p.x),p.y),vec2(0,0.01),vec2(0.11,0.13)));
	} else if (id < 2.0) {
		d = min(d,stroke(vec2(p.x,abs(p.y-0.05)),vec2(0,0.11),vec2(0.11,0)));
	} else if (id < 3.0) {
		d = min(d,stroke(p,vec2(-0.1,0.09),vec2(0.1,-0.09)));
		d = min(d,stroke(p,vec2(-0.1,-0.09),vec2(0.1,0.09)));
	} else {
		d = min(d,stroke(vec2(abs(p.x),p.y),vec2(0,0.16),vec2(0.11,0.03)));
	}
	return exp(-d*42.0);
}

void fragment() {
	vec2 p = (UV-0.5)*6.0;
	float r = length(p);
	float a = atan(p.y,p.x);
	float t = TIME;
	float lit = smoothstep(0.12,0.65,charge);
	vec3 red = vec3(1.0,0.012,0.022);
	vec3 gold = vec3(1.0,0.52,0.075);
	vec3 tint = mix(red,gold,lit);
	float pulse = 0.85+0.15*sin(t*3.0);
	float rim = min(abs(r-1.34),abs(r-0.75));
	float ticks = step(0.8,cos(a*48.0))*exp(-abs(r-1.255)*26.0);
	// Eight-point compass rose with alternating long and short points.
	float angle = mod(a+PI/8.0,PI/4.0)-PI/8.0;
	vec2 q = vec2(cos(angle),abs(sin(angle)))*r;
	float tip = 0.56+0.14*cos(4.0*(a-angle));
	float rose = stroke(q,vec2(0.23,0.095),vec2(tip,0));
	float core = exp(-rose*48.0)+exp(-abs(r-0.15)*55.0)+exp(-r*9.0);
	vec3 color = tint*pulse*(1.7*exp(-rim*60.0)+0.4*exp(-rim*8.0)+ticks+0.24*exp(-r*r));
	color += mix(red,vec3(1.0,0.91,0.68),lit)*core*2.0;

	float sector = (a+t*0.42)*16.0/TAU;
	float glyph = rune(vec2((fract(sector)-0.5)*0.4,r-1.025),mod(floor(sector),4.0));
	color += mix(gold,vec3(1.0),step(1.0,mod(floor(sector),2.0)))*glyph*lit*2.8;

	// The red front breaks into outward streaks before it fades.
	float wave = r-(0.15+2.55*(1.0-pow(1.0-charge,2.0)));
	float rays = pow(max(0.0,cos(37.0*a+4.0*sin(13.0*a))),12.0);
	float burst = smoothstep(0.0,0.07,charge)*(1.0-charge);
	color += red*burst*(3.0*exp(-abs(wave)*13.0)+rays*4.0*exp(-abs(wave)*3.0));
	ALBEDO = color;
	ALPHA = 1.0-smoothstep(2.7,3.0,r);
}
