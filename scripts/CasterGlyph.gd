extends Control

# The caster actions that aren't individual elemental runes.
const IVORY := Color("fff3d6")
const INK := Color("121927")
var key: String
var tint: Color

func _init(id: String, hue: Color) -> void:
	key = id
	tint = hue
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _shape(coords: Array, hue: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(points,hue)

func _star(at: Vector2, radius: float, hue: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at+Vector2.UP.rotated(PI*i/4)*radius*(1.0 if i%2==0 else 0.3))
	draw_colored_polygon(points,hue)

func _skull(at: Vector2, r: float) -> void:
	draw_circle(at,r,tint)
	draw_circle(at-Vector2(0,r*0.14),r*0.8,tint.lightened(0.25))
	for s in [-1,1]:
		var eye := at+Vector2(r*s*0.41,r*0.17)
		draw_circle(eye,r*0.28,INK)
		draw_circle(eye,r*0.11,Color("79ffdd"))
	for i in [-1,0,1]:
		var start := at+Vector2(i*r*0.36,r*0.7)
		draw_line(start,start+Vector2.DOWN*r*0.58,IVORY,r*0.25,true)
	draw_circle(at+Vector2.DOWN*r*0.52,r*0.1,INK)

func _draw() -> void:
	draw_set_transform(size*0.5,0.0,Vector2.ONE*size.x/56.0)
	for i in 5:
		draw_circle(Vector2.ZERO,25-i*3.4,Color(tint,0.04))
	match key:
		"Cage":
			for i in 5:
				var x := i*8-16
				var y := 18-absi(i-2)*3
				draw_line(Vector2(x,-y),Vector2(x,y),tint,3,true)
				for s in [-1,1]:
					draw_circle(Vector2(x,s*y),3,IVORY)
			_skull(Vector2(0,-2),8)
		"Archer":
			draw_arc(Vector2(-7,0),19,-1.7,1.7,32,tint,3,true)
			draw_polyline(PackedVector2Array([Vector2(-10,-19),Vector2(-17,0),Vector2(-10,19)]),IVORY,1.5,true)
			draw_line(Vector2(-17,0),Vector2(18,0),IVORY,2,true)
			_shape([13,-6,24,0,13,6],tint)
			_skull(Vector2(-7,-1),6)
		"Tap":
			for i in 3:
				var ray := Vector2.UP.rotated(i*TAU/3)
				var p := ray*16
				draw_circle(p,5,tint)
				draw_line(p,ray*6,tint,2,true)
			_star(Vector2.ZERO,11,IVORY)
		"Rot":
			_shape([-13,14,-13,-10,-6,-18,6,-18,13,-10,13,14],tint.darkened(0.25))
			draw_line(Vector2(-20,15),Vector2(20,15),tint,3,true)
			_skull(Vector2(0,-4),8)
			for p in [Vector2(-19,-8),Vector2(18,-12),Vector2(19,1)]:
				draw_circle(p,2.5,tint)
		"Pact":
			for s in [-1,1]:
				draw_line(Vector2(-16*s,16),Vector2(15*s,-14),IVORY,3.6,true)
				draw_circle(Vector2(16*s,16),3.3,IVORY)
				draw_circle(Vector2(15*s,-14),3.3,IVORY)
			_skull(Vector2(0,-3),12)
		"Clear":
			draw_arc(Vector2.ZERO,18,-2.14,2.50,36,tint,3.2,true)
			_shape([-20,3,-11,15,-6,2],tint)
			draw_line(Vector2(-6,-6),Vector2(6,6),IVORY,3.0,true)
			draw_line(Vector2(6,-6),Vector2(-6,6),IVORY,3.0,true)
			_star(Vector2(-15,-12),6,tint)
		"Empty","Pair":
			for x in [-11,11]:
				var center := Vector2(x,0)
				var diamond := PackedVector2Array([center+Vector2.LEFT*10,center+Vector2.UP*13,center+Vector2.RIGHT*10,center+Vector2.DOWN*13,center+Vector2.LEFT*10])
				draw_polyline(diamond,tint,2.0,true)
			if key=="Pair":
				_shape([-21,0,-11,-13,-1,0,-11,13],tint)
				_star(Vector2(-11,0),7,IVORY)
		"Q":
			_skull(Vector2(0,-3),13)
			for s in [-1,1]:
				var p := Vector2(17*s,3)
				draw_line(p,p+Vector2(0,-13),tint,2.4,true)
				_shape([12*s,-8,17*s,-17,22*s,-8],tint)
			draw_arc(Vector2.ZERO,20,0.38,2.76,22,tint,2.2,true)
		"E":
			for i in 10:
				var p := Vector2.UP.rotated(TAU*i/10.0)
				var side := p.orthogonal()*3
				draw_colored_polygon(PackedVector2Array([p*12-side,p*(24 if i%2==0 else 19),p*12+side]),tint)
			_skull(Vector2(0,-1),9)
		"R":
			for i in 3:
				var p := Vector2.UP.rotated(TAU*i/3.0)*9
				draw_arc(p,10,TAU*i/3.0-3.1,TAU*i/3.0+1.6,26,tint,3.3,true)
				draw_circle(p,3.2,tint)
			draw_circle(Vector2.ZERO,6,INK)
			draw_circle(Vector2.ZERO,4.0,IVORY)
		"T":
			_skull(Vector2(0,6),11)
			_shape([-17,-18,-7,-10,0,-23,7,-10,17,-18,13,-3,0,-6,-13,-3],tint)
			_shape([-4,-11,0,-18,4,-11,0,-7],IVORY)
			for s in [-1,1]:
				_shape([14*s,3,21*s,-4,19*s,11,10*s,19],tint.darkened(0.25))
		"M1":
			draw_line(Vector2(-17,17),Vector2(5,-5),tint.darkened(0.24),6.5,true)
			draw_line(Vector2(-17,17),Vector2(5,-5),IVORY,2.4,true)
			_shape([-9,-3,21,-21,3,9,1,-1],tint)
			_shape([-9,-3,21,-21,1,-1],IVORY)
			for i in 3:
				var n := i*5
				_shape([-1-n,1+n,-12-n,6+n,-6-n,6+n,-6-n,12+n],tint)
			for p in [Vector2(-19,15),Vector2(-15,19)]:
				draw_circle(p,3.4,tint)
		"M2":
			_shape([0,-22,4,-12,11,0,12,8,8,15,0,18,-8,15,-12,8,-11,0,-4,-12],tint)
			_shape([0,-14,0,14,-7,11,-9,5],tint.darkened(0.3))
			draw_arc(Vector2(0,6),8,0.1,1.52,16,IVORY,2.5,true)
			for s in [-1,1]:
				_shape([22*s,-13,13*s,-6,20*s,0,18*s,-6],IVORY)
