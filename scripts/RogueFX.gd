extends "res://scripts/SpellEffects.gd"

const Parts = preload("res://scripts/Undead.gd")
const STEEL := Color(0.52,0.84,1.0)
const SCARLET := Color(1.0,0.04,0.065)
const VENOM := Color(0.43,1.0,0.04)
const SILVER := Color(1.0,0.91,0.69)
var follow: Node3D
var blade: Node3D
var tint: Color

func start(key: String, player: Node3D, a: Vector3, b: Vector3, seconds: float, anchor: Node3D) -> void:
	spell = key
	caster = player
	origin = a
	target = b
	follow = anchor
	direction = (target-origin).slide(UP).normalized()
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	across = direction.cross(UP)
	lifetime = seconds
	_setup_brush()
	light.omni_range = 3.2
	if spell in ["Q","R","M2"]:
		tint = VENOM if spell=="R" else (STEEL if spell=="M2" else GOLD)
		blade = Parts.joint(self,Vector3.ZERO)
		# A physical tapered point, cross guard and grip ride at the head of the trail.
		Parts.rod(blade,Vector3(0,0,0.06),Vector3(0,0,-0.57),0.17,tint,"point",1.35)
		Parts.rod(blade,Vector3(0,0,0.09),Vector3(0,0,0.4),0.081,Color("552524"))
		Parts.rod(blade,Vector3(-0.19,0,0.07),Vector3(0.19,0,0.07),0.063,GOLD,"shaft",0.9)
		if spell=="R":
			blade.scale = Vector3(0.58,0.58,1.2)
	sample(0)

