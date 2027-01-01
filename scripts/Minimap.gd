extends Control

# North is world -Z, the same direction as the play camera. One mask texel
# covers half a metre. The map scrolls under the player without rotating.
const SCALE := 2
const SIGHT := 11 * SCALE
const DIAMETER := 196
const CENTER := Vector2(98,98)
const GOLD := Color("efd293")
const INK := Color("08131b")
const MapButton = preload("res://scripts/TownPortalButton.gd")
var portal_button: MapButton
var zone_button: MapButton
var menu_buttons: Dictionary[String,MapButton] = {}
@onready var arena = get_parent().get_parent()
@onready var court = arena.get_node("Court")
@onready var hero = arena.player
var origin: Vector2
var dimensions: Vector2i
var terrain: PackedByteArray
var closed_doors := {}
var explored := PackedByteArray()
var rays: Array[PackedInt32Array] = []
var fog: ImageTexture
var chart := ShaderMaterial.new()
var arrow := Node2D.new()
var boss_arrow := Node2D.new()
var last_cell := -1
var last_seal := -1
var portal_known := false

func _ready() -> void:
	name = "Minimap"
	get_parent().bindings_changed.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -32-DIAMETER
	offset_right = -32
	offset_top = 17
	offset_bottom = 17+DIAMETER
	chart.shader = preload("res://scripts/Minimap.gdshader")
	_bake_floor()
	court.waypoint_changed.connect(_show_waypoint)
	_show_waypoint(court.waypoint_active)
	_build_rays()
	explored.resize(terrain.size())
	fog = ImageTexture.create_from_image(_mask())
	chart.set_shader_parameter("fog",fog)
	chart.set_shader_parameter("grain",court.surface.get_shader_parameter("grain"))
	chart.set_shader_parameter("tint",Color(court.LIGHT[court.map_id]))
	var face := ColorRect.new()
	face.name = "Chart"
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.material = chart
	face.size = size
	add_child(face)
	add_child(boss_arrow)
	boss_arrow.hide()
	boss_arrow.draw.connect(_draw_boss_arrow)
	add_child(arrow)
	arrow.position = CENTER
	arrow.draw.connect(_draw_arrow)
	# Divide the lower-left semicircle between the two fixed shortcuts.
	var start := Vector2(-16,-9)
	var end := Vector2(158,162)
	var midpoint := (start+end)*0.5
	var actions := ["spellbook","talents","inventory","town_portal","world_map"]
	for i in actions.size():
		var action: String = actions[i]
		var button := MapButton.new(get_parent(),action)
		button.position = midpoint+(start-midpoint).rotated(-PI*i/(actions.size()-1))
		add_child(button)
		match action:
			"town_portal": portal_button = button
			"world_map": zone_button = button
			_: menu_buttons[action] = button
	if arena.resume.is_empty():
		_track()

func _bake_floor() -> void:
	var banks: PackedVector2Array = court.map_banks
	if court.map_id==court.CASTLE:
		var footprint: Rect2 = court.castle_floor.front()
		for rect: Rect2 in court.castle_floor:
			footprint = footprint.merge(rect)
		origin = footprint.position-Vector2.ONE*2
		dimensions = Vector2i(footprint.size+Vector2.ONE*4)*SCALE
	elif court.dungeon:
		var bounds: Rect2i = court.dungeon.bounds.grow(1)
		origin = Vector2(bounds.position)
		dimensions = bounds.size*SCALE
	else:
		var left := INF
		var right := -INF
		for limits in banks:
			left = minf(left,limits.x)
			right = maxf(right,limits.y)
		# Leave a solid border so every sight line stops before leaving the mask.
		origin = Vector2(floorf(left)-1,-court.START_DEPTH-banks.size())
		dimensions = Vector2i(int(ceilf(right)+1-origin.x),banks.size()+1)*SCALE
	var floor_map := Image.create_empty(dimensions.x,dimensions.y,false,Image.FORMAT_R8)
	for y in range(SCALE,banks.size()*SCALE):
		var depth := banks.size()-((y+0.5)/SCALE)
		var row := floori(depth)
		var edge := banks[row].lerp(banks[row+1],depth-row)
		var x := roundi((edge.x-origin.x)*SCALE)
		var end := roundi((edge.y-origin.x)*SCALE)
		floor_map.fill_rect(Rect2i(x,y,end-x,1),Color.WHITE)
	if court.dungeon:
		for cell: Vector2i in court.dungeon.floor_cells:
			floor_map.fill_rect(Rect2i((cell-Vector2i(origin))*SCALE,Vector2i.ONE*SCALE),Color.WHITE)
	for rect: Rect2 in court.castle_floor:
		floor_map.fill_rect(Rect2i(Vector2i(rect.position-origin)*SCALE,Vector2i(rect.size)*SCALE),Color.WHITE)
	for pillar: Rect2 in court.map_pillars:
		var corner := Vector2i(((pillar.position-origin)*SCALE).round())
		floor_map.fill_rect(Rect2i(corner,Vector2i((pillar.size*SCALE).round())),Color.BLACK)
	terrain = floor_map.get_data()
	if court.map_id in [court.OUTDOOR, court.VILLAGE]:
		_bake_outdoors()
	chart.set_shader_parameter("floor_plan",ImageTexture.create_from_image(floor_map))

