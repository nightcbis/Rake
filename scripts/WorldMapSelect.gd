extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")

const NODE_RECTS := [
	Rect2(92,430,210,82),
	Rect2(250,278,210,82),
	Rect2(470,142,210,82),
	Rect2(690,278,210,82),
	Rect2(910,430,210,82),
	Rect2(470,470,210,82),
	Rect2(690,112,210,82)
]
const NODE_COLORS := [
	Color("a2e8a5"), Color("ff994d"), Color("55ebdb"), Color("b6dcff"),
	Color("d5a5ff"), Color("ffda76"), Color("d0c0a0")
]

var court

func open(map_court, choose: Callable, close: Callable) -> void:
	court = map_court
	name = "WorldMapSelect"
	size = Vector2(1280,720)
	color = Color("030910e8")
	mouse_filter = Control.MOUSE_FILTER_STOP
	Style.label(self,"WORLD MAP",Rect2(40,22,650,58),39,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(self,"Choose a region to begin your next expedition",Rect2(44,72,640,34),18,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var map_frame := Panel.new()
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_frame.add_theme_stylebox_override("panel",Style.box(Color("09141e66"),Color("806f50"),10))
	Style.place(self,map_frame,Rect2(40,116,1200,530))
	for id in court.COMBAT_COUNT:
		var region := Style.button(self,court.NAMES[id],NODE_RECTS[id],choose.bind(id))
		region.name = "Map%02d" % id
		region.add_theme_font_size_override("font_size",17)
		region.add_theme_color_override("font_color",Style.IVORY)
		region.add_theme_color_override("font_hover_color",Style.IVORY)
		var normal := Style.box(Color("101d2ae8"),NODE_COLORS[id],8)
		normal.content_margin_left = 42
		normal.content_margin_right = 14
		var hover := Style.box(Color("1d3040f5"),NODE_COLORS[id].lightened(0.18),8)
		hover.content_margin_left = 42
		hover.content_margin_right = 14
		var pressed := Style.box(Color("263b4af5"),NODE_COLORS[id],8)
		pressed.content_margin_left = 42
		pressed.content_margin_right = 14
		region.add_theme_stylebox_override("normal",normal)
		region.add_theme_stylebox_override("hover",hover)
		region.add_theme_stylebox_override("pressed",pressed)
		var number := Style.label(region,"%02d" % (id+1),Rect2(10,0,44,82),15,NODE_COLORS[id],true)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var marker := ColorRect.new()
		marker.color = NODE_COLORS[id]
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Style.place(region,marker,Rect2(182,35,12,12))
	Style.button(self,"Esc   ·   Cancel",Rect2(1038,26,190,44),close).add_theme_font_size_override("font_size",17)
	Style.ornament(self,Vector2(640,666),260)
	Style.label(self,"Connected regions",Rect2(480,674,320,28),14,Style.SILVER)
	queue_redraw()

func _draw() -> void:
	# Terrain bands make the travel routes readable at a glance.
	draw_circle(Vector2(182,470),196,Color("19332955"))
	draw_circle(Vector2(356,318),156,Color("4b2b1d55"))
	draw_circle(Vector2(574,184),145,Color("163c4055"))
	draw_circle(Vector2(794,320),160,Color("273b5855"))
	draw_circle(Vector2(1014,470),183,Color("3b245155"))
	draw_circle(Vector2(574,510),155,Color("58482355"))
	draw_circle(Vector2(794,152),151,Color("4a443755"))
	var links := [[0,1],[1,2],[2,3],[3,4],[1,5],[5,4],[2,6],[6,3]]
	for link in links:
		var first: Vector2 = NODE_RECTS[link[0]].get_center()
		var second: Vector2 = NODE_RECTS[link[1]].get_center()
		draw_line(first,second,Color("c5a86766"),4.0,true)
		draw_line(first,second,Color("e6cc8a2c"),1.0,true)
	for id in court.COMBAT_COUNT:
		var center: Vector2 = NODE_RECTS[id].get_center()
		draw_circle(center,7,NODE_COLORS[id])
		draw_circle(center,12,NODE_COLORS[id],false,1.3,true)
