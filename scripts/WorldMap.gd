extends Control

const Bindings = preload("res://scripts/Bindings.gd")

const Style = preload("res://scripts/MenuStyle.gd")
const Minimap = preload("res://scripts/Minimap.gd")
const AREA := Rect2(26,94,1228,548)
const GOLD := Style.GOLD
var atlas: ShaderMaterial
var panel := ColorRect.new()
var marker := Node2D.new()
var bounds: Rect2
var player_cell: Vector2
var focus: Vector2
var zoom := 1.0
var fit_zoom := 1.0
var dragging := false
var scale_text: Label
var show_portal := false
var objectives := {}
var pins: Node2D

func open(map: Minimap, close: Callable) -> void:
	name = "WorldMap"
	size = Vector2(1280,720)
	# Freeze on the last gameplay position. Panning only ever changes the view.
	var known := map.snapshot()
	show_portal = map.portal_known
	var lo := map.dimensions
	var hi := Vector2i.ZERO
	for id in known.size():
		if known[id]==0:
			continue
		var point := Vector2i(id%map.dimensions.x,id/map.dimensions.x)
		lo = lo.min(point)
		hi = hi.max(point)
	bounds = Rect2(Vector2(lo),Vector2(hi-lo+Vector2i.ONE))
	player_cell = map.chart.get_shader_parameter("focus")
	fit_zoom = minf(13.0,minf((AREA.size.x-160)/bounds.size.x,(AREA.size.y-90)/bounds.size.y))
	atlas = map.chart.duplicate()
	atlas.set_shader_parameter("expanded",true)
	atlas.set_shader_parameter("chart_size",AREA.size)
	panel.material = atlas
	panel.clip_contents = true
	panel.mouse_default_cursor_shape = Control.CURSOR_DRAG
	panel.gui_input.connect(_pan)
	Style.place(self,panel,AREA)
	panel.add_child(marker)
	marker.rotation = map.arrow.rotation
	marker.scale = Vector2.ONE*1.35
	marker.draw.connect(_draw_marker)
	var court = map.court
	var title := Style.label(self,court.NAMES[court.map_id],Rect2(45,15,534,64),35,Style.IVORY,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fraction := 100.0*known.count(255)/maxi(1,map.terrain.count(255))
	var progress := "%.1f%% explored" % fraction
	if court.dungeon:
		progress += "     ·     %d / 5 guardians" % map.arena.cleared
		for unit in map.arena.population.enemies:
			if unit.seal<0 or unit.seal==court.SEALS:
				continue
			var cell := map._cell(unit.home)
			if cell>=0 and known[cell]:
				objectives[(Vector2(unit.home.x,unit.home.z)-map.origin)*Minimap.SCALE] = false
		if not court.dungeon.boss_defeated and map.arena.cleared>=court.dungeon.REQUIRED:
			var site: Vector3 = court.dungeon.boss_site
			var target := (Vector2(site.x,site.z)-map.origin)*Minimap.SCALE
			objectives[target] = true
			bounds = bounds.expand(target)
			fit_zoom = minf(13.0,minf((AREA.size.x-160)/bounds.size.x,(AREA.size.y-90)/bounds.size.y))
		pins = Node2D.new()
		panel.add_child(pins)
		panel.move_child(pins,0)
		pins.draw.connect(_draw_objectives)
	elif court.map_id != court.VILLAGE:
		progress += "     ·     %d / %d seals" % [map.arena.cleared, court.SEALS]
	Style.label(self,progress,Rect2(660,25,389,45),18,Style.SILVER)
	Style.button(self,Bindings.label("world_map")+"   Close",Rect2(1072,23,164,47),close)
	Style.label(self,"You",Rect2(65,664,53,33),17,Style.IVORY)
	Style.label(self,"Drag to pan      ·      Scroll to zoom",Rect2(134,664,333,33),16,Style.SILVER)
	if show_portal:
		Style.label(self,"Waypoint",Rect2(756,664,90,33),17,Style.IVORY)
	scale_text = Style.label(self,"",Rect2(550,657,180,28),14,Style.SILVER)
	Style.button(self,"Fit explored",Rect2(842,658,189,44),_fit).add_theme_font_size_override("font_size",18)
	Style.button(self,"Center on me",Rect2(1045,658,191,44),_center).add_theme_font_size_override("font_size",18)
	var compass := Control.new()
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.place(self,compass,Rect2(1140,114,94,94))
	compass.draw.connect(_compass.bind(compass))
	_fit()

func _fit() -> void:
	focus = bounds.get_center()
	zoom = fit_zoom
	_update_view()

func _center() -> void:
	focus = player_cell
	zoom = maxf(zoom,6.0)
	_update_view()

func _update_view() -> void:
	focus = focus.clamp(bounds.position,bounds.end)
	atlas.set_shader_parameter("focus",focus)
	atlas.set_shader_parameter("zoom",zoom)
	if pins:
		pins.queue_redraw()
	marker.position = AREA.size/2.0+(player_cell-focus)*zoom
	scale_text.text = "%d m" % _metres()
	queue_redraw()

func _pan(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var offset: Vector2 = event.position-AREA.size/2.0
			var before: Vector2 = focus+offset/zoom
			zoom = clampf(zoom*(1.22 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.22),fit_zoom,20.0)
			focus = before-offset/zoom
			_update_view()
	elif event is InputEventMouseMotion and dragging:
		focus -= event.relative/zoom
		_update_view()

func _metres() -> int:
	for distance in [100,50,25,10,5,2]:
		if distance*Minimap.SCALE*zoom<=158.0:
			return distance
	return 1

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0c151d"))
	draw_rect(AREA.grow(1),Color("837457"),false,1)
	if show_portal:
		draw_arc(Vector2(745,681),7,0,TAU,32,Color("66fff2"),2.5,true)
	var half := _metres()*Minimap.SCALE*zoom*0.5
	draw_line(Vector2(640-half,690),Vector2(640+half,690),GOLD,1.5)
	for side in [-1,1]:
		var x: float = 640+side*half
		draw_line(Vector2(x,684),Vector2(x,693),GOLD,1.5)
	draw_colored_polygon(PackedVector2Array([Vector2(53,671),Vector2(61,689),Vector2(53,686),Vector2(45,689)]),GOLD)

func _draw_objectives() -> void:
	for cell: Vector2 in objectives:
		var at := AREA.size/2.0+(cell-focus)*zoom
		var final: bool = objectives[cell]
		if not final:
			pins.draw_circle(at,9,Color("101722"))
			pins.draw_circle(at,7,Color("dbadff"),false,2,true)
			continue
		var hue := Color("ff9855")
		pins.draw_circle(at,16,Color("291515"))
		pins.draw_circle(at,15,hue,false,2,true)
		pins.draw_circle(at+Vector2.UP*2,9,hue,true,-1,true)
		pins.draw_rect(Rect2(at+Vector2(-6,2),Vector2(12,8)),hue)
		for side in [-1,1]:
			pins.draw_circle(at+Vector2(side*4,-2),2.6,Style.INK,true,-1,true)
			pins.draw_line(at+Vector2(side*2,6),at+Vector2(side*2,10),Style.INK,1.5)
		pins.draw_string(get_theme_default_font(),at+Vector2(-55,-23),"Final boss",HORIZONTAL_ALIGNMENT_CENTER,110,15,hue)

func _draw_marker() -> void:
	marker.draw_circle(Vector2.ZERO,16,Color("07141c99"))
	marker.draw_circle(Vector2.ZERO,15,GOLD,false,1.1,true)
	Minimap.draw_marker(marker)

func _compass(c: Control) -> void:
	var center := Vector2(47,52)
	c.draw_circle(center,33,Color("061019a6"))
	c.draw_circle(center,29,Color("917c51"),false,1,true)
	for i in 8:
		var axis := Vector2.UP.rotated(i*PI/4)
		var side := axis.orthogonal()*4
		var tip := center+axis*(35 if i%2==0 else 20)
		c.draw_colored_polygon(PackedVector2Array([center,center+side,tip]),GOLD if i==0 else Color("af9568"))
		c.draw_colored_polygon(PackedVector2Array([center,center-side,tip]),Color("776549"))
	c.draw_circle(center,3,Style.IVORY)
	c.draw_string(get_theme_default_font(),Vector2(36,14),"N",HORIZONTAL_ALIGNMENT_CENTER,22,14,GOLD)
