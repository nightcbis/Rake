extends "res://tests/minimap.gd"

const Save = preload("res://scripts/RunSave.gd")

func run() -> void:
	Save.legacy_slot = "user://test-zones-%s.save" % Time.get_ticks_usec()
	var w = load("res://scenes/Main.tscn").instantiate()
	var court = w.get_node("Court")
	court.map_id = Court.OUTDOOR
	court.map_seed = 57320
	root.add_child(w)
	current_scene = w
	var ui = w.get_node("GameUI")
	ui.choose("Mage")
	await physics_frame
	await process_frame
	var road = court.travel_portals.filter(func(r): return r.id==Court.VILLAGE).front()
	var camera := root.get_camera_3d()
	var eye: Vector3 = road.node.global_position+Vector3(-10,5,0)
	camera.position = eye
	camera.look_at(eye+Vector3.LEFT)
	court._discover_visible_roads(camera)
	check(Court.VILLAGE not in court.known_roads,"Offscreen road discovered")
	camera.look_at(road.node.global_position)
	court._discover_visible_roads(camera)
	check(Court.VILLAGE in court.known_roads and w.player.position.distance_to(road.position)>50,"Distant visible road missed")
	ui.panels.open_zone_map()
	var view = ui.panels.world_map
	check(view.roads.values().has(Court.NAMES[Court.VILLAGE]) and not ui.minimap.portal_known,"Road and waypoint discovery mixed")
	await press(KEY_M)
	w.visit_waypoint()
	w.player.position = road.position+Vector3.LEFT*5
	var explored_cell: int = ui.minimap._cell(w.player.position)
	ui.minimap.snapshot()
	court.dungeon.chests[0].hide()
	var item := Save.Inventory.Catalog.random_item(1,8)
	w.population.drop_gear(road.position,item)
	w.population.enemies[1].hp = 1
	w.population.hurt(w.population.enemies[0],9999)
	w.enter_connected_portal(Court.VILLAGE)
	await scene_changed
	w = current_scene
	ui = w.get_node("GameUI")
	w.player.gold = 837
	var zone: Dictionary = w.zones[Court.OUTDOOR]
	check(zone.enemies.size()==19 and not zone.gold_drops.is_empty(),"Left before delayed drops settled")
	check(Save.write_run(ui)==OK,"Save with inactive field failed")
	# Simulate a fresh process where the generated drop is not in the item catalog.
	Save.Inventory.Catalog.ITEMS.erase(item)
	set_meta("rake_resume",Save.saved_runs().Mage)
	reload_current_scene()
	await scene_changed
	w = current_scene
	w.enter_portal(Court.OUTDOOR)
	await scene_changed
	w = current_scene
	ui = w.get_node("GameUI")
	court = w.get_node("Court")
	check(court.map_seed==57320 and w.player.gold==837,"Wrong layout or stale hero")
	check(w.population.enemies.size()==19 and w.population.enemies[0].hp==1,"Lost damage or kills")
	check(not court.dungeon.chests[0].visible and w.population.gold_drops.size()==zone.gold_drops.size(),"Chest or loot reset")
	check(w.population.gear_drops[0].item==item and Save.Inventory.Catalog.ITEMS.has(item),"Lost generated gear")
	check(ui.minimap.explored[explored_cell]!=0 and Court.VILLAGE in court.known_roads,"Lost fog or discovered road")
	check(w.zones.size()==1 and w.zones.has(Court.VILLAGE),"Duplicated active map")
	ui.panels.open_zone_map()
	view = ui.panels.world_map
	await process_frame
	await click(view.get_node("ResetZone"))
	check(view.reset_prompt!=null,"Missing confirmation")
	await press(KEY_ESCAPE)
	check(paused and not view.reset_prompt and court.map_seed==57320,"Cancel reset changed the zone")
	await click(view.get_node("ResetZone"))
	await click(view.reset_prompt.find_child("ConfirmReset",true,false))
	w = current_scene
	court = w.get_node("Court")
	ui = w.get_node("GameUI")
	check(not paused and court.map_seed!=57320 and court.map_id==Court.OUTDOOR,"Reset did not rebuild this zone")
	check(w.population.enemies.size()==20 and court.dungeon.chests[0].visible and w.population.gold_drops.is_empty(),"Reset kept encounter")
	check(ui.minimap.explored[explored_cell]==0 and Court.VILLAGE not in court.known_roads,"Reset kept old exploration")
	check(w.player.gold==837 and ui.minimap.portal_known and w.zones.has(Court.VILLAGE),"Reset lost character, waypoint or village")
	check(Save.write_run(ui)==OK,"Could not save reset")
	w.unlock_all_maps()
	var seeds := {Court.OUTDOOR:court.map_seed}
	for id in [0,1,2,3,4,Court.CASTLE,Court.VILLAGE]:
		w.enter_portal(id)
		await scene_changed
		w = current_scene
		seeds[id] = w.get_node("Court").map_seed
	check(w.zones.size()==Court.COMBAT_COUNT,"Missing inactive zones")
	check(Save.write_run(w.get_node("GameUI"))==OK,"Full world save failed")
	set_meta("rake_resume",Save.saved_runs().Mage)
	reload_current_scene()
	await scene_changed
	for id in [Court.CASTLE,4,3,2,1,0,Court.OUTDOOR]:
		current_scene.enter_portal(id)
		await scene_changed
		check(current_scene.get_node("Court").map_seed==seeds[id],"Zone regenerated after full world load")
		check(current_scene.zones.size()==Court.COMBAT_COUNT and not current_scene.zones.has(id),"Recursive zone cache")
	w = current_scene
	ui = w.get_node("GameUI")
	ui.panels.open_zone_map()
	await click(ui.panels.world_map.get_node("BrowseWorld"))
	var world = ui.panels.portal_menu
	await click(world.get_node("ResetAllMaps"))
	check(world.reset_prompt!=null,"Missing all-map confirmation")
	await press(KEY_ESCAPE)
	check(paused and not world.reset_prompt and w.zones.size()==Court.COMBAT_COUNT,"Cancel reset changed maps")
	await click(world.get_node("ResetAllMaps"))
	await click(world.reset_prompt.find_child("ConfirmResetAll",true,false))
	w = current_scene
	check(not paused and w.zones.is_empty() and w.get_node("Court").map_seed!=seeds[Court.OUTDOOR],"All-map reset kept maps")
	check(w.player.gold==837 and w.visited_maps.size()==Court.NAMES.size(),"All-map reset lost gold or waypoints")
	w.enter_portal(Court.CASTLE)
	await scene_changed
	check(current_scene.get_node("Court").map_seed!=seeds[Court.CASTLE],"Reset reused inactive map")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for("Mage")))
	if not failed:
		print("PASS: screen discovery, zone map, delayed drops, persistent encounters, save/load, cancel and confirm reset")
	quit(1 if failed else 0)
