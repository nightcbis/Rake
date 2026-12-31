extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const MapIcon = preload("res://scripts/WorldMapIcon.gd")

# The positions form a country shape rather than a menu grid. The buttons sit
# over the map as transparent hit areas, while the icons are drawn as
# children so the existing portal test can still identify every destination.
const NODE_RECTS := [
	Rect2(118,416,196,98),
	Rect2(268,275,196,98),
	Rect2(466,165,196,98),
	Rect2(640,280,196,98),
	Rect2(892,410,196,98),
	Rect2(490,475,196,98),
	Rect2(760,125,196,98),
	Rect2(900,510,196,80)
]
const NODE_CENTERS := [
	Vector2(216,465), Vector2(366,324), Vector2(564,214), Vector2(738,329),
	Vector2(990,459), Vector2(588,524), Vector2(858,174), Vector2(998,550)
]
const NODE_COLORS := [
	Color("a2e8a5"), Color("ff994d"), Color("55ebdb"), Color("b6dcff"),
	Color("d5a5ff"), Color("ffda76"), Color("d0c0a0"), Color("66ffdc")
]
const MAP_KIND := ["dungeon", "dungeon", "dungeon", "dungeon", "dungeon", "outdoor", "castle", "town"]
const MAP_KIND_LABELS := ["DUNGEON", "DUNGEON", "DUNGEON", "DUNGEON", "DUNGEON", "OUTSIDE", "CASTLE", "TOWN"]
const ROAD_LINKS := [[0,1],[1,2],[2,3],[3,4],[1,5],[5,4],[2,6],[6,3],[4,7],[5,7]]
var country := PackedVector2Array([
	Vector2(130,252), Vector2(210,172), Vector2(350,138), Vector2(490,150),
	Vector2(615,122), Vector2(760,150), Vector2(930,136), Vector2(1096,205),
	Vector2(1148,324), Vector2(1112,430), Vector2(1144,514), Vector2(1032,578),
	Vector2(882,562), Vector2(754,604), Vector2(612,570), Vector2(466,604),
	Vector2(312,564), Vector2(184,514), Vector2(128,414), Vector2(110,324)
])

var court
var available: Array = []
var hover_card: Panel
var hover_title: Label
var hover_detail: Label

