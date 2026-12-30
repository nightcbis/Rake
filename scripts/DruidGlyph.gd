extends Control

var key: String
var tint: Color
const IVORY := Color("fff4d2")
const INK := Color("122922")
const AMBER := Color("f5c779")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _shape(points: Array, hue: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),hue)

func _leaf(base: Vector2, axis: Vector2, hue: Color) -> void:
	var side := axis.orthogonal()*0.22
	_shape([base,base+axis*0.26+side*0.82,base+axis*0.57+side,base+axis,base+axis*0.57-side,base+axis*0.26-side*0.82],hue)
	_shape([base,base+axis*0.57-side,base+axis],hue.darkened(0.35))
	draw_line(base,base+axis*0.78,IVORY,1.1,true)

func _draw() -> void:
	draw_set_transform(size*0.5,0.0,Vector2.ONE*size.x/56.0)
	for i in 4:
		draw_circle(Vector2.ZERO,25-i*4,Color(tint,0.035))
	match key:
		"Briar":
			for i in [-1,0,1]:
				var base := Vector2(0,16)
				var axis := Vector2.UP.rotated(i*0.54)
				draw_line(base,base+axis*35,tint,2.6,true)
				for k in 3:
					_leaf(base+axis*(9+k*7),axis.rotated(0.7 if k%2==0 else -0.7)*11,IVORY if i==0 else tint)
		"Storm":
			for p: Vector2 in [Vector2(-11,-9),Vector2(1,-14),Vector2(12,-8)]:
				draw_circle(p,8,tint)
			_shape([Vector2(0,-9),Vector2(-10,7),Vector2(-2,7),Vector2(-8,22),Vector2(12,1),Vector2(4,1),Vector2(10,-9)],AMBER)
		"Howl":
			for i in 3:
				draw_arc(Vector2(0,1),11+i*5,-2.54,-0.6,24,tint,2.3,true)
			draw_circle(Vector2(0,4),5,IVORY)
			for side in [-1,1]:
				_leaf(Vector2(0,19),Vector2(18*side,-15),tint)
		"Sun":
			var center := Vector2(-6,6)
			for i in 10:
				var axis := Vector2.from_angle(i*TAU/10)
				draw_line(center+axis*9,center+axis*15,tint,2.5,true)
			draw_circle(center,7,IVORY)
			_leaf(center,Vector2(25,-25),tint)
		"Hail":
			for i in 6:
				var axis := Vector2.UP.rotated(i*TAU/6)
				draw_line(Vector2.ZERO,axis*21,tint,2.8,true)
				for s in [-1,1]:
					draw_line(axis*10,axis*16+axis.orthogonal()*s*6,IVORY,2.0,true)
			draw_circle(Vector2.ZERO,5,IVORY)
		"Wolf":
			for sign_x in [-1,1]:
				var s: int = sign_x
				_shape([Vector2(0,-12),Vector2(s*8,-10),Vector2(s*20,-21),Vector2(s*17,-2),Vector2(s*22,6),Vector2(s*11,8),Vector2(s*4,19),Vector2(0,22)],tint if s>0 else tint.darkened(0.25))
				_shape([Vector2(s*17,-15),Vector2(s*15,-4),Vector2(s*11,-8)],INK)
				_shape([Vector2(s*15,-2),Vector2(s*5,1),Vector2(s*3,9)],INK)
				draw_line(Vector2(s*10,1),Vector2(s*6,3),AMBER,2.4,true)
			_shape([Vector2(-5,14),Vector2(5,14),Vector2(0,20)],INK)
		"Human":
			_shape([Vector2(0,-20),Vector2(-14,-4),Vector2(-18,17),Vector2(0,21),Vector2(18,17),Vector2(14,-4)],tint)
			_shape([Vector2(0,-10),Vector2(-10,1),Vector2(-7,12),Vector2(0,17),Vector2(7,12),Vector2(10,1)],INK)
			for s in [-1,1]:
				draw_line(Vector2(s*3,4),Vector2(s*6,3),AMBER,2.0,true)
				_leaf(Vector2(s*11,-3),Vector2(s*10,-15),AMBER)
		"Thorn":
			_leaf(Vector2(-17,17),Vector2(37,-38),tint)
			for i in 3:
				var p := Vector2(-9+i*7,9-i*7)
				draw_line(p,p+Vector2(-12,1),tint,2,true)
				draw_line(p,p+Vector2(-1,12),tint,2,true)
		"Fang":
			draw_arc(Vector2(0,5),20,PI+0.28,TAU-0.28,24,tint,3,true)
			for s in [-1,1]:
				_shape([Vector2(s*18,-5),Vector2(s*8,-8),Vector2(s*9,6),Vector2(s*5,20),Vector2(s*15,9)],IVORY)
				_shape([Vector2(s*7,-11),Vector2(0,-12),Vector2(s*3,-2)],tint)
		"Rend":
			for i in [-1,0,1]:
				var x: int = i*10
				_shape([Vector2(x+10,-20),Vector2(x-1,-9),Vector2(x-8,6),Vector2(x-11,21),Vector2(x+3,-2)],IVORY if i==0 else tint)
		"Bloom":
			for i in 6:
				_leaf(Vector2.ZERO,Vector2.UP.rotated(i*TAU/6)*22,tint)
			draw_circle(Vector2.ZERO,5,AMBER)
		"Roots":
			for i in [-1,1]:
				var path := PackedVector2Array()
				for j in 23:
					path.append(Vector2(sin(j*0.26+0.8)*i*(7.0+j*0.24),j*1.7-17))
				draw_polyline(path,tint,2.6,true)
				_leaf(path[3],Vector2(i*11,-9),tint)
				_leaf(path[15],Vector2(-i*11,-5),IVORY)
			draw_circle(Vector2(0,-17),3.0,AMBER)
		"Bark":
			_shape([Vector2(0,-21),Vector2(-19,-13),Vector2(-15,8),Vector2(0,22),Vector2(15,8),Vector2(19,-13)],tint)
			_shape([Vector2(0,-17),Vector2(-15,-10),Vector2(-12,6),Vector2(0,18),Vector2(12,6),Vector2(15,-10)],INK)
			draw_line(Vector2(0,18),Vector2(0,-10),IVORY,2.2,true)
			for s in [-1,1]:
				_leaf(Vector2(0,4),Vector2(s*10,-11),tint)
		"Moon":
			var crescent := PackedVector2Array()
			for i in 33:
				crescent.append(Vector2.from_angle(lerpf(0.65,4.76,i/32.0))*20)
			var upper := crescent[-1]
			var lower := crescent[0]
			for i in range(1,24):
				var t := i/24.0
				crescent.append(upper.bezier_interpolate(Vector2(-12,-2),Vector2(-1,15),lower,t))
			draw_colored_polygon(crescent,tint)
			draw_line(Vector2(10,-16),Vector2(10,4),IVORY,2.1,true)
			draw_line(Vector2(2,-6),Vector2(18,-6),IVORY,2.1,true)
			draw_circle(Vector2(10,-6),4,IVORY)
