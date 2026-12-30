extends "res://scripts/SpellEffects.gd"

const ICE := Color(0.19,0.68,1.0)
const SUN := Color(1.0,0.78,0.21)
const IVORY := Color(1.0,0.94,0.68)

func start(key: String, player: Node3D, a: Vector3, b: Vector3, seconds: float) -> void:
	spell = key
	caster = player
	origin = a
	target = b
	direction = (target-origin).slide(UP).normalized()
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	across = direction.cross(UP)
	lifetime = seconds
	_setup_brush()
	sample(0)

func _draw_cast() -> void:
	var t := minf(1.0,age/lifetime)
	var fade := 1.0-smoothstep(0.57,1.0,t)
	match spell:
		"Rally":
			for i in 3:
				var wave := clampf(t*1.6-i*0.25,0.0,1.0)
				_ripple(origin+UP*(0.15+i*0.41),wave*origin.distance_to(target),0.21,SUN,2.1*sin(PI*wave))
			_sparks(origin+UP*1.3,age,4.0,20,GOLD)
			_shine(origin+UP,SUN,fade*3.0)
		"Skewer":
			var tip := origin.lerp(target,smoothstep(0,0.35,t))+UP*1.15
			for i in [-1,0,1]:
				var line := PackedVector3Array([origin+UP,origin.lerp(tip,0.45)+UP*0.56+across*i*0.31,tip])
				_ribbon(line,0.22,ICE,2.4*fade)
				_ribbon(line,0.06,IVORY,3.8*fade)
			_glow(tip,1.3,ICE,2.2*fade)
			_shine(tip,ICE,2.0*fade)
		"Wind":
			var center := caster.global_position+UP*0.12
			for i in 3:
				var path := PackedVector3Array()
				for j in 17:
					var f := j/16.0
					path.append(center+_radial(i*TAU/3+t*6+f*3)*(1.0-f*0.36)+UP*(t+f*1.5))
				_ribbon(path,0.18,BREEZE,2.0*fade)
				_glow(path[-1],0.5,IVORY,fade*2.5)
			_ripple(center,1.1,0.14,BREEZE,2.0*fade)
			_shine(center+UP,BREEZE,2.0*fade)
		"Whirl":
			for i in 3:
				var sweep := PackedVector3Array()
				for j in 32:
					var u := j/31.0
					var d := _radial(t*TAU+i*TAU/3.0-u*2.55)
					sweep.append(origin+d*origin.distance_to(target)*(1.0-0.42*u)+UP*(0.45+i*0.39))
				_ribbon(sweep,0.63,EMBER,2.3*fade)
				_ribbon(sweep,0.14,SUN,3.1*fade)
				_glow(sweep[0],0.88,GOLD,fade*2.0)
			_shine(origin+UP,EMBER,2.2*fade)
		"Titan":
			var p := target+UP*0.15
			var path := PackedVector3Array([p+UP*5,p+UP*2,p])
			_ribbon(path,1.25,GOLD,2.7*fade)
			_ribbon(path,0.27,IVORY,3.4*fade)
			_ripple(p,2.0*sqrt(t),0.23,SUN,fade*1.8)
			_sparks(p,age,5.5,23,SUN)
			_shine(p+UP,SUN,3.8*fade)
		"Guard","Block","M2":
			var raised := spell=="Guard"
			var dir: Vector3 = -caster.hero_model.global_basis.z if raised else direction
			var reach := 1.0 if raised else (1.0+1.49*smoothstep(0,0.55,t) if spell=="M2" else 1.15)
			var center := (caster.global_position if raised else origin)+UP*1.12+dir*reach
			var power := 0.58+0.12*sin(5*age) if raised else fade
			_crest(center,dir.cross(UP),UP,1.06,ICE,power)
			_shine(center,ICE,1.62*power)
			if not raised:
				_sparks(center,age,4.0,16,SUN)
				_glow(center,1.98,ICE,fade*1.7)
			else:
				_ripple(caster.global_position+UP*0.06,1.08,0.066,SUN,power)
		"M1":
			# A compact diagonal sword trail centred on the struck enemy.
			var hit := target+UP*1.1
			var blade := across*0.49-UP*0.73
			var sweep := smoothstep(0.0,0.56,t)
			var path := PackedVector3Array()
			for i in 15:
				var k := lerpf(maxf(0,sweep-0.8),sweep,i/14.0)*2.0-1.0
				path.append(hit+blade*k-direction*k*k*0.34)
			_ribbon(path,0.30,ICE,fade*2.7)
			_ribbon(path,0.075,IVORY,fade*3.2)
			_shine(path[-1],ICE,fade*2.0)
		"Q":
			var radius := origin.distance_to(target)
			var center := origin+UP*1.12
			var width := 1.62
			var end := smoothstep(-0.04,0.65,t)
			var hue := GOLD
			for i in 2:
				var path := PackedVector3Array()
				var edge := PackedVector3Array()
				for j in 35:
					var v := j/34.0
					var a := lerpf(-width,width,lerpf(maxf(0,end-0.8),end,v))
					var radial := direction.rotated(UP,a)
					var p := center+radial*(radius-i*0.56)+UP*sin(a)*0.15
					path.append(p)
					edge.append(p+radial*0.12)
				_ribbon(path,0.68,hue,fade*2.7)
				_ribbon(edge,0.08,IVORY,fade*2.5)
				_glow(path[-1],1.28,hue,fade*1.23)
			_shine(center+direction*1.95,hue,fade*3.1)
		"E":
			var pulse := smoothstep(0.06,0.37,age)
			var center := origin+UP*0.12
			_ripple(center,pulse*4.1,0.32,GOLD,fade*2.1)
			for i in 13:
				var path := PackedVector3Array()
				for j in 8:
					var a := i*2.4+rng.randf_range(-0.09,0.09)
					path.append(center+_radial(a)*pulse*(0.39+j*0.49))
				_ribbon(path,0.19,EMBER,fade*2.1)
				_billboard(path[-1]+UP*0.49,1.32,1.51,GOLD,fade*0.63,Brush.VAPOR)
			_sparks(center,age,6.7,30,GOLD)
			_shine(center+UP,GOLD,fade*5.2)
		"R":
			var center := target+UP*1.1
			var spin := _radial(age*12.0)
			_crest(center,spin,spin.rotated(UP,PI*0.5),0.84,ICE,1.0)
			_ripple(center,0.88,0.11,ICE,2.4)
			_shine(center,ICE,2.2)
		"T":
			var center := origin+UP*0.09
			var wave := fposmod(age,0.45)/0.45
			var flash: float = pow(sin(wave*PI),3.0)*fade
			_ripple(center,3.5,0.14,GOLD,fade*1.92)
			_ripple(center,3.5*wave,0.31,SUN,flash*2.1)
			for i in 10:
				var p := center+_radial(i*TAU/10.0+age*0.32)*2.65
				_ribbon(PackedVector3Array([p,p+UP*1.3,p+UP*5.6]),0.34,SUN,flash*1.58)
				_ribbon(PackedVector3Array([p,center,center+UP*6.2]),0.105,GOLD,fade)
			_ribbon(PackedVector3Array([center,center+UP*2,center+UP*6.6]),2.2,IVORY,flash*2.7,false)
			_glow(center+UP,4.2,GOLD,flash*1.65)
			_shine(center+UP,SUN,flash*7.0)

func _crest(center: Vector3, x: Vector3, y: Vector3, size: float, hue: Color, power: float) -> void:
	var rim := PackedVector3Array()
	for p: Vector2 in [Vector2(0,1.14),Vector2(0.93,0.79),Vector2(0.81,-0.25),Vector2(0.58,-0.7),
			Vector2(0,-1.12),Vector2(-0.58,-0.7),Vector2(-0.81,-0.25),Vector2(-0.93,0.79),Vector2(0,1.14)]:
		rim.append(center+(x*p.x+y*p.y)*size)
	_ribbon(rim,0.16,hue,power*2.2,false)
	for i in 10:
		var a := i*TAU/10.0+age*0.35
		var ray := (x*cos(a)+y*sin(a))*size
		_ribbon(PackedVector3Array([center+ray*0.13,center+ray*0.36,center+ray*0.68]),0.13,SUN,power*1.68)
	_glow(center,size*1.5,hue,power*1.07)
