extends Node3D

# One short-lived node per cast. All translucent geometry is drawn in one
# surface, and the two earth spells also own a set of solid, lit rocks.
const LIGHT_SHADER = preload("res://scripts/SpellLight.gdshader")
const STONE_SHADER = preload("res://scripts/SpellStone.gdshader")
const RockBuilder = preload("res://scripts/CaveMesh.gd")
const LIFETIMES := {
	"Arcane Bolt": 0.62,
	"Fire Blast": 0.94, "Fireball": 1.15, "Water Stream": 1.28, "Healing Waters": 1.3,
	"Wind Gust": 1.18, "Earth Shield": 15.0, "Fire Shield": 60.0, "Stone Wall": 2.2,
	"Inferno": 3.14, "Cataclysm": 1.57, "Tidal Wave": 1.42, "Tempest": 1.76
}
enum Brush { GLOW, RIBBON, FLAME, ORB, VAPOR, PLATE, WAKE, WATER }
const EMBER := Color(1.0, 0.105, 0.006)
const GOLD := Color(1.0, 0.55, 0.09)
const BLUE := Color(0.018, 0.28, 1.0)
const FOAM := Color(0.28, 0.95, 1.0)
const BREEZE := Color(0.58, 1.0, 0.79)
const UP := Vector3.UP
static var clouds: Texture2D

var spell: String
var caster: Node3D
var skeleton: Skeleton3D
var palm := -1
var origin: Vector3
var target: Vector3
var direction: Vector3
var across: Vector3
var view: Basis
var age := 0.0
var lifetime: float
var surface := ImmediateMesh.new()
var paint := ShaderMaterial.new()
var light := OmniLight3D.new()
var stone := ShaderMaterial.new()
var rocks: Array[MeshInstance3D] = []
var rng := RandomNumberGenerator.new()

func play(which: String, player: Node3D, destination: Vector3) -> void:
	spell = which
	lifetime = LIFETIMES[spell]
	caster = player
	target = to_local(destination)
	origin = to_local(caster.global_position) + UP * 1.2
	direction = (target - origin).slide(UP).normalized()
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	across = direction.cross(UP)
	skeleton = caster.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		palm = skeleton.find_bone("Palm")
	if spell in ["Fireball","Arcane Bolt"]:
		origin = _hand_position()
	_setup_brush()
	if spell in ["Stone Wall","Earth Shield","Cataclysm"]:
		_make_rocks(spell == "Stone Wall")
	sample(0.0)

func _setup_brush() -> void:
	if not clouds:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.024
		noise.fractal_octaves = 5
		var field := noise.get_seamless_image(256, 256, false, false, 0.2)
		field.generate_mipmaps()
		clouds = ImageTexture.create_from_image(field)
	paint.shader = LIGHT_SHADER
	paint.set_shader_parameter("clouds", clouds)
	var strokes := MeshInstance3D.new()
	strokes.mesh = surface
	strokes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strokes)
	light.omni_range = 5.3
	light.omni_attenuation = 1.4
	add_child(light)

func _hand_position() -> Vector3:
	if is_instance_valid(skeleton) and palm >= 0:
		return to_local(skeleton.to_global(skeleton.get_bone_global_pose(palm).origin))
	return to_local(caster.global_position) + UP*1.2

func _process(delta: float) -> void:
	if age + delta >= lifetime or not is_instance_valid(caster):
		queue_free()
		return
	sample(age + delta)

# Use absolute time and repeat the same particle seeds each frame so that
# trajectories are independent of frame rate and never affect game RNG.
func sample(seconds: float) -> void:
	age = seconds
	rng.seed = 3187
	var camera := get_viewport().get_camera_3d()
	view = global_basis.inverse() * camera.global_basis if camera else Basis.IDENTITY
	paint.set_shader_parameter("age", age)
	surface.clear_surfaces()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
	_draw_cast()
	surface.surface_end()

func _draw_cast() -> void:
	match spell:
		"Fire Blast": _blast()
		"Fireball": _fireball()
		"Arcane Bolt": _bolt()
		"Earth Shield": _shield()
		"Fire Shield": _fire_ward()
		"Stone Wall": _wall()
		"Wind Gust": _gust()
		"Healing Waters": _healing()
		"Water Stream": _water()
		"Inferno": _inferno()
		"Cataclysm": _spires()
		"Tidal Wave": _tidal()
		"Tempest": _tempest()

