extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const MapIcon = preload("res://scripts/WorldMapIcon.gd")

const Court = preload("res://scripts/Court.gd")
const NODE_CENTERS := Court.MAP_POINTS
const NODE_COLORS := [
	Color("a2e8a5"), Color("ff994d"), Color("55ebdb"), Color("b6dcff"),
	Color("d5a5ff"), Color("ffda76"), Color("d0c0a0"), Color("66ffdc")
]
const MAP_KIND := ["dungeon", "dungeon", "dungeon", "dungeon", "dungeon", "outdoor", "castle", "town"]
const MAP_KIND_LABELS := ["DUNGEON", "DUNGEON", "DUNGEON", "DUNGEON", "DUNGEON", "OUTSIDE", "CASTLE", "TOWN"]
const ROAD_LINKS := Court.ROAD_LINKS
var country := PackedVector2Array([
	Vector2(130,252), Vector2(210,172), Vector2(350,138), Vector2(490,150),
	Vector2(615,122), Vector2(760,150), Vector2(930,136), Vector2(1096,205),
	Vector2(1148,324), Vector2(1112,430), Vector2(1144,514), Vector2(1032,578),
	Vector2(882,562), Vector2(754,604), Vector2(612,570), Vector2(466,604),
	Vector2(312,564), Vector2(184,514), Vector2(128,414), Vector2(110,324)
])

var court
var available: Array = []
var browsing := false
var reset_prompt: ColorRect
var escape_button: Button
var hover_card: Panel
var hover_title: Label
var hover_detail: Label

func open(map_court, choose: Callable, close: Callable, unlocked: Array = []) -> void:
	court = map_court
	browsing = not choose.is_valid()
	available = unlocked.duplicate()
	name = "WorldMapSelect"
	Style.inset_map(self)
	color = Color.TRANSPARENT
	mouse_filter = Control.MOUSE_FILTER_STOP
	Style.label(self,"WORLD MAP",Rect2(40,22,520,58),39,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(self,"Travel from a waypoint" if browsing else "Choose a destination",Rect2(44,72,540,34),18,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_build_hover_card()
	var map_frame := Panel.new()
	map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_frame.add_theme_stylebox_override("panel",Style.box(Color("09141e66"),Color("806f50"),10))
	Style.place(self,map_frame,Rect2(40,116,1200,530))
	for id in court.NAMES.size():
		var hit_area := Rect2(NODE_CENTERS[id]-Vector2(30,30),Vector2(60,60))
		var region := Button.new()
		Style.place(self,region,hit_area)
		region.focus_mode = Control.FOCUS_NONE
		if not browsing:
			region.pressed.connect(choose.bind(id))
			region.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		region.clip_text = true
		region.text = court.NAMES[id]
		region.name = "Map%02d" % id
		var unlocked_map: bool = id in available
		region.disabled = browsing or not unlocked_map
		if region.disabled:
			region.mouse_default_cursor_shape = Control.CURSOR_ARROW
		for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
			region.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_hover_pressed_color"]:
			region.add_theme_color_override(state,Color.TRANSPARENT)
		region.mouse_entered.connect(_show_hover.bind(id))
		region.mouse_exited.connect(_hide_hover)
		var icon := MapIcon.new()
		icon.setup(MAP_KIND[id],NODE_COLORS[id])
		if not unlocked_map and id!=court.map_id:
			icon.modulate = Color(0.52,0.52,0.52)
		Style.place(region,icon,Rect2(4,4,52,52))
	var here := Style.label(self,"You are here",Rect2(NODE_CENTERS[court.map_id]+(Vector2(-164,-14) if court.map_id in [4,Court.VILLAGE] else Vector2(-61,36)),Vector2(122,28)),15,Style.IVORY)
	here.name = "PlayerLocation"
	here.add_theme_stylebox_override("normal",Style.box(Color("10212b"),Style.GOLD,6))
	Style.button(self,"Reset all maps",Rect2(940,30,216,48),_confirm_reset).name = "ResetAllMaps"
	escape_button = Style.escape_button(self,close)
	Style.ornament(self,Vector2(640,652),260)
	Style.label(self,"DUNGEONS",Rect2(190,656,150,28),13,Style.SILVER)
	Style.label(self,"OUTSIDE",Rect2(365,656,150,28),13,Style.SILVER)
	Style.label(self,"CASTLE",Rect2(540,656,150,28),13,Style.SILVER)
	Style.label(self,"TOWN",Rect2(680,656,100,28),13,Style.SILVER)
	Style.label(self,"Roads connect every region",Rect2(820,656,330,28),13,Style.SILVER)
	Style.label(self,"N",Rect2(1082,506,16,18),13,Style.IVORY,true)
	queue_redraw()

func _confirm_reset() -> void:
	if reset_prompt:
		return
	escape_button.hide()
	reset_prompt = ColorRect.new()
	reset_prompt.color = Color("03090dcc")
	Style.place(self,reset_prompt,Rect2(Vector2.ZERO,size))
	var box := Panel.new()
	box.add_theme_stylebox_override("panel",Style.window_box())
	Style.place(reset_prompt,box,Rect2(346,226,588,268))
	Style.label(box,"Reset all maps?",Rect2(20,18,548,50),30,Style.IVORY,true)
	Style.label(box,"You’ll return to the entrance of this map. All maps will reset.\nUncollected loot, exploration and town portals will be lost.\nYour character and unlocked waypoints will stay.",Rect2(15,77,558,92),16,Style.SILVER)
	Style.escape_button(box,cancel_reset).grab_focus()
	Style.button(box,"Reset all maps",Rect2(178,192,232,48),court.get_parent().reset_all_maps,true).name = "ConfirmResetAll"

func cancel_reset() -> void:
	reset_prompt.queue_free()
	reset_prompt = null
	escape_button.show()

func _build_hover_card() -> void:
	hover_card = Panel.new()
	hover_card.name = "MapHoverCard"
	hover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_card.add_theme_stylebox_override("panel",Style.box(Color("0b1823ee"),Color("c7a86c"),8))
	Style.place(self,hover_card,Rect2(520,20,390,78))
	hover_title = Style.label(hover_card,"Hover a marker",Rect2(16,8,358,32),21,Style.IVORY,true)
	hover_detail = Style.label(hover_card,"Select an icon to travel",Rect2(16,42,358,24),13,Style.SILVER)
	hover_card.hide()

func _destination_detail(id: int) -> String:
	var kind := "Town" if id==court.VILLAGE else "%s map" % MAP_KIND_LABELS[id].capitalize()
	if id==court.map_id:
		return kind+"  ·  You are here"
	if browsing and id in available:
		return kind+"  ·  Waypoint discovered"
	return kind+("  ·  Select to travel" if id in available else "  ·  Locked — visit its waypoint first")

func _show_hover(id: int) -> void:
	if not is_instance_valid(hover_card):
		return
	hover_title.text = court.NAMES[id]
	hover_title.add_theme_color_override("font_color",NODE_COLORS[id])
	hover_detail.text = _destination_detail(id)
	hover_card.show()

func _hide_hover() -> void:
	if is_instance_valid(hover_card):
		hover_card.hide()

func _draw() -> void:
	Style.draw_map_window(self)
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

	var here: Vector2 = NODE_CENTERS[court.map_id]
	draw_circle(here,32,Color("101923"),false,7,true)
	draw_circle(here,32,Style.GOLD,false,3,true)
	draw_colored_polygon(PackedVector2Array([here+Vector2(-9,-47),here+Vector2(9,-47),here+Vector2(0,-34)]),Style.GOLD)
