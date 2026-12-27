extends Control

# Draw the same four elemental marks at dock and grimoire sizes.
var element := 0
const Catalog = preload("res://scripts/SpellCatalog.gd")

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var color: Color = Catalog.COLORS[element]
	draw_set_transform(size*0.5,0.0,Vector2.ONE*size.x/48.0)
	for i in 5:
		draw_circle(Vector2.ZERO,23-i*2.7,Color(color,0.047))
	match element:
		0:
			_shape([-2,-21, 7,-12, 9,-4, 14,-9, 16,4, 12,13, 4,18, -6,18, -14,11, -16,2, -10,-10, -8,-2, -2,-10],color)
			_shape([1,-7,8,7,5,14,0,18,-6,14,-8,8],Color("fff1b1"))
		1:
			_shape([0,-20,13,-8,9,10,0,19,-9,10,-13,-8],color)
			_shape([0,-15,0,14,-7,7,-9,-7],color.darkened(0.52))
			_shape([0,-15,9,-7,0,-3],Color("fff5d5"))
			for side in [-1,1]:
				_shape([side*20,-1,side*18,10,side*10,15,side*14,7],color)
		2:
			_shape([0,-21,6,-11,13,0,14,7,11,14,4,18,-4,18,-11,14,-14,7,-13,0,-6,-11],color)
			draw_arc(Vector2(0,5),9,0.5,3.38,22,Color("d9ffff"),3.5,true)
			_shape([0,-13,2,3,-8,4],color.darkened(0.21))
		3:
			for i in 3:
				var p := [Vector2(3,-12),Vector2(13,-3),Vector2(5,13)][i] as Vector2
				var sign_y := -1.0 if i==2 else 1.0
				draw_line(Vector2(-17+(i%2)*5,p.y+5*sign_y),p+Vector2(0,5*sign_y),color,3.4,true)
				draw_arc(p,5,PI/2*sign_y,-PI*0.96*sign_y,19,color,3.4,true)

func _shape(coords: Array, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(points,color)
