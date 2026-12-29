shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float age;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// All transient glows share a draw call. UV2 contains brush type and intensity.
void fragment() {
	vec2 p = UV*2.0-1.0;
	float brush = UV2.x;
	vec3 ink = COLOR.rgb;
	float coverage = 0.0;
	if (brush < 0.5) {
		// Feathered light, with a small bright core.
		float r = max(0.0,1.0-dot(p,p));
		coverage = pow(r,3.0)*0.34 + pow(r,14.0)*0.66;
	} else if (brush < 1.5) {
		// Narrow highlight and soft falloff across a curved ribbon.
		float v = max(0.0,1.0-abs(p.y));
		coverage = v*v*(0.6+1.15*v*v);
	} else if (brush < 2.5) {
		// A flame is anchored at the base of its quad. Two rising noise
		// fields bend the tongues and break the top into separate wisps.
		vec2 seed = vec2(world_pos.x*0.019,world_pos.z*0.036);
		vec2 st = vec2(p.x*0.19, UV.y*0.51 - age*1.35) + seed;
		float swirl = texture(clouds,st*0.44).r - 0.5;
		float detail = texture(clouds,st+swirl*0.23).r;
		float grit = texture(clouds,st*2.3-vec2(0,age*0.66)).r;
		float t = UV.y;
		float x = p.x + 0.88*swirl*t + (detail-0.5)*0.49;
		float burn = 1.0-length(vec2(x*(1.12+t*0.83),(t-0.24)*1.58));
		burn += (detail-0.48)*0.83 + (grit-0.48)*0.43;
		coverage = smoothstep(0.01,0.32,burn)*smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.77,1.0,t));
		ink = mix(vec3(1.0,0.027,0.001),vec3(1.0,0.28,0.008),smoothstep(0.25,0.75,burn));
		ink = mix(ink,vec3(1.0,0.85,0.275),smoothstep(0.74,1.04,burn));
	} else if (brush < 3.5) {
		// Turbulent corona around the moving fireball.
		float r = length(p);
		float noise = texture(clouds,p*0.25+vec2(age*0.53,age*0.23)).r;
		float heat = 1.0-r+(noise-0.5)*0.54;
		coverage = smoothstep(0.05,0.34,heat)*(1.0-smoothstep(0.78,1.0,r));
		ink = mix(vec3(1.0,0.048,0.002),vec3(1.0,0.24,0.004),smoothstep(0.15,0.58,heat));
		ink = mix(ink,vec3(1.0,0.93,0.57),smoothstep(0.63,0.91,heat));
	} else if (brush < 4.5) {
		// Faint eddies in the spray, wind and rock dust.
		float vapor = texture(clouds,UV*0.41+world_pos.xz*0.061-age*0.08).r;
		coverage = pow(max(0.0,1.0-dot(p,p)),2.0)*smoothstep(0.22,0.75,vapor);
	} else if (brush < 5.5) {
		// Narrow luminous edges on translucent plates.
		float rim = smoothstep(0.77,1.0,UV.y);
		coverage = 0.03+rim*rim*0.88;
	} else if (brush < 6.5) {
		// Flame swept backwards from a moving projectile. UV.x measures
		// distance back from the core, UV.y crosses its wake.
		float x = UV.x;
		vec2 st = vec2(x*0.68-age*2.7,p.y*0.17);
		float eddy = texture(clouds,st*0.48).r-0.5;
		float grain = texture(clouds,st+eddy*0.24).r;
		float edge = 1.0-abs(p.y+eddy*0.74) + (grain-0.58)*1.48;
		float heat = edge - x*0.74;
		coverage = smoothstep(0.08,0.44,heat)*(1.0-smoothstep(0.62,1.0,abs(p.y)));
		coverage *= (1.0-smoothstep(0.68,1.0,x))*smoothstep(0.0,0.14,x);
		ink = mix(vec3(1.0,0.022,0.0),vec3(1.0,0.41,0.013),smoothstep(0.29,0.83,heat));
	} else {
		// Flowing, broken bands of specular foam on a blue water column.
		vec2 st = vec2(UV.x*0.78-age*1.6,p.y*0.32);
		float ripple = texture(clouds,st*0.53).r-0.5;
		float n = texture(clouds,st + ripple*0.31).r;
		float dist = abs(p.y + 0.39*ripple + 0.15*(n-0.5));
		float foam = smoothstep(0.59,0.76,n+0.12*dist);
		float glint = exp(-85.0*pow(abs(dist-0.42-ripple*0.39),2.0));
		ink = mix(vec3(0.001,0.065,0.85),vec3(0.015,0.54,1.0),n);
		ink += vec3(0.49,0.82,1.0)*(foam+glint*0.62);
		coverage = (1.0-smoothstep(0.42,0.81,dist))*(1.0-smoothstep(0.8,1.0,abs(p.y)));
	}
	ALBEDO = ink*UV2.y;
	ALPHA = clamp(coverage,0.0,1.0);
}
