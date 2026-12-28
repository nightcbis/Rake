shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec3 tint : source_color;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
float band(float r, float at, float width) {
	return 1.0 - smoothstep(0.0,width,abs(r-at));
}
void fragment() {
	vec2 p = (UV-0.5)*2.0;
	float r = length(p);
	float a = atan(p.y,p.x);
	float t = TIME*0.4;
	float edge = 0.80-r;
	float swirl = a + 2.3*r - t*0.32;
	vec2 turn = vec2(cos(swirl),sin(swirl))*r;
	vec2 cloud = texture(grain,turn*0.55+t*0.035).rb;
	float dust = texture(grain,turn*1.1-cloud*0.14-t*0.028).r;
	float spiral = swirl*5.0 - t + cloud.r*4.5 + dust*2.0;
	float veil = pow(sin(spiral)*0.5+0.5,2.0);
	float haze = (0.18+0.18*veil+0.35*dust)*smoothstep(0.08,0.82,r)*cloud.g;
	float gate = exp(-abs(edge)*15.0);
	float ticks = step(0.86,cos(a*48.0+t))*band(r,0.748,0.023);
	float sigils = band(r,0.704+abs(sin(a*6.0-t))*0.034,0.005);
	float line = band(r,0.782,0.007)+band(r,0.689,0.006)+ticks+sigils;
	float wisps = band(r,0.805+sin(spiral+t)*0.034,0.017);
	// A second, slower layer of embers drifts behind the revolving seal.
	vec2 cell = (p+vec2(0.0,t*0.041))*19.0;
	vec2 id = floor(cell);
	vec2 jitter = fract(sin(vec2(dot(id,vec2(12.13,77.89)),dot(id,vec2(62.5,37.78))))*2389.1);
	float spark = (1.0-smoothstep(0.0,0.085,length(fract(cell)-0.25-jitter*0.5)));
	spark *= smoothstep(0.70,0.98,jitter.x)*(0.65+0.35*sin(t*4.0+jitter.y*21.0));
	vec3 flare = mix(tint,vec3(1.0),0.38);
	ALBEDO = vec3(0.004,0.008,0.018) + tint*(gate*(0.78+dust)+haze+wisps*0.55);
	ALBEDO += flare*(line*1.7+spark*3.1+0.22*pow(veil,4.0)*cloud.r*r);
	ALPHA = 1.0-smoothstep(0.81,0.99,r);
}
