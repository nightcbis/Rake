extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Save = preload("res://scripts/RunSave.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed = true

func click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = point
		root.push_input(event,true)
		await process_frame
	await process_frame

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func _first_visit() -> void:
	var w = Main.instantiate()
	root.add_child(w)
	current_scene = w
	w.get_node("GameUI").choose("Mage")
	await physics_frame
	var town = w.get_node("Court")
	for road in town.travel_portals:
		if road.id == Court.OUTDOOR:
			check(road.position.x < -14,"West road missing from west fence")
		else:
			check(road.position.z < -15,"North road missing from north fence")
		w.player.position = road.position+Vector3.BACK*1.6
		w.get_node("GameUI/Crosshair")._follow()
		var pt := root.get_camera_3d().unproject_position(road.node.global_position)
		check(town.connected_portal_at(pt,w.player.position)==road.id,"Town portal hit test failed")
		if road.id==Court.OUTDOOR:
			await click(pt)
			break
	w = current_scene
	var court = w.get_node("Court")
	check(court.map_id==Court.OUTDOOR and w.visited_maps==[Court.VILLAGE],"Physical travel unlocked a map")
	w.get_node("GameUI/Crosshair")._follow()
	check(w.player.position.x > 60 and w.player.position.distance_to(court.arrival_position(Court.VILLAGE))<0.2,"Westbound arrival missed the eastern road")
	check(not court.waypoint_active,"Undiscovered waypoint already lit")
	w.player.position = court.waypoint_position+Vector3.BACK*2
	await physics_frame
	await physics_frame
	check(court.waypoint_active and Court.OUTDOOR in w.visited_maps,"Approach did not unlock waypoint")
	check(not paused,"Approach opened the map")
	w.get_node("GameUI/Crosshair")._follow()
	await process_frame
	var hint: Label = w.get_node("GameUI").panels.waypoint_hint
	check(hint.visible and hint.text=="Open world map" and hint.has_theme_stylebox_override("normal"),"Missing framed waypoint prompt")
	await click(hint.get_global_rect().get_center())
	check(paused,"Click did not open the discovered waypoint")
	await key(KEY_ESCAPE)
	for enemy in w.population.enemies.duplicate():
		if enemy.seal in [0,2,4]:
			w.population.hurt(enemy,9999)
	w.population.hurt(w.population.enemies.back(),9999)
	await w.population.wait_for_drops()
	w.enter_connected_portal(1)
	await scene_changed
	check(current_scene.maps_cleared==1 and current_scene.get_node("Court").map_id==1,"Lost credit between combat maps")
	var next = current_scene
	root.remove_child(next)
	next.free()

func run() -> void:
	await _first_visit()
	for id in Court.COMBAT_COUNT:
		var who: String = Save.CLASSES.keys()[id % Save.CLASSES.size()]
		var w = Main.instantiate()
		root.add_child(w)
		current_scene = w
		var ui = w.get_node("GameUI")
		ui.choose(who)
		var panels = ui.panels
		w.last_map = 0 # The first selection deliberately revisits the map just cleared.
		w.maps_cleared = 2
		w.population._award_xp(249)
		w.life = 72
		var town = w.get_node("Court")
		check(w.waypoint_destinations().is_empty(),"Fresh character has unlocked destinations")
		check(town.connected_maps()==[4,5],"Wrong roads from town")
		w.player.position = town.waypoint_position+Vector3.BACK*2
		await physics_frame
		await physics_frame
		var camera := root.get_camera_3d()
		var point := camera.unproject_position(town.portal.global_position)
		await click(point)
		check(paused and panels.portal_menu!=null,"Town waypoint failed to open")
		if not panels.portal_menu:
			break
		panels.portal_menu._show_hover(id)
		check(panels.portal_menu.hover_detail.text.contains("Locked"),"Locked marker says travel")
		check(panels.portal_menu.get_node("Map%02d"%id).disabled,"Locked map selectable")
		await key(KEY_ESCAPE)
		w.unlock_all_maps()
		if who == "Mage":
			w.mage.prepare("Q")
			w.mage.prepare("Q")
			await click(point)
			check(paused and panels.portal_menu != null and w.mage.chain=="QQ","Portal click consumed the prepared spell or failed to open")
			await key(KEY_I)
			check(not panels.inventory_panel.visible,"Inventory opened behind the map picker")
			await key(KEY_ESCAPE)
			check(not paused and panels.portal_menu==null and not w.won,"Escape should return to the village")
		await click(point)
		if not paused or not panels.portal_menu:
			check(false,who+" could not open the village portal")
			break
		var rows = panels.portal_menu.find_children("Map??","Button",true,false)
		check(rows.size()==Court.NAMES.size() and panels.portal_menu.escape_button.visible,"Expected all destinations and Cancel")
		for i in Court.COMBAT_COUNT:
			check(rows[i].text==Court.NAMES[i] and rows[i].is_visible_in_tree(),"Wrong destination at row "+str(i))
			check(root.get_visible_rect().encloses(rows[i].get_global_rect()),"Destination outside the viewport")
		if id == 0:
			await click(panels.portal_menu.escape_button.get_global_rect().get_center())
			check(not paused and panels.portal_menu==null and not w.won,"Cancel should return to the village")
			await click(point)
			rows = panels.portal_menu.find_children("Map??","Button",true,false)
		await click(rows[id].get_global_rect().get_center())
		await process_frame
		w = current_scene
		check(not paused and w.get_node("Court").map_id==id,"Did not enter "+Court.NAMES[id])
		check(w.get_node("GameUI").chosen_class==who and w.life==72 and w.maps_cleared==2,"Travel changed hero or awarded a clear")
		check(w.population.level==3 and w.population.xp==9 and w.population.enemies.size()==(20 if id<=Court.OUTDOOR else 21),"Lost progress or missing encounter")
		if who == "Mage":
			check(w.mage.prepared_spell=="Fireball","Travel lost the prepared spell")
		var court = w.get_node("Court")
		for enemy in w.population.enemies:
			check(court.mob_spawn_clear(enemy.home),"Mob spawned in a portal zone on "+Court.NAMES[id])
		check(court.travel_portals.size()==court.connected_maps().size(),"Missing road in "+Court.NAMES[id])
		for portal in court.travel_portals:
			var spot: Vector3 = portal.position
			var arrival: Vector3 = court.arrival_position(portal.id)
			check(court.walkable(arrival) and arrival.distance_to(spot)<2,"Unsafe arrival")
			var delta: Vector2 = Court.MAP_POINTS[portal.id]-Court.MAP_POINTS[id]
			var edge: Rect2 = court._travel_bounds()
			var offset := Vector2(spot.x,spot.z)-edge.get_center()
			var axis := 0 if absf(delta.x)>=absf(delta.y) else 1
			var normal := Vector3.LEFT*signf(delta.x) if axis==0 else Vector3.BACK
			check(portal.node.global_basis.z.is_equal_approx(normal),"Wrong portal rotation in "+Court.NAMES[id])
			check(offset[axis]*signf(delta[axis]) >= edge.size[axis]*0.5-5,"Wrong edge in "+Court.NAMES[id])
			w.player.position = spot+spot.direction_to(court.spawn_points[0])*1.5
			w.get_node("GameUI/Crosshair")._follow()
			var pointer := root.get_camera_3d().unproject_position(portal.node.global_position)
			check(court.walkable(spot) and court.connected_portal_at(pointer,w.player.position)==portal.id,"Blocked portal")
			check(court.connected_portal_hover(pointer,spot+Vector3.BACK*10)==Court.NAMES[portal.id],"Missing distant hover")
			check(court.connected_portal_at(pointer,spot+Vector3.BACK*10)==-1,"Distant portal allowed travel")
		w.player.position = court.spawn_points[0]
		w.get_node("GameUI/Crosshair")._follow()
		var waypoint_center := root.get_camera_3d().unproject_position(court.portal.global_position)
		await click(waypoint_center)
		var menu = w.get_node("GameUI").panels.portal_menu
		check(menu!=null and w.waypoint_destinations().size()==Court.COMBAT_COUNT,"Missing unlocked waypoint")
		if not menu:
			break
		check(menu.get_node("Map%02d"%id).disabled,"Current destination enabled")
		await click(menu.get_node("Map07").get_global_rect().get_center())
		w = current_scene
		check(w.get_node("Court").map_id==Court.VILLAGE and w.maps_cleared==2,"Failed town return or false credit")
		root.remove_child(w)
		w.free()
	if not failed:
		print("PASS: village portal clicks, cancellation, all destinations, replay and hero carryover")
	quit(1 if failed else 0)
