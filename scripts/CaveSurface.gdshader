shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 mineral : source_color;
uniform vec3 water : source_color;
uniform int biome;
varying vec3 world_pos;
varying vec3 world_n;

// UV.x identifies the surface. UV.y stores the wet edge / emission strength.
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = MODEL_NORMAL_MATRIX * NORMAL;
}

vec3 stone(vec3 p, vec3 w) {
	return texture(grain,p.zy).rgb*w.x + texture(grain,p.xz).rgb*w.y + texture(grain,p.xy).rgb*w.z;
}

void fragment() {
	// Cut away only the rock between the follow camera and a nearby hero.
	vec3 focus = INV_VIEW_MATRIX[3].xyz - vec3(0.0,9.0,10.0);
	vec3 rel = world_pos-focus;
	float sight = length(vec2(rel.x,rel.y - 0.9*rel.z - 0.8));
	if (rel.z>0.3 && world_pos.y>0.65 && sight<1.65) {
		float stipple = fract(dot(floor(FRAGCOORD.xy),vec2(0.75488,0.56984)));
		if (stipple > smoothstep(0.86,1.65,sight)) { discard; }
	}
	vec3 n = normalize(world_n);
	vec3 w = pow(abs(n),vec3(5.0));
	w /= max(dot(w,vec3(1.0)),0.001);
	vec3 p = world_pos;
	vec3 coarse = stone(p*0.037,w);
	vec3 medium = stone(p*0.18 + coarse.r*0.027,w);
	vec3 fine = stone(p*0.85,w);
	vec3 base = COLOR.rgb;
	float bump = 0.0;
	float damp = 0.0;
	ROUGHNESS = 0.87;
	if (UV.x < 1.5) {
		bool floor_rock = UV.x < 0.5;
		float crack = 1.0-smoothstep(0.012,0.079,medium.g+fine.r*0.08-0.04);
		float grainy = (fine.r-0.5)*0.45 + (fine.b-0.5)*0.3;
		float sediment = p.y*3.1 + coarse.r*1.65 + p.x*0.095 + p.z*0.047 + medium.r*0.32;
		float seam = smoothstep(0.36,0.49,abs(fract(sediment)-0.5));
		float layers = floor_rock ? 0.0 : seam*0.32;
		float weathering = texture(grain,p.xz*0.134 + vec2(0.7,0.5)).b;
		base *= max(0.12,0.02+coarse.r*0.87+medium.r*0.83+grainy-layers-crack*0.33);
		if (floor_rock) {
			float silt = smoothstep(0.28,0.7,weathering*0.66+medium.b*0.34);
			base *= mix(vec3(0.62,0.66,0.72),vec3(1.13,1.06,0.98),silt);
		}
		float deposit = smoothstep(0.47,0.76,coarse.b*0.64+medium.b*0.36+grainy*0.43);
		if (biome == 0 || biome == 3) {
			float coat = deposit * smoothstep(0.08,0.87,n.y+medium.r*0.45);
			base = mix(base, mineral*(0.5+fine.b)*COLOR.a,coat*0.72);
		} else {
			base = mix(base,base*0.54+mineral*0.19,deposit*0.63);
		}
		float pools = UV.y + (coarse.r-0.5)*0.56 + (medium.r-0.5)*0.19 + grainy*0.17;
		damp = smoothstep(0.33,0.68,pools);
		base *= 1.0 - damp*0.37;
		ROUGHNESS = mix(0.91,0.34,damp);
		bump = coarse.r*0.18+medium.r*0.085+fine.r*0.027 - layers*0.064-crack*0.013;
		if (floor_rock) {
			float wet = smoothstep(0.67,0.7,pools);
			float edge = smoothstep(0.6,0.68,pools)*(1.0-smoothstep(0.68,0.74,pools));
			float ripples = texture(grain,p.xz*0.38 + vec2(0.0,TIME*0.022)).r;
			float ripples2 = texture(grain,p.zx*0.27 - TIME*0.015).b;
			float crest = smoothstep(0.53,0.78,ripples*0.5+ripples2*0.5);
			base = mix(base,water*(0.28+crest*0.38)+vec3(0.04)*edge,wet);
			ROUGHNESS = mix(ROUGHNESS,0.12,wet);
			bump = mix(bump,(ripples+ripples2)*0.019,wet);
			if (biome == 1) {
				EMISSION = wet * (vec3(1.0,0.105,0.006)*(0.32+crest*2.7)+vec3(1.0,0.44,0.02)*edge*1.8);
			} else {
				float reflection = texture(grain,(p.xz+vec2(ripples,ripples2)*0.34)*vec2(0.072,0.18)).r;
				EMISSION = wet*water*(0.02+pow(reflection,3.0)*1.5+crest*0.14);
			}
		}
	} else if (UV.x < 2.5) {
		// Fractured, translucent-looking crystal facets.
		float rim = pow(1.0-abs(dot(NORMAL,VIEW)),3.0);
		base *= 0.32+medium.b*0.64;
		ROUGHNESS = 0.21;
		EMISSION = COLOR.rgb*(UV.y+rim*0.24+fine.r*0.04);
		bump = fine.r*0.003;
	} else {
		base *= 0.66+fine.r*0.6;
		EMISSION = base*UV.y;
	}
	// Screen derivatives convert the stone relief to a tangent-free bump normal.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy,NORMAL);
	vec3 r2 = cross(NORMAL,dx);
	float det = dot(dx,r1);
	vec3 grad = sign(det)*(dFdx(bump)*r1+dFdy(bump)*r2);
	NORMAL = normalize(max(abs(det),0.0000001)*NORMAL - grad*0.66);
	ALBEDO = base;
}