func _shine(p: Vector3, color: Color, strength: float) -> void:
	light.position = p
	light.light_color = color
	light.light_energy = strength

func _vertex(p: Vector3, u: float, v: float) -> void:
	surface.surface_set_uv(Vector2(u, v))
	surface.surface_add_vertex(p)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0 := 0.0, u1 := 1.0) -> void:
	_vertex(a, u0, 0)
	_vertex(b, u1, 0)
	_vertex(c, u1, 1)
	_vertex(a, u0, 0)
	_vertex(c, u1, 1)
	_vertex(d, u0, 1)

func _billboard(p: Vector3, width: float, height: float, color: Color, power: float, brush := Brush.GLOW) -> void:
	var x := view.x * width * 0.5
	var y := view.y * height * 0.5
	surface.surface_set_color(color)
	surface.surface_set_uv2(Vector2(brush, power))
	_quad(p-x-y, p+x-y, p+x+y, p-x+y)

func _glow(p: Vector3, size: float, color: Color, power: float) -> void:
	_billboard(p, size, size, color, power)

func _ribbon(path: PackedVector3Array, width: float, color: Color, power: float, taper := true, brush := Brush.RIBBON) -> void:
	surface.surface_set_color(color)
	surface.surface_set_uv2(Vector2(brush, power))
	var prev := Vector3.ZERO
	var end := path.size() - 1
	for i in path.size():
		var tangent := path[mini(i+1, end)] - path[maxi(0, i-1)]
		var offset := view.z.cross(tangent).normalized() * width * 0.5
		if taper:
			offset *= sqrt(maxf(0.0, sin(PI * i / end)))
		if i > 0:
			_quad(path[i-1]-prev, path[i]-offset, path[i]+offset, path[i-1]+prev, float(i-1)/end, float(i)/end)
		prev = offset

func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))

func _ripple(center: Vector3, radius: float, width: float, color: Color, power: float) -> void:
	var path := PackedVector3Array()
	for i in 41:
		path.append(center + _radial(TAU * i / 40.0) * radius)
	_ribbon(path, width, color, power, false)

func _sparks(p: Vector3, t: float, speed: float, count: int, color: Color) -> void:
	for i in count:
		var velocity := (_radial(i*2.4) * rng.randf_range(0.28, 1.0) + UP * rng.randf_range(0.2, 1.45)) * speed
		var pos := p + velocity*t - UP*6.8*t*t
		var fade := 1.0 - smoothstep(0.08, rng.randf_range(0.31, 0.71), t)
		if pos.y <= 0.04 or fade <= 0.0:
			continue
		var length := (velocity - UP*13.6*t) * 0.045
		_ribbon(PackedVector3Array([pos-length, pos, pos+length*0.25]), 0.043, color, fade*3.4)
		_glow(pos, 0.18, color, fade*1.35)

func _blast() -> void:
	var start := origin.slide(UP)
	var reach := minf(start.distance_to(target),6.0)
	var front := smoothstep(-0.06, 0.39, age)
	var fade := 1.0 - smoothstep(0.39, lifetime, age)
	_shine(start + direction*reach*front + UP, Color("ff722c"), fade*6.5)
	# Flames ignite in succession from the palm to the widening fire front.
	for i in 5:
		var ray := direction.rotated(UP, (i-2)*0.205)
		var crack := PackedVector3Array()
		for j in 8:
			var u := (j+1)*0.125
			var base := start + ray*reach*u + across*rng.randf_range(-0.16, 0.16) + UP*0.095
			crack.append(base.lerp(start + UP*0.1, 1.0-front))
			var elapsed := age - 0.29*u
			var flame := smoothstep(-0.07, 0.09, elapsed) * (1.0-smoothstep(0.16, 0.61, elapsed))
			var h := (0.73+u*2.35) * rng.randf_range(0.65, 1.24) * flame
			if h > 0.04 and (j >= 4 or i % 2 == 0):
				_billboard(base + view.y*h*0.4, 0.57+h*0.46, h, EMBER, flame*0.92, Brush.FLAME)
				_glow(base, 1.3, EMBER, flame*0.72)
		_ribbon(crack, 0.12, GOLD, fade*2.0)
		_sparks(start + ray*reach*front + UP*0.36, age*0.72, 4.1, 10, GOLD)
	_glow(_hand_position(), 2.1, EMBER, 2.3*(1.0-smoothstep(0.0, 0.28, age)))

