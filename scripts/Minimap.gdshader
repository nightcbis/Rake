shader_type canvas_item;

uniform sampler2D floor_plan : filter_linear, repeat_disable;
uniform bool outdoors = false;
uniform sampler2D features : filter_linear, repeat_disable;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec3 tint : source_color;
uniform vec2 focus;
uniform bool expanded = false;
uniform bool portal_known = false;
uniform vec2 portal_cell;
uniform vec2 chart_size = vec2(196.0);
uniform float zoom = 2.15;

void fragment() {
	vec2 pixel = (UV-0.5)*chart_size;
	float radius = length(pixel);
	if (!expanded && radius>84.0) { discard; }
	vec2 cell = focus + pixel/zoom;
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
	if (outdoors) {
		float mark = texture(features,p).r;
		float rows = 0.5+0.5*cos(cell.x*2.7);
		vec3 crops = vec3(0.67,0.54,0.25)*(0.85+0.15*rows);
		vec3 meadow = vec3(0.23,0.40,0.29);
		vec3 trail = vec3(0.84,0.73,0.51);
		vec3 patch = mix(meadow,crops,smoothstep(0.25,0.46,mark));
		path = mix(patch,trail,smoothstep(0.51,0.78,mark))*(0.78+stone*0.38);
		if (texture(features,p).g>0.5) { path = vec3(0.14,0.47,0.54); }
	}
	vec3 wall = mix(vec3(0.92,0.85,0.69),tint,0.28);
	float light = expanded ? 0.84 : 1.0-smoothstep(4.0,48.0,radius);
	vec3 terrain = mix(path,wall,rim)*(0.76+0.24*light);
	vec3 color = mix(ink,terrain,smoothstep(0.05,0.94,known));
	if (expanded) {
		// The dark paper, contour lines and grid are decorative and never sample
		// hidden terrain. Both views use the exact same discovery texture.
		vec2 q = pixel/480.0;
		float grainy = texture(grain,q*1.35).b;
		float contour = texture(grain,q*0.21).r;
		float line = 1.0-smoothstep(0.01,0.07,abs(fract(contour*13.0)-0.5));
		vec3 paper = vec3(0.029,0.065,0.093)+(grainy-0.4)*0.024+line*0.013;
		vec2 grid = abs(fract(cell/20.0+0.5)-0.5)*20.0*zoom;
		float rule = 1.0-smoothstep(0.0,0.95,min(grid.x,grid.y));
		paper += vec3(0.032,0.043,0.044)*rule*smoothstep(0.6,2.2,zoom);
		vec3 paint = mix(paper,terrain,smoothstep(0.1,0.89,known));
		paint *= 1.0-0.42*smoothstep(0.32,0.73,length(UV-0.5));
		COLOR = vec4(paint,1.0);
	} else {
		color += vec3(0.12,0.10,0.04)*exp(-radius*radius/260.0);
		COLOR = vec4(color,1.0-smoothstep(77.0,84.0,radius));
	}
	if (portal_known) {
		vec2 target = (portal_cell-focus)*zoom;
		if (!expanded && length(target)>68.0) {
			target = normalize(target)*68.0;
		}
		vec2 delta = pixel-target;
		float dist = length(delta*vec2(1.0,0.82));
		float ring = 1.0-smoothstep(0.9,2.1,abs(dist-6.0));
		COLOR.rgb = mix(COLOR.rgb,vec3(0.025,0.10,0.16),1.0-smoothstep(7.5,9.5,dist));
		COLOR.rgb = mix(COLOR.rgb,vec3(0.40,1.0,0.95),ring);
	}
}