func _draw_cast() -> void:
	var t := clampf(age/lifetime,0,1)
	var fade := 1.0-smoothstep(0.62,1.0,t)
	match spell:
		"Smoke","Venom":
			var smoke := spell=="Smoke"
			var hue := Color("9587df") if smoke else VENOM
			var radius := origin.distance_to(target)*smoothstep(0.0,0.28,t)
			_ripple(origin+UP*0.1,radius,0.15,hue,fade*1.7)
			for i in 22:
				var spot := origin+_radial(i*2.4+t)*radius*sqrt(rng.randf())+UP*(0.3+t*rng.randf_range(0.6,2.1))
				_billboard(spot,2.15,1.7,hue,0.55*fade,Brush.VAPOR)
				if not smoke:
					_glow(spot,0.28,VENOM,1.7*fade)
			if smoke:
				_ripple(caster.global_position+UP*0.15,0.83,0.12,hue,fade*1.5)
			_shine(origin+UP,hue,fade*2.2)
		"Ricochet","Siphon":
			var steal := spell=="Siphon"
			var a := (target if steal else origin)+UP
			var b := (origin if steal else target)+UP
			var hue := BREEZE if steal else STEEL
			var path := PackedVector3Array()
			for i in 16:
				var u := i/15.0
				path.append(a.lerp(b,u)+UP*sin(u*PI)*0.41+across*(0.25*sin(u*9+t*8) if steal else 0.0))
			_ribbon(path,0.29,hue,2.1*fade)
			_ribbon(path,0.066,SILVER,3.0*fade)
			_glow(path[mini(15,int(t*25))],1.3,hue,fade*2.0)
			_sparks(target+UP,age,3.2,10,hue)
			_shine(b,hue,fade*2.2)
		"Detonate":
			var center := target+UP*1.15
			for i in 9:
				var dir := (view.x*cos(i*2.4)+view.y*sin(i*2.4))
				_ribbon(PackedVector3Array([center,center+dir*0.7,center+dir*(1.9*t+0.9)]),0.26,VENOM if i%2==0 else SCARLET,fade*2.4)
			_sparks(center,age,4.2,17,VENOM)
			_glow(center,2.5,SCARLET,fade*1.7)
			_shine(center,SCARLET,fade*3.3)
		"Q","R","M2":
			var p := origin.lerp(target,t)+UP*(1.12+0.13*sin(PI*t))
			blade.position = p
			blade.look_at(p+direction)
			blade.rotate_object_local(Vector3.FORWARD,age*17)
			var tail := minf(1.95,t*origin.distance_to(target))
			var trail := PackedVector3Array()
			for j in 12:
				var v := j/11.0
				var spot := p-direction*tail*v
				if spell=="R":
					spot += across*sin(v*5.4-age*12)*v*0.17
					_billboard(spot,0.49,0.58,VENOM,1.0-v,Brush.VAPOR)
					_glow(spot+UP*sin(j*2.7)*0.17,0.17,VENOM,1.6*(1.0-v))
				trail.append(spot)
			_ribbon(trail,0.13 if spell=="Q" else 0.22,tint,1.96)
			if spell=="M2":
				for side in [-1,1]:
					var offset: Vector3 = across*0.17*side
					_ribbon(PackedVector3Array([p,p-direction*0.38+offset,p-direction*tail*0.76+offset]),0.076,STEEL,1.9)
			_glow(p,0.84,tint,0.68)
			_shine(p,tint,0.98 if spell!="Q" else 0.41)
		"M1":
			var center := origin+UP*1.08
			var angle := lerpf(-1.22,1.24,smoothstep(0,0.72,t))
			_sweep(center,angle,2.52,minf(1.96,angle+1.24),0.52,GOLD,fade)
			_shine(center+direction*1.13,GOLD,2.3*fade)
		"E":
			var center := to_local(follow.global_position)+UP*0.85
			for i in 2:
				var angle := t*TAU*2.0+i*PI
				_sweep(center,angle,2.86-i*0.37,2.98,0.28 if i==0 else -0.36,SCARLET if i==0 else GOLD,fade)
			_ripple(center-UP*0.75,2.87,0.084,GOLD,fade)
			_shine(center,GOLD,2.5*fade)
		"T":
			var center := target+UP*1.17
			for i in 2:
				var u := smoothstep(i*0.16,i*0.16+0.46,t)
				var axis := (view.x*(1 if i==0 else -1)+view.y).normalized()
				var path := PackedVector3Array()
				for j in 12:
					path.append(center+axis*lerpf(1.56,-1.56,u*j/11.0))
				_ribbon(path,0.52,SCARLET,3.0*fade)
				_ribbon(path,0.115,SILVER,3.6*fade)
			_glow(center,2.0,SCARLET,1.35*fade)
			_sparks(center,age,4.0,15,GOLD)
			_shine(center,SCARLET,4.0*fade)
		"Poison":
			if is_instance_valid(follow):
				target = to_local(follow.global_position)
			var pulse := 0.5+0.5*cos(age*TAU/0.6)
			for i in 13:
				var u := fposmod(t*2.0+i/13.0,1.0)
				var p := target+_radial(i*2.4+t*3.1)*0.63+UP*(0.2+u*1.9)
				_billboard(p,0.85,1.03,VENOM,0.4*fade*sin(u*PI),Brush.VAPOR)
				_glow(p,0.13+0.21*pulse,VENOM,fade*2.0*sin(u*PI))
			_shine(target+UP,VENOM,(0.6+pulse)*fade)
		"Dash":
			var lead := 1.0-pow(1.0-minf(1.0,age/caster.DASH_TIME),2.0)
			var end := origin.lerp(target,lead)
			for i in 6:
				var side := 1.0 if i%2==0 else -1.0
				var path := PackedVector3Array()
				for j in 12:
					var u := j/11.0
					var p := end.lerp(origin,u*(1.0-0.58*t))
					p += across*side*(0.28+i*0.059+sin(u*PI)*0.22)+UP*(0.29+i*0.15-0.21*u)
					path.append(p)
				_ribbon(path,0.17 if i<4 else 0.08,SCARLET if i<4 else GOLD,fade*2.85)
			_sparks(end+UP*0.25,age,2.35,12,GOLD)
			_shine(end+UP,SCARLET,2.15*fade)

func _sweep(center: Vector3, angle: float, radius: float, arc: float, tilt: float, hue: Color, power: float) -> void:
	var path := PackedVector3Array()
	var edge := PackedVector3Array()
	for i in 29:
		var u := i/28.0
		var yaw := angle-u*arc
		var radial := direction.rotated(UP,yaw)
		var p := center+radial*radius*(1.0-0.14*u)+UP*sin(yaw)*tilt
		path.append(p)
		edge.append(p+radial*0.13)
	_ribbon(path,0.55,hue,2.52*power)
	_ribbon(edge,0.11,SILVER,2.8*power)
	_glow(path[0],0.84,hue,1.75*power)
