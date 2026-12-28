shader_type canvas_item;
uniform bool select_screen = false;

void fragment() {
	vec2 uv = UV;
	float vignette = smoothstep(0.32,0.78,length(uv-vec2(0.59,0.5)));
	float shade = 0.08 + 0.84*(1.0-smoothstep(0.18,0.72,uv.x));
	shade = mix(shade,0.97,vignette);
	if (select_screen) {
		shade = 0.78+0.15*vignette;
	}
	COLOR = vec4(vec3(0.021,0.047,0.072),shade);
}