func _arc(u: float) -> Vector3:
	return origin.lerp(target + UP*0.72, u) + UP*sin(u*PI)*0.82

func _bolt() -> void:
	var flight := flight_time()
	var u := minf(1.0, age / flight)
	var end := target + UP*0.95
	var head := origin.lerp(end,u)
	var fade := 1.0 - smoothstep(flight,flight+0.15,age)
	var violet := Color("a571ff")
	var tail := PackedVector3Array()
	for i in 9:
		var t := maxf(0.0,u-(8-i)*0.035)
		tail.append(origin.lerp(end,t)+across*sin(t*24.0)*0.07*(1.0-i/8.0))
	_ribbon(tail,0.19,violet,2.1*fade)
	_glow(head,0.94,violet,2.5*fade)
	_glow(head,0.34,Color("d9faff"),3.2*fade)
	_shine(head,violet,1.8*fade)
	if age >= flight:
		_sparks(head,age-flight,2.0,6,violet)

func _fireball() -> void:
	var flight := flight_time()
	var u := minf(1.0, age / flight)
	var head := _arc(u)
	var time := maxf(0.0, age-flight)
	var burn := 1.0 - smoothstep(0.0, 0.23, time)
	_shine(head, Color("ff7026"), (4.7+sin(age*45.0)*0.45+time*17.0)*(1.0-smoothstep(0.05, 0.44, time)))
	# Shape the wake along the flight arc so it bends and burns away
	# from the front as the projectile bursts.
	var wake := PackedVector3Array()
	for i in 19:
		var v := i/18.0
		wake.append(_arc(maxf(0.0, u-v*0.74+time*2.5*v)))
	_ribbon(wake, 1.69, EMBER, burn*1.72, true, Brush.WAKE)
	for i in 33:
		var v := fposmod(rng.randf()+age*1.14, 1.0)*0.82
		var p := _arc(maxf(0.0, u-v)) + across*rng.randf_range(-0.49, 0.49)
		p += UP*(rng.randf_range(-0.3, 0.45)+v*v*0.63)
		var spark := burn * sin(PI*v/0.82)
		_glow(p, rng.randf_range(0.076, 0.19), GOLD, spark*3.4)
		if i % 3 == 0:
			_billboard(p, 0.8, 0.77, EMBER, spark*(1.0-v)*0.84, Brush.VAPOR)
	var diameter := 1.72 + sin(age*36.0)*0.06 + time*8.0
	_glow(head, diameter*2.3, EMBER, burn*0.47)
	_billboard(head, diameter, diameter, Color.WHITE, 1.75*burn, Brush.ORB)
	if time > 0:
		_sparks(head, time, 6.4, 49, GOLD)
		for i in 12:
			var base := target + _radial(i*2.4)*time*rng.randf_range(2.0, 5.3) + UP*0.15
			var h := rng.randf_range(1.35, 3.2)*(1.0-smoothstep(0.08, 0.55, time))
			_billboard(base + view.y*h*0.44, 1.4, h, EMBER, h*0.57, Brush.FLAME)
			_billboard(base + UP*(time*3.1), 1.6, 1.6, EMBER, h*0.22, Brush.VAPOR)

