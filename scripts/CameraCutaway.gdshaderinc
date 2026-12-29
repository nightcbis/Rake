// The camera ray and focus are supplied in world space, including during jumps.
// Preserve the floor and scenery behind the hero. A stable pixel pattern
// softens the transition without making the entire cave transparent.
uniform vec3 hero_feet;
uniform vec3 camera_eye;
uniform float cutaway_scale = 1.0;
bool cutaway(vec3 world, vec2 pixel) {
	vec3 axis = camera_eye - hero_feet - vec3(0.,1.05,0.);
	vec3 rel = world - hero_feet - vec3(0.,1.05,0.);
	float t = dot(axis,rel) / max(0.001,dot(axis,axis));
	if (world.y < 0.13 || rel.z < 0.04 || t > 1.0) { return false; }
	float width = mix(3.2,2.4,clamp(t,0.0,1.0))*cutaway_scale;
	vec3 offset = rel-axis*t;
	float sight = length(offset*vec3(0.88,1.0,1.0))/width;
	float mask = 1.0-smoothstep(0.68,1.0,sight);
	float stipple = fract(dot(floor(pixel),vec2(0.75488,0.56984)));
	return mask > stipple;
}
