extends "res://scripts/SpellEffects.gd"

const LEAF := Color(0.35,1.0,0.12)
const MOSS := Color(0.05,0.65,0.25)
const MOON := Color(0.43,0.51,1.0)
const PEARL := Color(0.82,1.0,0.93)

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

func _leaf(p: Vector3, axis: Vector3, hue: Color, strength: float) -> void:
	var side := view.z.cross(axis).normalized()*axis.length()*0.32
	surface.surface_set_uv2(Vector2(Brush.RIBBON,strength))
	surface.surface_set_color(hue)
	_quad(p,p+axis*0.4+side,p+axis,p+axis*0.4-side)
	_ribbon(PackedVector3Array([p,p+axis*0.65]),0.024,PEARL,strength,false)

func _draw_cast() -> void:
	var t := minf(1,age/lifetime)
	var fade := 1.0-smoothstep(0.66,1.0,t)
	var center := caster.global_position+UP*0.09
	match spell:
		"Briar":
			for i in 9:
				var dir := direction.rotated(UP,(i-4)*PI/12)
				var vine := PackedVector3Array()
				for j in 16:
					var k := j/15.0*smoothstep(0,0.46,t)
					vine.append(origin+dir*k*origin.distance_to(target)+UP*(0.65+0.28*sin(k*9+i)))
				_ribbon(vine,0.17,MOSS,2.2*fade)
				_leaf(vine[-1],dir*0.57+UP*0.32,LEAF,2.7*fade)
			_shine(origin+direction*2+UP,LEAF,2.0*fade)
		"Storm":
			var path := PackedVector3Array()
			for i in 14:
				var u := i/13.0
				path.append(target+UP*(7.0-6.7*u)+_radial(i*2.41+t*6)*sin(PI*u)*rng.randf_range(0.1,0.84))
			_ribbon(path,0.48,MOON,3.4*fade,false)
			_ribbon(path,0.1,PEARL,4.0*fade,false)
			_sparks(target+UP*0.28,age,4.6,18,FOAM)
			_shine(target+UP,MOON,4.1*fade)
		"Howl":
			for i in 4:
				var wave := fposmod(t+i*0.25,1.0)
				_ripple(center+UP*(0.7+1.9*wave),0.45+wave*1.75,0.12,FOAM,fade*sin(PI*wave)*1.8)
			for i in 10:
				var d := _radial(i*2.4+age*3.0)
				_leaf(center+d*1.1+UP*t*2.6,UP*0.43+d*0.3,PEARL,fade*1.8)
			_shine(center+UP,FOAM,fade*2.1)
		"Sun":
			var line := PackedVector3Array([origin+UP,origin.lerp(target,0.5)+UP,target+UP])
			_ribbon(line,1.25,GOLD,2.3*fade,false)
			_ribbon(line,0.23,PEARL,3.3*fade,false)
			for i in 16:
				var p := origin.lerp(target,rng.randf())+UP*(0.6+t*1.2)+across*rng.randf_range(-0.75,0.75)
				_glow(p,0.34,GOLD,fade*2.4)
			_shine(line[1],GOLD,3.1*fade)
		"Hail":
			var ground := target+UP*0.1
			var wave := fposmod(age,0.5)*2.0
			_ripple(ground,3.25,0.13,FOAM,1.65*fade)
			for i in 24:
				var pos := ground+_radial(i*2.4)*3.2*sqrt(rng.randf())
				var height := maxf(0,3.7-wave*7.4+rng.randf_range(-0.7,0.7))
				var tip := pos+UP*height
				_ribbon(PackedVector3Array([tip,tip+UP*0.62,tip+UP*1.25]),0.25,FOAM,fade*2.2)
				_glow(tip,0.54,PEARL,fade*1.8)
			_shine(ground+UP,FOAM,fade*(1.0+sin(wave*PI)*1.9))
		"Shift","Bloom":
			var shift := spell=="Shift"
			var hue := MOON if shift else MOSS
			_ripple(center,1.15+t*0.5,0.14,hue,fade*2.0)
			for i in 4:
				var path := PackedVector3Array()
				for j in 17:
					var v := j/16.0
					var k := t*1.6-0.64+v*0.65
					var dir := _radial(i*PI*0.5+k*5.5)
					var p := center+dir*(1.15-k*0.4)+UP*(0.1+2.6*k)
					path.append(p)
				_ribbon(path,0.24,hue,fade*1.7)
				_leaf(path[-1],UP*0.38+_radial(i*1.7+t*4)*0.25,LEAF,fade*2.4)
			for i in 14:
				var u := fposmod(t+i*0.23,1)
				var p := center+_radial(i*2.4+t*3.1)*(0.5+0.88*u)+UP*u*2.65
				if shift:
					_billboard(p,0.94,1.06,PEARL,fade*0.54,Brush.VAPOR)
				else:
					_leaf(p,UP*0.25+_radial(i*4.8)*0.25,LEAF,fade*1.6)
			_shine(center+UP,hue,fade*2.7)
		"Thorn":
			var p := origin.lerp(target,t)+UP*1.04
			var path := PackedVector3Array([p-direction*1.6,p-direction*0.6,p+direction*0.43])
			_ribbon(path,0.36,MOSS,2.4)
			_ribbon(path,0.10,PEARL,3.8)
			for i in [-1,1]:
				_leaf(p,-direction*0.65+across*i*0.4,LEAF,2.1)
			_glow(p,1.1,LEAF,1.6)
			_shine(p,LEAF,1.7)
		"Hit":
			_glow(target+UP,1.66,LEAF,fade*2.3)
			_sparks(target+UP,age,5.6,13,LEAF)
			_shine(target+UP,LEAF,fade*2)
		"Fang":
			var p := target+UP*0.98
			var gap := 0.62*(1.0-smoothstep(0,0.46,t))
			for i in [-1,1]:
				var jaw := PackedVector3Array()
				for j in 13:
					var v := j/6.0-1.0
					jaw.append(p+across*v*0.67+UP*i*(gap+0.23*v*v))
				_ribbon(jaw,0.18,LEAF,fade*1.9)
				for s in [-1,1]:
					var tooth: Vector3 = p+across*s*0.44+UP*i*(gap+0.1)
					_ribbon(PackedVector3Array([tooth,tooth-UP*0.15*i,tooth-UP*0.49*i]),0.21,PEARL,fade*2.4)
			_shine(p,LEAF,fade*1.9)
		"Rend":
			for i in [-1,0,1]:
				var arc := PackedVector3Array()
				var swing := smoothstep(0,0.59,t)
				for j in 27:
					var u := lerpf(maxf(0,swing-0.76),swing,j/26.0)
					var arm := direction.rotated(UP,lerpf(-1.48,1.48,u))
					arc.append(origin+arm*(2.88-i*0.18)+UP*(1.55-u+i*0.32))
				_ribbon(arc,0.33,MOSS,fade*2.1)
				_ribbon(arc,0.095,PEARL,fade*2.9)
			_shine(origin+UP+direction*1.4,MOSS,fade*3.1)
		"Roots","Snare":
			var field := spell=="Roots"
			var radius := 3.0 if field else 0.46
			var growth := smoothstep(0,0.32,age)
			var ground := target+UP*0.1
			_ripple(ground,radius*growth,0.12,MOSS,fade*2.0)
			for i in (12 if field else 3):
				var root := PackedVector3Array()
				for j in 13:
					var v := j/12.0
					var theta := i*2.4+v*(0.57 if field else 5.2)
					var length := radius*(v if field else 1.0)
					var height := v*v*0.82 if field else v*1.66
					root.append(ground+(_radial(theta)*length+UP*(height+0.14*sin(v*13+i)))*growth)
				_ribbon(root,0.18,MOSS,fade*1.8)
				_ribbon(root,0.047,LEAF,fade*1.73)
				_leaf(root[-1],(_radial(i*2.4)*0.28+UP*0.38)*growth,LEAF,fade*2.1)
			_shine(target+UP,MOSS,fade*(1.8 if field else 0.35))
		"Bark":
			_ripple(center,1.08,0.08,GOLD,0.85)
			for i in 7:
				var angle := i*TAU/7+age*0.68
				var p := center+_radial(angle)*1.13+UP*(0.76+0.16*sin(age*3+i))
				var side := _radial(angle+PI*0.5)
				var rim := PackedVector3Array([p-UP*0.58,p-side*0.31,p-side*0.22+UP*0.42,p+UP*0.55,p+side*0.22+UP*0.42,p+side*0.31,p-UP*0.58])
				_ribbon(rim,0.066,GOLD,1.36,false)
				_leaf(p-UP*0.32,UP*0.66,LEAF,1.26)
			_shine(center+UP,GOLD,0.6)
		"Bound":
			_ripple(origin+UP*0.1,2.4*sqrt(t),0.28,LEAF,fade*2.1)
			_sparks(origin+UP*0.16,age,5.3,25,GOLD)
			_shine(origin+UP,LEAF,fade*2.6)
		"Moon":
			var ground := target+UP*0.12
			var wave := fposmod(age,0.5)*2.0
			var flash := pow(sin(wave*PI),3.0)
			_ripple(ground,3.8,0.14,MOON,fade*2.2)
			_ripple(ground,wave*3.8,0.45,PEARL,flash*2.0)
			for i in 7:
				var point := ground if i==0 else ground+_radial(i*PI/3+age*0.62)*2.59
				var beam := PackedVector3Array([point,point+UP*8])
				var width := 1.28 if i==0 else 0.39
				_ribbon(beam,width,MOON,flash*2.35,false)
				_ribbon(beam,width*0.25,PEARL,flash*3.1,false)
				_glow(point,1.8,MOON,flash*2.5)
			_shine(target+UP*2,MOON,flash*6.4)