func _bake_outdoors() -> void:
	# A second ink layer distinguishes crops and the road. It never grants sight.
	var features := Image.create_empty(dimensions.x,dimensions.y,false,Image.FORMAT_RG8)
	for plot: Rect2 in court.crop_plots:
		var corner := Vector2i(((plot.position-origin)*SCALE).round())
		features.fill_rect(Rect2i(corner,Vector2i((plot.size*SCALE).round())),Color(0.5,0,0))
	for y in range(SCALE,dimensions.y-SCALE):
		var depth := -origin.y-(y+0.5)/SCALE
		if court.map_id == court.VILLAGE:
			for x in range(SCALE, dimensions.x-SCALE):
				var tile := Vector3(origin.x+(x+0.5)/SCALE,0,-depth)
				if court.Village.is_paved(tile):
					features.set_pixel(x,y,Color(1,0,0))
			continue
		var road: float = court._at(depth).x
		var left := roundi((road-origin.x-1.25)*SCALE)
		features.fill_rect(Rect2i(left,y,roundi(2.5*SCALE),1),Color(1,0,0))
		var stream := roundi((court.river_x(-depth)-origin.x-2.5)*SCALE)
		features.fill_rect(Rect2i(stream,y,5*SCALE,1),Color(0,1,0))
	chart.set_shader_parameter("outdoors",true)
	chart.set_shader_parameter("features",ImageTexture.create_from_image(features))

func _build_rays() -> void:
	# Cache the offsets, then only walk them when the player enters a new cell.
	for side in 4:
		for i in range(-SIGHT,SIGHT):
			var dir := Vector2(SIGHT,i).rotated(side*PI/2.0)/SIGHT
			var ray := PackedInt32Array()
			for step in range(1,SIGHT+1):
				var v := Vector2i((dir*step).round())
				if v.length_squared()>SIGHT*SIGHT:
					break
				ray.append(v.y*dimensions.x+v.x)
			rays.append(ray)

func _cell(at: Vector3) -> int:
	var p := Vector2i(((Vector2(at.x,at.z)-origin)*SCALE).floor())
	if p.x<0 or p.x>=dimensions.x or p.y<0 or p.y>=dimensions.y:
		return -1
	return p.y*dimensions.x+p.x

func _mask() -> Image:
	return Image.create_from_data(dimensions.x,dimensions.y,false,Image.FORMAT_R8,explored)

func snapshot() -> PackedByteArray:
	# Esc can arrive between movement and the next rendered frame.
	_track()
	return explored.duplicate()

func restore(saved) -> void:
	# Older runs have no exploration data. Start those at the saved position.
	if saved is PackedByteArray and saved.size()==terrain.size():
		explored = saved.duplicate()
	else:
		explored.fill(0)
	fog.update(_mask())
	last_cell = -1
	_track()