func _water() -> void:
	origin = _hand_position()
	var start := smoothstep(0.57, 0.93, age)
	var end := smoothstep(-0.02, 0.34, age)
	var jet := 1.0-smoothstep(0.64, 0.94, age)
	var hit := target + UP*0.16
	_glow(origin, 1.0, FOAM, jet*1.5)
	_shine(origin.lerp(hit, end) + UP*0.74, Color("42baff"), (1.0-smoothstep(0.82, lifetime, age))*4.3)
	for i in 4:
		var strand := PackedVector3Array()
		for j in 25:
			var u := lerpf(start, end, j/24.0)
			var angle := u*(7.2+i*1.13) - age*12.0 + i*TAU/3.0
			var center := origin.lerp(hit, u) + UP*sin(u*PI)*1.25
			var r := (0.16+0.26*sin(u*PI)) * (0.0 if i == 0 else 1.0)
			var p := center + (across*cos(angle) + UP*sin(angle))*r
			strand.append(p)
			if i != 0 and j % 4 == 0:
				_glow(p+(p-center)*rng.randf_range(0.9, 2.4), rng.randf_range(0.095, 0.26), FOAM, jet*2.2)
		if i == 0:
			_ribbon(strand, 1.68, BLUE, jet*0.47)
			_ribbon(strand, 1.05, FOAM, jet*1.18, true, Brush.WATER)
		else:
			_ribbon(strand, 0.23, BLUE, jet*0.65)
			_ribbon(strand, 0.058, FOAM, jet*1.1)
	if age < 0.29:
		return
	var spray := smoothstep(0.29, 0.39, age)*(1.0-smoothstep(0.83, 1.1, age))
	_glow(hit, 2.45, BLUE, spray*1.85)
	# The jet breaks into a crown of foaming arcs and free-falling droplets.
	for i in 15:
		var ray := _radial(i*2.4)*rng.randf_range(0.96, 2.05)
		var height := rng.randf_range(0.48, 1.31) * spray
		var path := PackedVector3Array()
		var t := fposmod(age*2.6 + i*0.37, 1.0)
		for j in 10:
			var u := j*(0.52+t*0.48)/9.0
			path.append(hit + ray*u + UP*height*4.0*u*(1.0-u))
		_ribbon(path, 0.18, FOAM, spray*1.4)
		_glow(hit + ray*1.33*t + UP*height*6.4*t*(1.0-t), 0.185, FOAM, spray*3.8)
	for i in 3:
		var t := clampf((age-0.29-i*0.19)/0.61, 0.0, 1.0)
		_ripple(hit, 0.25+t*2.18, 0.105, FOAM, maxf(0, sin(PI*t))*0.9)

func _gust() -> void:
	var travel := smoothstep(-0.02, 0.97, age)
	var center := front_at(age)
	var fade := smoothstep(-0.09, 0.14, age)*(1.0-smoothstep(0.82, lifetime, age))
	var swell := 0.62+0.58*travel
	_shine(center+UP*1.35, Color("c5a5ff"), fade*2.55)
	# Expanding, tilted funnel. The short arcs rotate faster near its foot.
	for i in 12:
		var path := PackedVector3Array()
		var level := i/12.0
		for j in 17:
			var u := j/16.0
			var h := (level + u*0.32)*2.65
			var angle := i*2.39 - age*(11.0-level*5.0) - u*3.86
			var radius := (0.25+h*0.5+sin(i*4.6)*0.16)*swell
			var p := center + UP*(0.14+h) + _radial(angle)*radius + direction*h*0.31
			path.append(p)
		_ribbon(path, 0.53, Color(0.52, 0.29, 1.0), fade*0.53)
		_ribbon(path, 0.095 if i % 3 else 0.185, BREEZE, fade*1.05)
	for i in 34:
		var h := fposmod(age*2.7 + i*0.74, 3.2)
		var angle := i*2.42 - age*(9.6-h*1.45)
		var p := center + direction*h*0.31 + UP*h + _radial(angle)*(0.55+h*0.52)*swell
		var leaf := _radial(angle+PI*0.5)*rng.randf_range(0.06, 0.19)
		_ribbon(PackedVector3Array([p-leaf, p+UP*0.048, p+leaf]), 0.12, Color(0.46, 1.0, 0.14), fade*1.54)
		if i % 3 == 0:
			_billboard(p, 1.75, 1.35, BREEZE, fade*0.24, Brush.VAPOR)

func _make_rocks(wall: bool) -> void:
	rng.seed = 495
	stone.shader = STONE_SHADER
	stone.set_shader_parameter("is_wall",wall)
	stone.set_shader_parameter("clouds", clouds)
	stone.set_shader_parameter("seam", Color("ffac38") if spell!="Earth Shield" else Color("beff72"))
	for i in (7 if spell=="Earth Shield" else 21):
		var builder := RockBuilder.new(rng)
		if spell=="Cataclysm":
			builder.formation(UP*-0.39,Vector3(0.43,rng.randf_range(1.57,3.17),0.42),Color.WHITE,2)
		elif wall and i < 9:
			var h := 3.34 - absf(i-4)*0.32 + rng.randf_range(-0.32, 0.32)
			var lean := Vector3((i-4)*0.092, 0.0, rng.randf_range(-0.18, 0.18))
			builder.formation(UP*-0.43, Vector3(0.51, h+0.43, 0.54), Color.WHITE, 3, lean)
		else:
			var size := rng.randf_range(0.085, 0.22) if wall else rng.randf_range(0.18, 0.31)
			builder.formation(UP*-size, Vector3(size, size*2.4, size), Color.WHITE, 1)
		builder.finish(self, stone)
		rocks.append(get_child(-1) as MeshInstance3D)

