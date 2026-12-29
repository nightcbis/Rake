extends Control

const TINTS := [Color("ff8396"),Color("78c9ff"),Color("ffab54")]
var tint := Color.WHITE

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	# Round glass vial, a coloured meniscus and a brass stopper.
	draw_set_transform(size*0.5,0.0,Vector2.ONE*size.x/32.0)
	var glass := tint.lightened(0.35)
	var center := Vector2(0,4)
	draw_rect(Rect2(-4,-10,8,7),glass)
	draw_circle(center,10.5,glass,true,-1,true)
	draw_circle(center,9.0,Color("141c2b"),true,-1,true)
	draw_rect(Rect2(-2.5,-9,5,7),Color("141c2b"))
	var liquid := PackedVector2Array()
	for i in 25:
		liquid.append(center+Vector2.RIGHT.rotated(-0.2+i*(PI+0.4)/24.0)*8.0)
	draw_colored_polygon(liquid,tint.darkened(0.16))
	draw_line(Vector2(-7.3,2.4),Vector2(7.3,2.4),tint.lightened(0.23),1.6,true)
	draw_rect(Rect2(-3.6,-14,7.2,5),Color("b0874f"))
	draw_rect(Rect2(-5.4,-10,10.8,2.6),Color("ffdfaa"))
	draw_arc(center,6.6,3.55,4.2,8,Color.WHITE,1.7,true)
	draw_circle(Vector2(3.2,6),1.4,glass,true,-1,true)