func _reveal(cell: int) -> void:
	var barrier := 0
	if court.map_id==court.CASTLE:
		if last_seal!=arena.cleared:
			closed_doors.clear()
			for i in range(arena.cleared,court.gates.size()):
				var door: Node3D = court.gates[i]
				for x in range(-3*SCALE,3*SCALE):
					for z in [-0.25,0.25]:
						closed_doors[_cell(door.to_global(Vector3((x+0.5)/SCALE,0,z)))] = true
	elif arena.cleared<court.gates.size():
		var gate: Vector3 = court.gates[arena.cleared].position
		barrier = floori((gate.z-origin.y)*SCALE)*dimensions.x
	var changed := explored[cell]==0
	explored[cell] = 255
	for ray in rays:
		for offset in ray:
			var id := cell+offset
			if id<barrier or id>=terrain.size() or terrain[id]==0 or closed_doors.has(id):
				break
			if explored[id]==0:
				explored[id] = 255
				changed = true
	if changed:
		fog.update(_mask())

func _show_waypoint(active: bool) -> void:
	portal_known = active
	chart.set_shader_parameter("portal_known",active)
	if active:
		var portal: Vector3 = court.waypoint_position
		chart.set_shader_parameter("portal_cell",(Vector2(portal.x,portal.z)-origin)*SCALE)

func _track() -> void:
	var at: Vector3 = hero.position
	var cell := _cell(at)
	if cell>=0 and (cell!=last_cell or last_seal!=arena.cleared):
		_reveal(cell)
		last_cell = cell
		last_seal = arena.cleared
	var focus := (Vector2(at.x,at.z)-origin)*SCALE
	chart.set_shader_parameter("focus",focus)
	var forward: Vector3 = -hero.hero_model.global_basis.z
	arrow.rotation = Vector2(forward.x,forward.z).angle()+PI/2.0
	_track_boss(at)

func _track_boss(at: Vector3) -> void:
	if court.dungeon and arena.cleared>=court.dungeon.REQUIRED and not court.dungeon.boss_defeated:
		for unit in arena.population.enemies:
			if unit.seal==court.SEALS and unit.hp>0:
				var offset: Vector3 = unit.body.position-at
				var direction := Vector2(offset.x,offset.z).normalized()
				boss_arrow.visible = not direction.is_zero_approx()
				boss_arrow.position = CENTER+direction*70
				boss_arrow.rotation = direction.angle()+PI/2
				return
	boss_arrow.hide()

func _draw_boss_arrow() -> void:
	var shape := PackedVector2Array([Vector2(0,-11),Vector2(10,8),Vector2(0,4),Vector2(-10,8)])
	boss_arrow.draw_colored_polygon(shape,Color("ff6436"))
	shape.append(shape[0])
	boss_arrow.draw_polyline(shape,INK,4,true)
	boss_arrow.draw_polyline(shape,Color("ffdf97"),1.4,true)

func _process(_delta: float) -> void:
	visible = not get_tree().paused and not arena.won and arena.life>0
	if visible:
		_track()

func _draw() -> void:
	draw_circle(CENTER,97,Color("060d14dc"))
	draw_circle(CENTER,95,Color("bb9c65"),false,1.5,true)
	draw_circle(CENTER,85,Color("806f50"),false,1.2,true)
	for i in 48:
		if i==0 or i==24:
			continue
		var axis := Vector2.UP.rotated(i*TAU/48.0)
		var major := i%12==0
		draw_line(CENTER+axis*(86 if major else 89),CENTER+axis*93,GOLD if major else Color("95876c"),2 if major else 1,true)
	draw_circle(CENTER+Vector2.UP*89,9,INK)
	draw_string(get_theme_default_font(),Vector2(87,14),"N",HORIZONTAL_ALIGNMENT_CENTER,22,12,GOLD)


func _draw_arrow() -> void:
	draw_marker(arrow)

static func draw_marker(marker: Node2D) -> void:
	var shape := PackedVector2Array([Vector2(0,-10),Vector2(7,7),Vector2(0,4),Vector2(-7,7)])
	marker.draw_circle(Vector2.ZERO,11,Color("07141c94"))
	marker.draw_colored_polygon(shape,Color("ffdb78"))
	marker.draw_colored_polygon(PackedVector2Array([shape[0],shape[2],shape[3]]),Color("fff3be"))
	shape.append(shape[0])
	marker.draw_polyline(shape,Color("2a1c0c"),1.6,true)