func _wall() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		stone.set_shader_parameter("hero_feet",caster.global_position)
		stone.set_shader_parameter("camera_eye",camera.global_position)
	var heat := 1.0 - smoothstep(1.7, lifetime, age)
	stone.set_shader_parameter("heat", heat*(0.86+sin(age*5.0)*0.14))
	_shine(target+UP*1.55-direction, Color("ff9c4a"), heat*5.1)
	for i in 9:
		var offset := i-4
		var t := age-absf(offset)*0.054
		var rise := smoothstep(-0.03, 0.24, t)*(1.0-smoothstep(1.7, lifetime, age+absf(offset)*0.042))
		var p := target + across*offset*0.7 + direction*rng.randf_range(-0.2, 0.2)
		var column := rocks[i]
		column.rotation.y = atan2(-across.z, across.x)
		column.position = p - UP*(1.0-rise)*4.0
		_glow(p+UP*0.2-direction*0.51, 1.45, GOLD, rise*heat*0.77)
		var dust := smoothstep(-0.05, 0.16, t)*(1.0-smoothstep(0.22, 0.76, t))
		for side in [-1.0, 1.0]:
			var plume: Vector3 = p + direction*side*(0.4+t) + UP*(0.24+t)
			_billboard(plume, 2.8, 2.15, Color(0.85, 0.55, 0.27), dust*0.62, Brush.VAPOR)
		_sparks(p - direction*0.52, t if t >= 0.0 else 1.0, 4.0, 5, GOLD)
	for i in range(9, rocks.size()):
		var t := age - i%4*0.056
		var v := rng.randf_range(3.2, 7.15)
		var p := target + across*rng.randf_range(-3.2, 3.2) - direction*(0.35+2.55*t)
		rocks[i].position = p + UP*(v*t-8.6*t*t)
		rocks[i].rotation = Vector3(t*4.0, i, t*7.0)
		rocks[i].visible = t > 0.0 and rocks[i].position.y > 0.0

func _healing() -> void:
	var feet := to_local(caster.global_position) + UP*0.075
	var t := age/lifetime
	var power := smoothstep(-0.06,0.13,t)*(1.0-smoothstep(0.61,1.0,t))
	var mint := Color(0.08,1.0,0.48)
	_shine(feet+UP,mint,3.8*power)
	_ripple(feet,1.2*sqrt(t)+0.26,0.15,FOAM,1.6*power)
	_ripple(feet,1.35-0.62*t,0.085,mint,1.8*power)
	# Two streams coil up and inward as water gathers around the caster.
	for i in 2:
		var path := PackedVector3Array()
		for j in 35:
			var u := j/34.0
			var a := i*PI+t*6.2+u*5.7
			var h := (0.32+t*2.35)*u
			path.append(feet+UP*h+_radial(a)*(1.1-0.51*u))
		_ribbon(path,0.43,BLUE,0.96*power,true,Brush.WATER)
		_ribbon(path,0.064,FOAM,1.26*power)
	for i in 7:
		var u := fposmod(t*1.14+i/7.0,1.0)
		var p := feet+_radial(2.4*i+t*0.7)*(0.88+0.29*sin(i))+UP*(0.37+u*2.48)
		var energy := power*sin(u*PI)
		_glow(p,0.75,mint,energy*1.42)
		for axis: Vector3 in [view.x,view.y]:
			_ribbon(PackedVector3Array([p-axis*0.16,p,p+axis*0.16]),0.135,mint,energy*3.6,false)

func _fire_ward() -> void:
	var feet := to_local(caster.global_position)+UP*0.08
	var strength := smoothstep(-0.09,0.27,age)*(1.0-smoothstep(lifetime-0.42,lifetime,age))
	_shine(feet+UP,Color("ff6d28"),strength*2.35)
	_ripple(feet,1.22,0.13,GOLD,strength*1.65)
	for i in 12:
		var angle := i*TAU/12+age*1.86
		var p := feet+_radial(angle)*1.19
		var h := 0.66+0.31*sin(i*1.72+age*6.6)
		_billboard(p+UP*h*0.40,0.53,h,EMBER,strength*0.95,Brush.FLAME)
		var u := fposmod(age*0.63+float(i)/12,1)
		_glow(feet+_radial(angle+u*1.3)*(1.26-u*0.36)+UP*2.45*u,0.16,GOLD,strength*2.6*sin(u*PI))
	for i in 3:
		var path := PackedVector3Array()
		for j in 19:
			var u := float(j)/18.0
			var a := i*TAU/3.0+age*2.25-u*1.82
			path.append(feet+_radial(a)*(1.25-0.28*u)+UP*(0.27+u*1.7))
		_ribbon(path,0.28,EMBER,strength*1.52)
		_ribbon(path,0.063,GOLD,strength*1.84)

