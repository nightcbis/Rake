extends SceneTree

const Court = preload("res://scripts/Court.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await process_frame

func click(button: Button) -> void:
	var move := InputEventMouseMotion.new()
	move.position = button.get_global_rect().get_center()
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = move.position
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await process_frame

func check_map_buttons(ui) -> void:
	var arena = ui.get_parent()
	var before: Array = arena.visited_maps.duplicate()
	var pages := {"spellbook":"Spells","talents":"Talents","inventory":"Bag"}
	for action in pages:
		var button: Button = ui.minimap.menu_buttons[action]
		check(root.get_visible_rect().encloses(button.get_global_rect()),"Off-screen "+action)
		await click(button)
		check(paused and arena.active_controller().hud.page==pages[action],"Wrong menu for "+action)
		await press(KEY_ESCAPE)
	await click(ui.minimap.zone_button)
	var zone = ui.panels.world_map
	check(paused and zone!=null,"Zone map button did not open map")
	if not zone:
		return
	zone._center()
	var zoom: float = zone.zoom
	await click(zone.get_node("BrowseWorld"))
	var world = ui.panels.portal_menu
	check(paused and world!=null and not zone.visible,"World map failed to open")
	if not world:
		return
	check(world.has_node("PlayerLocation") and world.court.map_id==ui.minimap.court.map_id,"Missing current region")
	for id in Court.NAMES.size():
		check(world.get_node("Map%02d"%id).disabled,"Remote travel allowed")
	check(arena.visited_maps==before,"Browsing unlocked a waypoint")
	await press(KEY_ESCAPE)
	check(paused and zone.visible and zone.zoom==zoom and not ui.panels.portal_menu,"Lost zone map view")
	await press(KEY_M)
	check(not paused and not ui.panels.world_map,"Failed to return to game")

func check_fullscreen(ui) -> void:
	var map = ui.minimap
	var before: PackedByteArray = map.snapshot()
	await press(KEY_M)
	var view = ui.panels.world_map
	if not view:
		check(false,"M did not open the map")
		return
	check(paused and not map.visible and view.size==Vector2(1280,720),"Map did not cover or pause the game")
	check(view.atlas.get_shader_parameter("fog")==map.fog and view.show_portal == map.portal_known,"Fog mismatch or exit spoiler")
	var focus: Vector2 = view.focus
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.position = view.panel.size/2
	view._pan(wheel)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(32,-18)
	view.dragging = true
	view._pan(drag)
	check(view.zoom>view.fit_zoom and focus!=view.focus,"Map did not zoom or pan")
	view._center()
	check(view.marker.position==view.panel.size/2,"Could not center on player")
	view._fit()
	check(view.focus==focus and before==map.explored,"Map controls changed exploration")
	await press(KEY_I)
	check(ui.panels.world_map==view and not ui.panels.inventory_panel.visible,"Opened inventory over map")
	await press(KEY_M)
	check(not ui.panels.world_map and not paused and map.visible,"M did not close the map and resume")
	await press(KEY_M)
	await press(KEY_ESCAPE)
	check(not ui.panels.world_map and not paused and not ui.panels.pause_panel.visible,"Escape opened a second menu")

func run() -> void:
	var scene := load("res://scenes/Main.tscn") as PackedScene
	var classes := ["Mage","Necromancer","Rogue","Warrior","Druid"]
	for id in Court.NAMES.size():
		var w = scene.instantiate()
		var court = w.get_node("Court")
		court.map_id = id
		court.map_seed = 57315+id
		root.add_child(w)
		current_scene = w
		var ui = w.get_node("GameUI")
		check(ui.minimap==null,"Map appeared on title screen")
		ui.choose(classes[id%classes.size()])
		await process_frame
		await process_frame
		var map = ui.minimap
		var hero = w.player
		var rect: Rect2 = map.get_global_rect()
		check(rect.position.x>=1040 and rect.position.y<30 and rect.end.x<=1280,"Wrong map position")
		var buttons := [map.menu_buttons.spellbook,map.menu_buttons.talents,map.menu_buttons.inventory,map.portal_button,map.zone_button]
		check(buttons.front().position.is_equal_approx(Vector2(-16,-9)),"Spells moved")
		check(buttons.back().position.is_equal_approx(Vector2(158,162)),"Zone map moved")
		var gap: float = buttons[0].position.distance_to(buttons[1].position)
		for i in buttons.size():
			var center: Vector2 = buttons[i].get_global_rect().get_center()
			check(center.distance_to(rect.get_center())>115,"Shortcut obscures the chart")
			if i>0:
				check(absf(buttons[i].position.distance_to(buttons[i-1].position)-gap)<0.01,"Uneven minimap spacing")
		for b in w.find_children("*","Button",true,false):
			if b.is_visible_in_tree() and b.get_parent()!=map:
				check(not rect.intersects(b.get_global_rect()),"Map covers "+b.text)
		check(map.zone_button.get_global_rect().has_point(rect.end),"Map button missed lower right corner")
		await check_map_buttons(ui)
		var start: Vector3 = hero.position
		var initial: int = map.explored.count(255)
		var start_cell: int = map._cell(start)
		check(initial>0 and map.explored[start_cell]==255,"Spawn missing on map")
		if id == Court.VILLAGE:
			check(map.portal_known and map.chart.get_shader_parameter("outdoors"),"Village portal or streets missing")
		else:
			check(map.explored[map._cell(court.exit_position)]==0,"Unvisited exit visible")
			check(not map.portal_known,"Locked waypoint visible on minimap")
			await check_fullscreen(ui)
			w.visit_waypoint()
			map._track()
		check(map.portal_known,"Discovered waypoint absent from minimap")
		var marker: Vector2 = map.chart.get_shader_parameter("portal_cell")
		var expected := Vector2(court.waypoint_position.x,court.waypoint_position.z)
		check((marker/map.SCALE+map.origin).is_equal_approx(expected),"Waypoint marker in wrong place")
		var previous: Vector2 = map.chart.get_shader_parameter("focus")
		Input.action_press("forward")
		for frame in 20:
			await physics_frame
		Input.action_release("forward")
		await process_frame
		check(map.chart.get_shader_parameter("focus").y<previous.y and map.explored.count(255)>initial,"Walking did not scroll and reveal")
		hero.hero_model.rotation.y = -PI/2
		map._track()
		check(is_equal_approx(map.arrow.rotation,PI/2),"East-facing player marker")
		await check_fullscreen(ui)
		if id == Court.VILLAGE:
			var house: Rect2 = court.map_pillars[0]
			var center := Vector3(house.get_center().x,0,house.get_center().y)
			check(map.terrain[map._cell(center)]==0,"Cottage marked as walkable")
			check(hero.test_move(Transform3D(Basis.IDENTITY,center+Vector3.BACK*3.2),Vector3.FORWARD*2),"Cottage lacks collision")
			root.remove_child(w)
			w.free()
			continue
		if id==Court.OUTDOOR:
			check(map.chart.get_shader_parameter("outdoors") and not court.crop_plots.is_empty(),"Missing outdoor landmarks")
			var tree := Vector3.ZERO
			for footprint: Rect2 in court.map_pillars:
				if footprint.size.x<1.0:
					tree = Vector3(footprint.get_center().x,0,footprint.get_center().y)
					break
			check(tree!=Vector3.ZERO and map.terrain[map._cell(tree)]==0,"Tree marked as floor")
			check(hero.test_move(Transform3D(Basis.IDENTITY,tree+Vector3.RIGHT*1.6),Vector3.LEFT*1.6),"Tree lacks collision")
		elif id==Court.CASTLE:
			var entry := Court.Castle.position_of(0)
			for side in [-1,1]:
				var door: Vector3 = entry+Vector3.RIGHT*side*12
				check(map.terrain[map._cell(door)]==255,"Castle side door missing")
				check(map.terrain[map._cell(door+Vector3.BACK*5)]==0,"Castle wall marked as floor")
				check(not hero.test_move(Transform3D(Basis.IDENTITY,entry+Vector3.UP*0.05),Vector3.RIGHT*side*24),"Castle doorway obstructed")
		if court.dungeon:
			var outer: Vector3 = court.dungeon.treasures[0]
			check(court.gates.is_empty() and map.explored[map._cell(outer)]==0,"Early discovery")
			hero.position = outer
			map._track()
			check(map.explored[map._cell(outer)]==255 and map.explored[start_cell]==255,"Forgot previous areas")
		if not court.dungeon:
			# A closed seal stops discovery. Opening it should update sight even at rest.
			var gate: Vector3 = court.gates[0].position
			hero.position = gate+Vector3.BACK*2
			var beyond: int = map._cell(gate+Vector3.FORWARD)
			map._track()
			check(map.explored[beyond]==0,"Discovered through closed gate")
			w.cleared = 1
			court.gates[0].queue_free()
			map._track()
			check(map.explored[beyond]==255,"Newly opened gate stayed hidden")
		map.restore(PackedByteArray())
		check(map.explored[start_cell]==0 and map.explored[map._cell(hero.position)]==255,"Legacy save fallback")
		print("Checked ",court.NAMES[id]," • ",ui.chosen_class)
		root.remove_child(w)
		w.free()
		await process_frame
	if not failed:
		print("PASS: minimap, M toggle, pause, pan, zoom, movement, fog, rocks, trees, gates and legacy saves")
	quit(1 if failed else 0)
