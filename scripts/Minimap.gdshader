shader_type canvas_item;

uniform sampler2D floor_plan : filter_linear, repeat_disable;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec3 tint : source_color;
uniform vec2 focus;

void fragment() {
	vec2 pixel = (UV-0.5)*196.0;
	float radius = length(pixel);
	if (radius>84.0) { discard; }
	vec2 cell = focus + pixel/2.15;
	vec2 texel = 1.0/vec2(textureSize(floor_plan,0));
	vec2 p = cell*texel;
	float known = texture(fog,p).r;
	float floor_value = texture(floor_plan,p).r;
	vec2 dx = vec2(0.85*texel.x,0.0);
	vec2 dy = vec2(0.0,0.85*texel.y);
	float bank = min(min(texture(floor_plan,p+dx).r,texture(floor_plan,p-dx).r),
		min(texture(floor_plan,p+dy).r,texture(floor_plan,p-dy).r));
	float rim = smoothstep(0.1,0.75,floor_value)*(1.0-smoothstep(0.05,0.96,bank));
	float stone = texture(grain,cell/58.0).r;
	vec3 ink = vec3(0.031,0.070,0.096);
	vec3 path = mix(vec3(0.24,0.40,0.42),tint,0.23)*(0.76+stone*0.36);
	vec3 wall = mix(vec3(0.92,0.85,0.69),tint,0.28);
	float light = 1.0-smoothstep(4.0,48.0,radius);
	vec3 terrain = mix(path,wall,rim)*(0.76+0.24*light);
	vec3 color = mix(ink,terrain,smoothstep(0.05,0.94,known));
	color += vec3(0.12,0.10,0.04)*exp(-radius*radius/260.0);
	COLOR = vec4(color,1.0-smoothstep(77.0,84.0,radius));
}