func open(map_court, choose: Callable, close: Callable, unlocked: Array = []) -> void:
	court = map_court
	available = unlocked.duplicate()
	name = "WorldMapSelect"
	size = Vector2(1280,720)
	color = Color("030910e8")
	mouse_filter = Control.MOUSE_FILTER_STOP
	Style.label(self,"WORLD MAP",Rect2(40,22,520,58),39,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(self,"Choose a destination",Rect2(44,72,540,34),18,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_build_hover_card()
	var map_frame := Panel.new()
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_frame.add_theme_stylebox_override("panel",Style.box(Color("09141e66"),Color("806f50"),10))
	Style.place(self,map_frame,Rect2(40,116,1200,530))
	for id in court.NAMES.size():
		var region := Style.button(self,court.NAMES[id],NODE_RECTS[id],choose.bind(id))
		region.name = "Map%02d" % id
		var unlocked_map: bool = id in available
		region.disabled = not unlocked_map
		region.tooltip_text = ("%s\n%s map" % [court.NAMES[id],MAP_KIND_LABELS[id].capitalize()]) if unlocked_map else ("%s\nLocked — visit its waypoint first" % court.NAMES[id])
		region.add_theme_color_override("font_color",Color.TRANSPARENT)
		region.add_theme_color_override("font_hover_color",Color.TRANSPARENT)
		region.add_theme_color_override("font_pressed_color",Color.TRANSPARENT)
		region.add_theme_color_override("font_focus_color",Color.TRANSPARENT)
		var normal := Style.box(Color.TRANSPARENT,Color.TRANSPARENT,12)
		normal.content_margin_left = 4
		normal.content_margin_right = 4
		var hover := Style.box(Color.TRANSPARENT,Color.TRANSPARENT,12)
		hover.content_margin_left = 4
		hover.content_margin_right = 4
		var pressed := Style.box(Color.TRANSPARENT,Color.TRANSPARENT,12)
		pressed.content_margin_left = 4
		pressed.content_margin_right = 4
		region.add_theme_stylebox_override("normal",normal)
		region.add_theme_stylebox_override("hover",hover)
		region.add_theme_stylebox_override("pressed",pressed)
		region.add_theme_stylebox_override("focus",Style.box(Color.TRANSPARENT,Color.TRANSPARENT,12))
		region.mouse_entered.connect(_show_hover.bind(id))
		region.mouse_exited.connect(_hide_hover)
		var icon := MapIcon.new()
		icon.setup(MAP_KIND[id],NODE_COLORS[id])
		Style.place(region,icon,Rect2(72,23,52,52))
	Style.button(self,"Esc   ·   Cancel",Rect2(1038,26,190,44),close).add_theme_font_size_override("font_size",17)
	Style.ornament(self,Vector2(640,666),260)
	Style.label(self,"DUNGEONS",Rect2(190,656,150,28),13,Style.SILVER)
	Style.label(self,"OUTSIDE",Rect2(365,656,150,28),13,Style.SILVER)
	Style.label(self,"CASTLE",Rect2(540,656,150,28),13,Style.SILVER)
	Style.label(self,"TOWN",Rect2(680,656,100,28),13,Style.SILVER)
	Style.label(self,"Roads connect every region",Rect2(820,656,330,28),13,Style.SILVER)
	queue_redraw()

func _build_hover_card() -> void:
	hover_card = Panel.new()
	hover_card.name = "MapHoverCard"
	hover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_card.add_theme_stylebox_override("panel",Style.box(Color("0b1823ee"),Color("c7a86c"),8))
	Style.place(self,hover_card,Rect2(620,20,390,78))
	hover_title = Style.label(hover_card,"Hover a marker",Rect2(16,8,358,32),21,Style.IVORY,true)
	hover_detail = Style.label(hover_card,"Select an icon to travel",Rect2(16,42,358,24),13,Style.SILVER)
	hover_card.hide()

func _show_hover(id: int) -> void:
	if not is_instance_valid(hover_card):
		return
	hover_title.text = court.NAMES[id]
	hover_title.add_theme_color_override("font_color",NODE_COLORS[id])
	hover_detail.text = ("Town" if id==court.VILLAGE else "%s map" % MAP_KIND_LABELS[id].capitalize())+"  ·  Select to travel"
	hover_card.show()

func _hide_hover() -> void:
	if is_instance_valid(hover_card):
		hover_card.hide()

func _draw() -> void:
	# A warm, irregular country silhouette keeps the selector feeling like a map.
	draw_colored_polygon(country,Color("5b4b3ad8"))
	var country_edge := PackedVector2Array(country)
	country_edge.append(country[0])
	draw_polyline(country_edge,Color("241a14"),9.0,true)
	draw_polyline(country_edge,Color("d6b77c"),3.0,true)
	# Muted terrain regions inside the country.
	draw_colored_polygon(PackedVector2Array([Vector2(132,252),Vector2(350,138),Vector2(490,150),Vector2(430,312),Vector2(220,350)]),Color("81674b55"))
	draw_colored_polygon(PackedVector2Array([Vector2(490,150),Vector2(760,150),Vector2(820,278),Vector2(620,350),Vector2(430,312)]),Color("66715b55"))
	draw_colored_polygon(PackedVector2Array([Vector2(820,278),Vector2(1096,205),Vector2(1148,324),Vector2(1112,430),Vector2(900,420)]),Color("6c566f55"))
	draw_colored_polygon(PackedVector2Array([Vector2(220,350),Vector2(430,312),Vector2(620,350),Vector2(580,550),Vector2(312,564),Vector2(184,514)]),Color("7d765055"))
	draw_colored_polygon(PackedVector2Array([Vector2(620,350),Vector2(900,420),Vector2(1032,578),Vector2(882,562),Vector2(754,604),Vector2(580,550)]),Color("6b604b55"))
	# A river and a few contour strokes give the country some geography.
	var river := PackedVector2Array([Vector2(454,148),Vector2(474,228),Vector2(452,310),Vector2(486,392),Vector2(470,486),Vector2(518,570)])
	draw_polyline(river,Color("263e4d99"),10.0,true)
	draw_polyline(river,Color("8bb6b888"),3.0,true)
	for contour in [
		PackedVector2Array([Vector2(175,290),Vector2(270,238),Vector2(360,250)]),
		PackedVector2Array([Vector2(740,220),Vector2(820,190),Vector2(910,208)]),
		PackedVector2Array([Vector2(900,500),Vector2(980,520),Vector2(1060,500)])
	]:
		draw_polyline(contour,Color("e1c79036"),2.0,true)
	# Roads are drawn beneath the marker controls.
	for link in ROAD_LINKS:
		var first: Vector2 = NODE_CENTERS[link[0]]
		var second: Vector2 = NODE_CENTERS[link[1]]
		draw_line(first,second,Color("281d16"),12.0,true)
		draw_line(first,second,Color("d5b879"),7.0,true)
		draw_line(first,second,Color("f1dda6"),1.5,true)
	# A small compass rose completes the map treatment.
	var compass := Vector2(1090,548)
	draw_circle(compass,24,Color("20171199"))
	draw_line(compass+Vector2(0,-18),compass+Vector2(0,18),Color("dfc58e"),2.0,true)
	draw_line(compass+Vector2(-18,0),compass+Vector2(18,0),Color("dfc58e"),2.0,true)
	draw_colored_polygon(PackedVector2Array([compass+Vector2(0,-22),compass+Vector2(-4,-10),compass+Vector2(4,-10)]),Color("f5e2af"))
	Style.label(self,"N",Rect2(compass.x-8,compass.y-42,16,18),13,Style.IVORY,true)
