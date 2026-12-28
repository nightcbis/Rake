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
