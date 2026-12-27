shader_type spatial;
#include "res://scripts/CameraCutaway.gdshaderinc"
uniform vec3 tint : source_color;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	if (cutaway(world_pos,FRAGCOORD.xy)) { discard; }
	ALBEDO = tint;
	EMISSION = tint*0.68;
}
