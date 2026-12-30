shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/CameraCutaway.gdshaderinc"
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 river;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	if (UV.x > 4.5) {
		// Rooted grass and wheat bend under the same travelling gusts as the leaves.
		float wave = sin(TIME*1.6+dot(world_pos.xz,vec2(0.7,0.42)));
		float breeze = wave*0.063+0.026*sin(TIME*2.7+world_pos.z*1.8);
		VERTEX.x += breeze*(UV.x<5.5 ? 0.6 : VERTEX.y);
	}
}

void fragment() {
	if (UV.x>0.5 && UV.x<5.5 && cutaway(world_pos,FRAGCOORD.xy)) { discard; }
	vec3 albedo = COLOR.rgb;
	if (UV.x<0.5) {
		vec2 p = world_pos.xz;
		float lawn = texture(grain,p/28.0).r;
		float meadow = texture(grain,p/9.0).b;
		vec3 soil = texture(grain,p/3.5).rgb;
		float edge = abs(UV.y) + (meadow-0.5)*0.92 + (soil.r-0.45)*0.6;
		float trail = 1.0-smoothstep(0.97,1.67,edge);
		vec3 green = mix(vec3(0.024,0.075,0.028),vec3(0.195,0.279,0.064),smoothstep(0.19,0.8,lawn*0.67+meadow*0.33));
		vec3 dirt = mix(vec3(0.18,0.098,0.046),vec3(0.46,0.313,0.154),meadow);
		dirt *= 1.0-0.17*(1.0-smoothstep(0.0,0.24,abs(edge-0.65)));
		albedo *= mix(green,dirt,trail)*(0.73+soil.r*0.37+soil.b*0.16+soil.g*0.14);
		if (river.y > 0.0) {
			float bank = abs(p.x - river.x - river.y*sin(p.y*0.066+river.z) - 3.0*sin(p.y*0.15+river.z)) + (soil.b-0.5)*0.45;
			float ripple = texture(grain,p/4.0+vec2(0.0,TIME*0.06)).r;
			vec3 water = mix(vec3(0.025,0.15,0.17),vec3(0.22,0.52,0.45),ripple);
			albedo = mix(albedo,dirt*1.25,1.0-smoothstep(3.0,3.8,bank));
			albedo = mix(albedo,water,1.0-smoothstep(2.35,2.85,bank));
		}
	} else if (UV.x<4.5) {
		albedo *= 0.63+texture(grain,world_pos.xz/3.1+world_pos.y*0.29).r*0.68;
		if (UV.x > 2.5 && UV.x < 3.5) { EMISSION = albedo * UV.y; }
	} else {
		if (UV.x<5.5) {
			float shade = texture(grain,world_pos.xz*0.26+world_pos.y*0.17).r;
			albedo *= 0.48+shade*0.76;
		} else if (UV.x<6.5) {
			albedo *= 0.68;
		}
		EMISSION = albedo*0.08;
	}
	ALBEDO = albedo;
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
}
