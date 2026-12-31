extends "res://scripts/SpellEffects.gd"

const Art = preload("res://scripts/Undead.gd")
const SOUL := Color(0.06,1.0,0.52)
const BLOOD := Color(1.0,0.018,0.071)
const BILE := Color(0.44,0.95,0.04)
const BONE := Color(1.0,0.88,0.56)
var anchor: Node3D
var prop: Node3D
var following := false

func start(key: String, player: Node3D, a: Vector3, b: Vector3, seconds: float, follow: Node3D) -> void:
	spell = key
	caster = player
	origin = a
	target = b
	anchor = follow
	following = follow != null
	lifetime = seconds
	_setup_brush()
	light.omni_range = 4.1
	prop = Art.joint(self, Vector3.ZERO)
	match spell:
		"Spear","Arrow":
			Art.rod(prop,Vector3.BACK*0.68,Vector3.FORWARD*0.57,0.105,Art.IVORY,"shaft",0.6)
			Art.rod(prop,Vector3.FORWARD*0.34,Vector3.FORWARD*1.01,0.28,Art.IVORY,"point",0.52)
			if spell == "Arrow":
				prop.scale = Vector3.ONE*0.62
	sample(0)

func _mist() -> void:
	# Leave loose clouds behind the moving player, then dissipate at arrival.
	var travel: float = caster.FOG_TIME
	var t := clampf(age/travel,0.0,1.0)
	var fade := 1.0-smoothstep(travel,lifetime,age)
	var head := origin.lerp(target,smoothstep(0.0,1.0,t))
	var vapour := Color(0.14,0.68,0.56)
	_shine(head+UP*0.9,SOUL,fade*2.7)
	for i in 32:
		var lag := rng.randf_range(0.0,0.68)
		var u := clampf(age/travel-lag,0.0,1.0)
		var p := origin.lerp(target,smoothstep(0.0,1.0,u))
		var angle := 2.4*i+age*4.5
		p += _radial(angle)*(0.18+0.58*lag)+UP*(rng.randf_range(0.32,1.46)+age*0.55)
		var power := fade*(1.0-lag)
		var cloud := rng.randf_range(1.05,1.84)+age*0.82
		_billboard(p,cloud*1.35,cloud,vapour,power*0.56,Brush.VAPOR)
		if i%4==0:
			_glow(p,0.18,SOUL,power*1.8)

