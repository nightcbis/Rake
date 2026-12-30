extends Control

var key: String
var tint: Color
const BRASS := Color("ebbb61")
const WHITE := Color("fff7ce")
const BLUE := Color("132840")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_set_transform(size*0.5,0.0,Vector2.ONE*size.x/56.0)
	for i in 4:
		draw_circle(Vector2.ZERO,24-i*4,Color(tint,0.045))
	match key:
		"Rally":
			_shape([Vector2(-19,-8),Vector2(-15,0),Vector2(-2,1),Vector2(12,-11),Vector2(18,6),Vector2(4,13),Vector2(-12,10),Vector2(-22,0)],tint)
			draw_line(Vector2(11,-12),Vector2(18,7),WHITE,4,true)
			for i in 3:
				var ray := Vector2.RIGHT.rotated(-1.6+i*0.52)
				draw_line(Vector2(9,-7)+ray*7,Vector2(9,-7)+ray*14,WHITE,2.1,true)
		"Skewer":
			draw_line(Vector2(-17,18),Vector2(12,-11),WHITE,3.8,true)
			_shape([Vector2(-5,-4),Vector2(21,-21),Vector2(5,6),Vector2(5,-5)],tint)
			for i in 3:
				var p := Vector2(-14+i*6,7-i*6)
				draw_line(p,p+Vector2(-7,-1),tint,2,true)
		"Wind":
			for side in [-1,1]:
				for i in 3:
					var p := Vector2(6*side,10-i*5)
					draw_line(p,p+Vector2(side*(10+i*2),-7-i*2),tint,3.4,true)
			draw_line(Vector2(0,-14),Vector2(0,15),WHITE,4.0,true)
			draw_line(Vector2(-7,-5),Vector2(7,-5),WHITE,4.0,true)
		"Whirl":
			for i in 3:
				var a := i*TAU/3.0
				draw_arc(Vector2.ZERO,18,a,a+1.65,18,tint,3,true)
				var p := Vector2.from_angle(a+1.65)
				_shape([p*12,p*22,p*17+p.rotated(PI/2)*10],WHITE)
			_sun(Vector2.ZERO,9)
		"Titan":
			draw_line(Vector2(-12,17),Vector2(5,-8),BRASS,6,true)
			_shape([Vector2(-9,-12),Vector2(-2,-22),Vector2(21,-7),Vector2(14,4)],tint)
			draw_line(Vector2(-4,-15),Vector2(16,-2),WHITE,2.2,true)
			for i in 3:
				draw_line(Vector2(1+i*3,11-i*2),Vector2(4+i*7,21-i*4),tint,2.4,true)
		"Q","M1":
			var angle := 0.79 if key=="M1" else -0.62
			var axis := Vector2.UP.rotated(angle)
			var side := Vector2.RIGHT.rotated(angle)
			var hilt := -axis*8.0
			draw_line(hilt,-axis*21,BRASS,5,true)
			_shape([hilt-side*4,axis*16-side*4,axis*25,axis*16+side*4,hilt+side*4],tint)
			_shape([hilt,axis*25,axis*16+side*4,hilt+side*4],tint.darkened(0.35))
			draw_line(hilt-side*10,hilt+side*10,BRASS,3.8,true)
			draw_circle(-axis*21,3.5,WHITE)
			if key=="Q":
				for i in 2:
					draw_arc(Vector2(-3,1),19+i*4,-1.42,0.96,24,tint,2.1,true)
		"E":
			for i in 7:
				var dir := Vector2.UP.rotated((i-3)*0.45)
				_shape([dir*5,dir*22+dir.orthogonal()*2.5,dir*13-dir.orthogonal()*3],tint)
			draw_line(Vector2(-21,9),Vector2(-5,9),WHITE,2.5,true)
			draw_line(Vector2(5,9),Vector2(21,9),WHITE,2.5,true)
			_shape([Vector2(-5,5),Vector2(2,5),Vector2(-1,13),Vector2(5,13),Vector2(-5,24),Vector2(-3,16),Vector2(-8,16)],BRASS)
		"R","M2":
			if key=="R":
				draw_arc(Vector2.ZERO,23,-1.34,2.25,28,tint,2.2,true)
				_shape([Vector2(-18,10),Vector2(-20,21),Vector2(-8,17)],tint)
			else:
				for i in 3:
					draw_line(Vector2(-23,7*i-6),Vector2(-13,7*i-6),tint,2.4,true)
			var p := Vector2(0,0) if key=="R" else Vector2(5,0)
			var contour := PackedVector2Array()
			for point: Vector2 in [Vector2(0,-18),Vector2(16,-12),Vector2(13,6),Vector2(0,20),Vector2(-13,6),Vector2(-16,-12)]:
				contour.append(p+point)
			draw_colored_polygon(contour,BLUE)
			contour.append(contour[0])
			draw_polyline(contour,tint,2.5,true)
			_sun(p,10)
		"T":
			_sun(Vector2.ZERO,24)

func _shape(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _sun(p: Vector2, radius: float) -> void:
	for i in 10:
		var ray := Vector2.UP.rotated(i*TAU/10)
		var base := p+ray*radius*0.43
		var cross := ray.orthogonal()*radius*0.15
		_shape([base-cross,p+ray*radius,base+cross],BRASS if i%2 else WHITE)
	draw_circle(p,radius*0.37,BRASS)
	draw_circle(p,radius*0.25,WHITE)
