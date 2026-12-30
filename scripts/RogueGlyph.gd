extends Control

var key: String
var tint: Color
const SHINE := Color("fff0ce")
const BRASS := Color("dc9d54")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	draw_set_transform(size*0.5,0.0,Vector2.ONE*size.x/56.0)
	for i in 4:
		draw_circle(Vector2.ZERO,25-i*4,Color(tint,0.035))
	match key:
		"Smoke":
			for p: Vector2 in [Vector2(-13,5),Vector2(3,8),Vector2(13,0),Vector2(-3,-8)]:
				draw_circle(p,9,tint.darkened(0.35))
				draw_arc(p,9,-2.8,-0.5,12,tint,2.3,true)
			draw_arc(Vector2(4,-16),5,0.0,4.6,20,SHINE,2.1,true)
		"Ricochet":
			var path := PackedVector2Array([Vector2(-19,10),Vector2(-8,-13),Vector2(4,10),Vector2(16,-12)])
			draw_polyline(path,tint,2.6,true)
			for p in path:
				draw_circle(p,3.6,SHINE)
			_blade(Vector2(12,-6),0.46,0.69)
		"Venom":
			draw_line(Vector2(-7,-19),Vector2(7,-19),SHINE,4,true)
			draw_polyline(PackedVector2Array([Vector2(-5,-18),Vector2(-5,-8),Vector2(-16,10),Vector2(-12,16),Vector2(12,16),Vector2(16,10),Vector2(5,-8),Vector2(5,-18)]),tint,2.6,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-8,2),Vector2(8,0),Vector2(13,11),Vector2(-13,11)]),tint)
			draw_circle(Vector2(-2,-4),2.3,SHINE)
		"Siphon":
			_blade(Vector2.ZERO,0.55,0.95)
			for i in 2:
				draw_arc(Vector2.ZERO,15+i*4,0.0+i*PI,1.7+i*PI,18,tint,2.4,true)
				draw_circle(Vector2.from_angle(1.7+i*PI)*(15+i*4),3.1,SHINE)
		"Detonate":
			for i in 8:
				var ray := Vector2.UP.rotated(i*TAU/8)
				draw_line(ray*13,ray*(23 if i%2==0 else 18),tint,3,true)
			draw_circle(Vector2(0,3),7.8,tint)
			draw_colored_polygon(PackedVector2Array([Vector2(-7,1),Vector2(0,-12),Vector2(7,1)]),tint)
			draw_arc(Vector2(0,3),5,0,1.6,12,SHINE,2,true)
		"Q":
			for i in [-1,1,0]:
				_blade(Vector2(i*9,0),i*0.62,0.85 if i==0 else 0.78)
		"E":
			for i in 2:
				var a := PI*i+0.14
				draw_arc(Vector2.ZERO,20,a,a+2.36,20,tint,2.4,true)
				draw_arc(Vector2.ZERO,15,a+0.45,a+2.23,20,tint.darkened(0.23),1.6,true)
				_blade(Vector2.UP.rotated(a)*6.0,a+1.35,0.62)
		"R":
			_blade(Vector2(-3,-1),0.61,1.03)
			for p: Vector2 in [Vector2(12,9),Vector2(5,16),Vector2(-13,-12)]:
				draw_circle(p,3.0,tint)
				draw_colored_polygon(PackedVector2Array([p+Vector2(-2.8,0),p+Vector2(1,-6),p+Vector2(2.8,0)]),tint)
		"T":
			_blade(Vector2.ZERO,-0.77,1.09)
			_blade(Vector2.ZERO,0.77,1.09)
			draw_circle(Vector2.ZERO,3.1,SHINE)
		"M1":
			draw_arc(Vector2(-1,1),20,0.3,2.85,22,tint,2.5,true)
			_blade(Vector2(-1,-2),0.68,1.08)
		"M2":
			for i in 3:
				var p := Vector2(-19+i*7,5+i*6)
				draw_line(p,p+Vector2(10,-10),tint,1.9,true)
			_blade(Vector2(3,-3),0.8,0.97)

func _blade(at: Vector2, angle: float, scale_by: float) -> void:
	var axis := Vector2.UP.rotated(angle)*scale_by
	var cross := Vector2.RIGHT.rotated(angle)*scale_by
	var handle := at-axis*8
	var tip := at+axis*24
	var edge := at+axis*3
	draw_line(handle,at-axis*19,BRASS,4.0*scale_by,true)
	draw_line(at-axis*11-cross*2,at-axis*14+cross*2,SHINE,1.3,true)
	draw_circle(at-axis*19,2.9*scale_by,BRASS)
	draw_colored_polygon(PackedVector2Array([handle-cross*3,edge-cross*4,tip,edge+cross*4,handle+cross*3]),tint)
	draw_colored_polygon(PackedVector2Array([handle,tip,edge+cross*4,handle+cross*3]),tint.darkened(0.48))
	draw_line(edge-cross*4,tip,SHINE,1.35,true)
	draw_line(handle-cross*7,handle+cross*7,BRASS,3.5*scale_by,true)
	draw_circle(handle,2.0*scale_by,SHINE)