func _shield() -> void:
	var center := to_local(caster.global_position) + UP*1.07
	var fade := smoothstep(-0.06, 0.23, age)*(1.0-smoothstep(lifetime-0.47, lifetime, age))
	var radius := (1.36 + sin(5.5*age)*0.04) * (0.65+0.35*fade)
	var ward := Color(0.53, 1.0, 0.26)
	stone.set_shader_parameter("heat", fade*1.35)
	_shine(center, Color("c5ff76"), fade*2.8)
	# Offset rows of faceted, translucent plates around the moving caster.
	surface.surface_set_uv2(Vector2(Brush.PLATE, fade*0.74))
	for row in range(-2, 3):
		var count := 12 - absi(row)*2
		for i in count:
			var angle := TAU*(i+0.5*(row%2))/count + age*0.78
			var normal := _radial(angle)*cos(row*0.49) + UP*sin(row*0.49)
			var x := _radial(angle+PI*0.5)
			var y := x.cross(normal)
			var p := center + normal*radius
			surface.surface_set_color(ward.lerp(GOLD, 0.5+0.5*sin(i+row+age*3.4)))
			for j in 6:
				_vertex(p, 0.5, 0)
				for k in [j, j+1]:
					var a: float = k*TAU/6.0+PI/6.0
					_vertex(p + (x*cos(a)+y*sin(a))*radius*0.305, 0.5, 1)
	for i in rocks.size():
		var angle := i*TAU/rocks.size()+age*2.64
		var p := center + _radial(angle)*radius*1.19 + UP*sin(angle*2.0+age)*0.48
		rocks[i].position = p
		rocks[i].rotation = Vector3(0.36*sin(age*4.0+i), -angle, i*0.71)
		rocks[i].scale = Vector3.ONE*maxf(0.01, fade)
		_glow(p, 0.94, ward, fade*0.62)
		var arc := PackedVector3Array()
		for j in 10:
			var a := angle - j*0.088
			arc.append(center + _radial(a)*radius*1.19 + UP*sin(a*2.0+age)*0.48)
		_ribbon(arc, 0.105, GOLD, fade*1.89)
	for i in 24:
		var t := fposmod(age*0.69+i*0.128, 1.0)
		var p := center + _radial(i*2.4+age)*1.32 + UP*(t*3.2-1.0)
		_glow(p, 0.18, ward, sin(t*PI)*fade*3.15)
	_ripple(center-UP, radius, 0.15, ward, fade)

# The cast controller samples the same front and flight functions for hits.
func front_at(seconds: float) -> Vector3:
	var t := smoothstep(-0.02,0.97,seconds) if spell=="Wind Gust" else smoothstep(0.0,1.14,seconds)
	return origin.slide(UP).lerp(target,t)

func flight_time() -> float:
	if spell == "Arcane Bolt":
		return clampf(origin.distance_to(target)/25.0,0.13,0.43)
	return clampf(origin.distance_to(target)/16.0,0.30,0.57)

func _inferno() -> void:
	var fade := smoothstep(-0.04,0.2,age)*(1.0-smoothstep(2.64,lifetime,age))
	var pulse := pow(0.5+0.5*cos((age-0.22)*TAU/0.6),3.0) as float
	_shine(target+UP,Color("ff5015"),fade*(5.2+3.4*pulse))
	_ripple(target+UP*0.1,2.8,0.18,EMBER,fade*2.7)
	for i in 28:
		var ray := _radial(TAU*i/28.0+age*0.88)
		var p := target+ray*rng.randf_range(2.1,2.75)
		var h := (rng.randf_range(1.0,2.2)+pulse*1.1)*fade
		_billboard(p+view.y*h*0.44,1.25,h,EMBER,fade*1.1,Brush.FLAME)
		var t := fposmod(age+i*0.481,1.0)
		_glow(p+UP*t*3.1,0.145,GOLD,fade*2.7*sin(t*PI))
	for i in 4:
		var stream := PackedVector3Array()
		for j in 23:
			var u := j/22.0
			stream.append(target+_radial(i*PI*0.5+u*3.7-age*2.65)*2.65*(1.0-u)+UP*(0.14+u*pulse))
		_ribbon(stream,0.39,EMBER,fade*1.95)

