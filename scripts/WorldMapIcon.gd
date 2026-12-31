extends Control

var icon_kind := "dungeon"
var accent := Color.WHITE

func setup(kind: String, color: Color) -> void:
	icon_kind = kind
	accent = color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(52,52)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center+Vector2(0,2),23,Color("02070c99"))
	draw_circle(center,23,Color("15222ddd"))
	draw_arc(center,23,0.0,TAU,32,Color("e9cf9566"),2.0,true)
	match icon_kind:
		"outdoor":
			_draw_outdoor(center)
		"castle":
			_draw_castle(center)
		"town":
			_draw_town(center)
		_:
			_draw_dungeon(center)

func _draw_dungeon(center: Vector2) -> void:
	var cave := PackedVector2Array([
		center+Vector2(-16,15), center+Vector2(-16,3), center+Vector2(-12,-8),
		center+Vector2(-4,-15), center+Vector2(6,-15), center+Vector2(14,-7),
		center+Vector2(16,15)
	])
	draw_colored_polygon(cave,Color("080d13"))
	draw_colored_polygon(PackedVector2Array([
		center+Vector2(-10,15), center+Vector2(-10,3), center+Vector2(-7,-5),
		center+Vector2(0,-9), center+Vector2(8,-5), center+Vector2(10,15)
	]),accent.darkened(0.35))
	draw_colored_polygon(PackedVector2Array([
		center+Vector2(-13,-7), center+Vector2(-8,-18), center+Vector2(-4,-7),
		center+Vector2(2,-17), center+Vector2(6,-7), center+Vector2(13,-13),
		center+Vector2(16,-4), center+Vector2(10,-6), center+Vector2(5,-2),
		center+Vector2(0,-8), center+Vector2(-5,-2), center+Vector2(-10,-5)
	]),Color("b8d0ca"))
	draw_line(center+Vector2(0,15),center+Vector2(0,2),Color("dce7dc"),2.0,true)

func _draw_outdoor(center: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([
		center+Vector2(-20,15), center+Vector2(-7,1), center+Vector2(3,8),
		center+Vector2(13,-3), center+Vector2(22,15)
	]),Color("2a3d31"))
	draw_line(center+Vector2(-3,15),center+Vector2(-3,-3),Color("8c6b43"),4.0,true)
	draw_line(center+Vector2(-3,4),center+Vector2(-12,-3),Color("8c6b43"),2.0,true)
	draw_line(center+Vector2(-3,1),center+Vector2(8,-8),Color("8c6b43"),2.0,true)
	draw_circle(center+Vector2(-9,-9),9,accent.darkened(0.2))
	draw_circle(center+Vector2(5,-12),11,accent)
	draw_circle(center+Vector2(14,-3),8,accent.lightened(0.15))
	draw_line(center+Vector2(-18,15),center+Vector2(18,15),Color("d8c184"),2.0,true)

func _draw_castle(center: Vector2) -> void:
	var stone := accent.darkened(0.28)
	draw_rect(Rect2(center+Vector2(-15,-4),Vector2(30,19)),stone)
	draw_rect(Rect2(center+Vector2(-21,-13),Vector2(10,28)),stone.lightened(0.12))
	draw_rect(Rect2(center+Vector2(11,-13),Vector2(10,28)),stone.lightened(0.12))
	for x in [-21,-15,-9,11,17,23]:
		draw_rect(Rect2(center+Vector2(x,-18),Vector2(4,6)),stone.lightened(0.2))
	draw_colored_polygon(PackedVector2Array([
		center+Vector2(-5,15), center+Vector2(-5,7), center+Vector2(0,2),
		center+Vector2(5,7), center+Vector2(5,15)
	]),Color("15151a"))
	draw_line(center+Vector2(-21,15),center+Vector2(21,15),Color("e0d1ad"),2.0,true)

func _draw_town(center: Vector2) -> void:
	var stone := accent.darkened(0.35)
	draw_rect(Rect2(center+Vector2(-18,-1),Vector2(36,18)),stone)
	draw_colored_polygon(PackedVector2Array([
		center+Vector2(-22,-1),center+Vector2(0,-18),center+Vector2(22,-1)
	]),accent.darkened(0.1))
	draw_rect(Rect2(center+Vector2(-5,7),Vector2(10,10)),Color("101820"))
	draw_rect(Rect2(center+Vector2(-14,4),Vector2(6,6)),Color("ffdf8a"))
	draw_rect(Rect2(center+Vector2(8,4),Vector2(6,6)),Color("ffdf8a"))
	draw_line(center+Vector2(-22,18),center+Vector2(22,18),Color("e0d1ad"),2.0,true)