func _draw_cast() -> void:
	if following and is_instance_valid(anchor):
		target = anchor.global_position
		if spell == "Drain":
			target += UP*1.23
	var t := age/lifetime
	var fade := 1.0-smoothstep(0.7,1.0,t)
	var p := target+UP*0.115
	match spell:
		"Cage":
			var radius := origin.distance_to(target)
			var growth := smoothstep(0,0.14,t)
			_ripple(origin+UP*0.13,radius,0.18,SOUL,1.45*fade)
			for i in 18:
				var d := _radial(i*TAU/18)
				var foot := origin+d*radius
				var tip := foot+(UP*(2.15+0.36*cos(i*2.5))-d*0.56)*growth
				var bone := PackedVector3Array([foot,foot+UP*growth,tip])
				_ribbon(bone,0.17,BONE,fade*1.65,false)
				_glow(tip,0.4,SOUL,fade*2.0)
			_shine(origin+UP,SOUL,fade*2.3)
		"Tap":
			for i in 9:
				var orb := p+_radial(i*2.4+t*5.0)*(1.0-t)*2.1+UP*(0.4+t*1.2)
				_glow(orb,0.66,SOUL,2.1*fade)
				_ribbon(PackedVector3Array([orb,orb+UP*0.24,orb+UP*0.75]),0.22,SOUL,fade*1.6)
			_shine(p+UP,SOUL,fade*2.5)
		"Rot","Pact":
			var hue := BILE if spell=="Rot" else BLOOD
			var radius := origin.distance_to(target)*smoothstep(0,0.53,t)
			_ripple(origin+UP*0.13,radius,0.29,hue,2.2*fade)
			for i in 19:
				var d := _radial(i*2.4)
				var pos := origin+d*radius*sqrt(rng.randf())+UP*(0.21+1.3*t)
				_billboard(pos,1.7,1.4,hue,0.7*fade,Brush.VAPOR)
				if spell=="Pact":
					_ribbon(PackedVector3Array([origin+UP,pos,pos+d*0.8]),0.15,BONE,fade*1.3)
			_shine(origin+UP,hue,fade*3.4)
		"Mist":
			_mist()
		"Arrow","Spear":
			var head := origin.lerp(target,t)
			var dir := origin.direction_to(target)
			prop.position = head
			if dir.cross(UP).length_squared() > 0.001:
				prop.look_at(head+dir)
			var tint := BONE
			for i in 3:
				var trail := PackedVector3Array()
				for j in 11:
					var v := j*0.1
					var a := i*TAU/3.0+v*5.5-age*12
					var ripple := (dir.cross(UP)*cos(a)+UP*sin(a))*0.105
					trail.append(head-dir*v*minf(2.75,origin.distance_to(head))+ripple*(1.0-v))
				_ribbon(trail,0.18,tint,1.3)
			_glow(head,1.45,tint,0.82)
			_shine(head,tint,2.4)
		"Drain":
			var dir := origin.direction_to(target)
			var tint := BLOOD
			for i in 4:
				var vein := PackedVector3Array()
				for j in 24:
					var u := j/23.0
					var a := u*8.0+i*1.57-age*13.0
					var spot := origin.lerp(target,u)+(UP*(0.56+sin(a))+dir.cross(UP)*cos(a))*sin(PI*u)*0.43
					vein.append(spot)
					if (j+roundi(age*44))%5 == 0:
						_glow(spot,0.32,tint,1.4*fade)
				_ribbon(vein,0.19,tint,1.53*fade)
			_shine(origin.lerp(target,t),tint,fade*3.3)
		"Storm","Blight":
			var storm := spell == "Storm"
			var radius := 0.65 if spell=="Blight" else 2.67
			var intensity := minf(1, (lifetime-age)*3.1)
			_ripple(p,radius,0.11,BILE,intensity*0.68)
			for i in 27:
				var u := fposmod(age*0.72+i*0.618,1.0)
				var a := i*2.39+age*(2.5 if storm else 0.46)
				var r := radius*(0.2+0.74*absf(sin(i*0.79)))
				var pos := p+_radial(a)*r+UP*u*2.31
				_billboard(pos,radius*1.13,2.1 if storm else 1.15,BILE,intensity*0.56*sin(PI*u),Brush.VAPOR)
				_glow(pos,0.21,BILE,2.36*intensity*sin(PI*u))
			if storm:
				for i in 4:
					var spiral := PackedVector3Array()
					for j in 17:
						spiral.append(p+_radial(i*1.57+j*0.27-age*4)*(radius-j*0.065)+UP*j*0.126)
					_ribbon(spiral,0.18,BILE,intensity)
			_shine(p+UP*0.86,BILE,intensity*2.0)
		"Burst","Rupture":
			var tint := BILE if spell=="Rupture" else BLOOD
			var size := 3.2 if spell=="Rupture" else maxf(4.0,origin.distance_to(target))
			var wave: float = size*(1.0-pow(1.0-t,3.0))
			_ripple(p,wave,0.43,tint,fade*2.0)
			_ripple(p+UP*0.43,wave*0.91,0.16,tint,fade*1.5)
			for i in 17:
				var d := _radial(i*2.4)
				var path := PackedVector3Array()
				for j in 10:
					var u := j/9.0
					var h := sin(u*PI)*sin(t*PI)*rng.randf_range(0.82,1.56)
					path.append(p+UP*h+d*wave*u)
				_ribbon(path,0.21,tint,2.2*fade)
			_glow(p+UP*0.79,4.2,tint,fade*1.42)
			_sparks(p+UP*0.7,age,5.1,26,tint)
			_shine(p+UP,tint,4.2*fade)
		_:
			var tint := SOUL
			var rise := spell in ["Rise","Ascend"]
			var size := 2.1 if spell=="Ascend" else 1.05
			_glow(p+UP,2.4,tint,fade)
			_shine(p+UP,tint,fade*3.2)
			if rise:
				_ripple(p,size,0.158,tint,fade*1.9)
				for i in 7:
					var path := PackedVector3Array()
					for j in 13:
						var u := j/12.0
						path.append(p+_radial(i*TAU/7+u*1.6+age*3.2)*size*(1-u*0.44)+UP*u*t*4.22)
					_ribbon(path,0.18,tint,fade*1.44)
			else:
				_sparks(p+UP,age,3.56,16,tint)
