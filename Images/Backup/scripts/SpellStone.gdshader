shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/CameraCutaway.gdshaderinc"
uniform bool is_wall;
varying vec3 world;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform float heat;
uniform vec3 seam : source_color;
varying vec3 local;
void vertex() {
	local = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	if (is_wall && cutaway(world,FRAGCOORD.xy)) { discard; }
	vec2 uv = vec2(local.x+0.57*local.z,local.y+0.33*local.z);
	float grit = texture(clouds,uv*1.35).r;
	float band = texture(clouds,uv*vec2(0.26,0.43)).r;
	float stripe = local.y*3.0+band*1.2+local.x*0.37+grit*0.075;
	float line = 1.0-smoothstep(0.004,0.047,abs(fract(stripe)-0.5));
	vec3 rock = mix(vec3(0.046,0.028,0.018),vec3(0.37,0.215,0.123),band*grit*1.4);
	ALBEDO = rock*(1.0-line*0.82);
	ROUGHNESS = 0.83;
	EMISSION = heat*seam*(line*2.35+0.09)*smoothstep(0.26,0.64,band+grit*0.27);
}
