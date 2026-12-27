shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 tile;
void vertex() {
	tile = VERTEX.xz;
}
void fragment() {
	// Concentric inlays and a soft vignette frame the spell demonstration.
	vec2 p = tile;
	float r = length(p);
	float angle = atan(p.y,p.x);
	float noise = texture(grain,p*0.16).r;
	float grit = texture(grain,p*0.85).b;
	float ticks = smoothstep(0.85,1.0,cos(angle*48.0));
	float band = 1.0-smoothstep(0.0,0.06,abs(r-4.95));
	band += 1.0-smoothstep(0.0,0.046,abs(r-5.22));
	band += ticks*(1.0-smoothstep(0.09,0.14,abs(r-5.09)));
	float fade = 1.0-smoothstep(3.0,9.0,r);
	ALBEDO = vec3(0.009,0.026,0.038)*(0.4+noise+grit*0.46)*(0.33+0.67*fade);
	EMISSION = vec3(0.13,0.095,0.058)*band*(0.5+noise)*fade;
	ROUGHNESS = 1.0;
}