func _spires() -> void:
	var rise := smoothstep(0.12,0.45,age)*(1.0-smoothstep(1.04,lifetime,age))
	stone.set_shader_parameter("heat",rise*1.61)
	_shine(target+UP*1.8,Color("ff9c49"),rise*6.2)
	_glow(target+UP*0.08,4.0,GOLD,rise)
	for i in rocks.size():
		var radial := _radial(i*2.4)
		var p := target+radial*(0.41+i*0.135)
		var rock := rocks[i]
		var height := smoothstep(0.04+i*0.012,0.41+i*0.011,age)*(1.0-smoothstep(1.02,lifetime,age))
		rock.position = p-UP*(1.0-height)*4.0
		rock.rotation = Vector3(radial.z*0.36,0,-radial.x*0.36)
		var seam := PackedVector3Array([target+UP*0.12,p*0.44+target*0.56+radial.cross(UP)*0.38+UP*0.14,p+radial*0.5+UP*0.18])
		_ribbon(seam,0.16,GOLD,rise*2.5)
		_billboard(p+UP*0.5,2.0,1.65,GOLD,rise*0.39,Brush.VAPOR)
	if age>0.37:
		_sparks(target+UP*0.44,age-0.37,5.4,32,GOLD)

func _tidal() -> void:
	var middle := front_at(age)+UP*0.16
	var fade := smoothstep(-0.05,0.23,age)*(1.0-smoothstep(1.05,lifetime,age))
	_shine(middle+UP*1.32,Color("2cc1fd"),fade*5.7)
	# Loft a breaking crest across the whole front, with strands of spray.
	for i in 9:
		var arc := PackedVector3Array()
		var v := i/8.0
		for j in 25:
			var u := j/24.0
			var h := (0.6+sin(u*PI)*0.82+0.16*sin(u*24.0+age*12.0))*fade
			var p := middle+across*(u-0.5)*5.2+UP*h*v*1.53
			p += direction*(sin(v*4.2)*0.52+sin(u*PI)*0.51)
			arc.append(p)
			if i==8:
				var t := fposmod(age*2.6+j*0.382,1.0)
				_glow(p+direction*t+UP*t*(1.0-t)*2.4,0.19,FOAM,fade*2.6)
				_billboard(p,0.79,1.2,FOAM,fade*0.41,Brush.VAPOR)
		_ribbon(arc,0.47,BLUE,fade*0.65)
		if i%2==0:
			_ribbon(arc,0.115,FOAM,fade*(1.34 if i==8 else 0.62))

func _tempest() -> void:
	var fade := 1.0-smoothstep(1.36,lifetime,age)
	var storm := Color(0.52,0.22,1.0)
	var beat := maxf(age-0.22,0.0)
	var pulse := 1.0-smoothstep(0.0,0.27,fposmod(beat,0.53)) if age>=0.22 and age<1.6 else 0.0
	var strike := target+_radial(floorf(beat/0.53)*2.4)*0.86
	_shine(strike+UP*1.4,Color("a591ff"),fade*(1.4+7.0*pulse))
	_ripple(target+UP*0.1,3.0,0.11,storm,fade*1.72)
	for i in 12:
		var p := target+_radial(i*2.4+age*0.9)*rng.randf_range(0.4,2.0)+UP*3.94
		_billboard(p,3.1,1.7,storm,fade*0.29,Brush.VAPOR)
		if i>3:
			continue
		var arc := PackedVector3Array()
		var foot := strike+_radial(i*1.57)*i*0.51
		for j in 15:
			var u := j/14.0
			var bend := sin(j*12.67+i+floorf(age*29.0))*0.31
			arc.append(foot.lerp(target+UP*4.2,u)+Vector3(bend,0,sin(j*2.3)*0.33))
		_ribbon(arc,0.54,storm,pulse*fade*1.3)
		_ribbon(arc,0.12,Color("e2eaff"),pulse*fade*3.3)
		_glow(foot+UP*0.19,2.14,storm,pulse*fade*2.6)
