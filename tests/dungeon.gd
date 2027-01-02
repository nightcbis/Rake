extends SceneTree

const Court = preload("res://scripts/Court.gd")
const Save = preload("res://scripts/RunSave.gd")
const FixedLoot = preload("res://tests/FixedLoot.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const MOVE := ["left", "right", "forward", "back"]

func _initialize() -> void:
	run.call_deferred()

func _stop_moving() -> void:
	for action in MOVE:
		Input.action_release(action)

func _fireball(camera: Camera3D, target: Vector3) -> void:
	for i in 2:
		for down in [true,false]:
			var q := InputEventKey.new()
			q.keycode = KEY_Q
			q.pressed = down
			Input.parse_input_event(q)
			await process_frame
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = camera.unproject_position(target)
		root.push_input(click, true)
		await process_frame
	# Allow flight and splash damage before deciding whether to cast again.
	for i in 36:
		await physics_frame

func _press_key(code: Key) -> void:
	for down in [true,false]:
		var press := InputEventKey.new()
		press.keycode = code
		press.pressed = down
		root.push_input(press,true)
		await process_frame

func _rogue_volley(rogue, camera: Camera3D, target: Vector3) -> void:
	var move := InputEventMouseMotion.new()
	move.position = camera.unproject_position(target+Vector3.UP)
	root.push_input(move,true)
	# Account for surviving sentries that catch up during a guardian fight.
	if rogue.battle.unlocked("E") and rogue.cooldowns.E<=0 and not rogue.battle.nearby(rogue.hero.position,2.9).is_empty():
		await _press_key(KEY_E)
	if rogue.battle.unlocked("Q") and rogue.cooldowns.Q<=0:
		await _press_key(KEY_Q)
	for down in [true,false]:
		var knife := InputEventMouseButton.new()
		knife.button_index = MOUSE_BUTTON_RIGHT if rogue.battle.unlocked("M2") else MOUSE_BUTTON_LEFT
		knife.pressed = down
		knife.position = move.position
		root.push_input(knife,true)
		await process_frame
	for i in 33:
		await physics_frame

func _basic_attack(warrior, camera: Camera3D, target: Vector3) -> void:
	var point := camera.unproject_position(target+Vector3.UP)
	for down in [true,false]:
		var hit := InputEventMouseButton.new()
		hit.button_index = MOUSE_BUTTON_LEFT
		hit.position = point
		hit.pressed = down
		root.push_input(hit,true)
		await process_frame
	if warrior and warrior.battle.unlocked("Q") and warrior.rage>=20 and warrior.cooldowns.Q<=0:
		await _press_key(KEY_Q)
	for i in 27:
		await physics_frame

func _field_routes(court) -> Array:
	var plan = court.dungeon
	var grid := AStarGrid2D.new()
	grid.region = plan.bounds
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for point in plan.floor_cells:
		if not court.walkable(plan._world(point)):
			grid.set_point_solid(point)
	var routes := []
	for site in plan.guardians+plan.treasures+plan.residents+[plan.boss_site]:
		var goal := Vector2i(site.x,site.z)
		var route := grid.get_id_path(Vector2i.ZERO,goal)
		assert(not route.is_empty())
		route.append_array(grid.get_id_path(goal,Vector2i(plan.boss_site.x,plan.boss_site.z)))
		routes.append(route)
	return routes


func _open_dungeon(game, court, who: String) -> void:
	var plan = court.dungeon
	var hero = game.player
	var battle = game.population
	assert(court.gates.is_empty() and not game.portal_open())
	var guardians := {}
	for enemy in battle.enemies:
		enemy.delay = 9999
		if enemy.seal>=0:
			guardians[enemy.seal] = enemy
	assert(guardians.size()==5)
	# Sweep the actual character capsule all the way through all three routes
	# while the guardians are still alive, including the final chamber.
	for route in (_field_routes(court) if court.map_id==Court.OUTDOOR else plan.routes):
		hero.position = Vector3.UP*0.05
		for point in route:
			var target: Vector3 = plan._world(point)+Vector3.UP*0.05
			var collision = hero.move_and_collide(target-hero.position)
			assert(not collision and hero.position.distance_to(target)<0.02)
		assert(hero.position.distance_to(plan.boss_site)<0.1)
		assert(not hero.move_and_collide(court.exit_position-plan.boss_site))
		assert(not game.portal_open())
	hero.position = Vector3.ZERO
	# A 5% ring improves the first guardian drop and both chest pieces.
	var ring := "loot_0_1_5_0_12"
	assert(Catalog.ensure_generated(ring))
	hero.bag.slots[2] = ring
	assert(hero.bag.toggle(ring,-1,2,who) and hero.bag.magic_find()==5)
	battle.loot_table = FixedLoot.new([10, 100,5,1, 50,6, 100,6, 11,100, 100,5,10, 100,5,2])
	for id in [4,2,1]:
		battle.hurt(guardians[id],9999)
		assert(not game.portal_open())
		assert(battle.enemies.filter(func(e): return e.seal==5).size()==int(game.cleared>=3))
	assert(game.cleared==3)
	var final = battle.enemies.back()
	battle.hurt(final,1)
	var hp: float = final.hp
	hero.position = plan.treasures[0]
	battle.advance(0.01)
	assert(not plan.chests[0].visible and battle.gold_drops.back().amount==8 and battle.gear_drops.size()==2)
	assert(Catalog.tier(battle.gear_drops[0].item)==2 and Catalog.tier(battle.gear_drops[1].item)==3)
	assert(battle.loot_table.rolls.is_empty())
	hero.position = Vector3.ZERO
	await battle.wait_for_drops()
	assert(battle.gear_drops.size()==3 and Catalog.tier(battle.gear_drops.back().item)==4)
	var saved := Save.capture(game.get_node("GameUI"))
	assert(not Save._validated_run(saved).is_empty())
	set_meta("rake_resume",saved)
	reload_current_scene()
	await scene_changed
	game = current_scene
	court = game.get_node("Court")
	battle = game.population
	final = battle.enemies.back()
	assert(not court.dungeon.chests[0].visible and court.dungeon.chests[1].visible)
	assert(final.seal==5 and final.hp==hp and game.cleared==3 and not game.portal_open())
	assert(battle.enemies.filter(func(e): return e.seal in [0,3]).size()==2)
	assert(battle.gear_drops.size()==3 and game.player.bag.magic_find()==5)
	battle.loot_table = FixedLoot.new([100, 100,6, 100,6, 100,6, 100,5,2])
	battle.hurt(final,9999)
	await battle.wait_for_drops()
	assert(battle.gear_drops.size()==4 and Catalog.tier(battle.gear_drops.back().item)==3)
	assert(game.portal_open() and court.portal.visible)
	assert(game.maps_cleared==1 and game.result.text=="MAP COMPLETED")
	game.player.position = court.waypoint_position
	await physics_frame
	assert(not game.won)
	game.visit_waypoint()
	game.enter_portal(Court.VILLAGE)
	await scene_changed
	assert(current_scene.get_node("Court").map_id==Court.VILLAGE and current_scene.maps_cleared==1)
	assert(current_scene.population.gear_drops.is_empty())
	print("PASS: ",Court.NAMES[saved.map_id]," • open traversal, nonsequential guardians, boss reload, portal • ",who)
	var village = current_scene
	root.remove_child(village)
	village.free()

func run() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var args := OS.get_cmdline_user_args()
	var seed_base := int(args[0]) if not args.is_empty() and args[0].is_valid_int() else 57315
	var who := "Mage"
	for choice in ["Warrior","Rogue","Necromancer","Druid"]:
		if choice.to_lower() in args:
			who = choice
	var attack_distance := 2.7 if who=="Warrior" else 6.0
	for id in Court.COMBAT_COUNT:
		var game := scene.instantiate() as Node3D
		var court := game.get_node("Court")
		court.map_id = id
		court.map_seed = seed_base+id
		root.add_child(game)
		current_scene = game
		game.get_node("GameUI").choose(who)
		var hero := game.get_node("Player") as CharacterBody3D
		var camera := game.get_node("Camera3D") as Camera3D
		await physics_frame
		await physics_frame
		if court.dungeon:
			await _open_dungeon(game,court,who)
			continue
		var frames := 0
		var kills := 0
		var route: Array[Vector3] = []
		var checkpoints := {}
		if id==Court.CASTLE:
			route.assign(court.path)
			for seal in Court.SEALS:
				checkpoints[(seal+1)*5] = seal+1
		for d in range(0 if id==Court.CASTLE else court.stride*25+1):
			var offset_x := 0.0
			if "galleries" in args:
				for gallery: Vector2i in court.galleries:
					var x: float = court._at(gallery.x).x+gallery.y*9.4
					offset_x += (x-court._at(d).x)*(1.0-smoothstep(3.5,10.5,absf(d-gallery.x)))
			route.append(court._at(d,offset_x))
			if d > 0 and d%(court.stride*5) == 0:
				checkpoints[route.size()-1] = d/(court.stride*5)
		route.append(court.exit_position+Vector3.BACK*2.5)
		for i in route.size():
			var start := frames
			while not game.won:
				await physics_frame
				frames += 1
				_stop_moving()
				if game.life <= 0 or frames-start > 520 or hero.position.y < -0.5:
					push_error("Map %d failed at %d: %s to %s, seals %d, life %s, movement frames %d" % [id,i,hero.position,route[i],game.cleared,game.life,frames-start])
					quit(1)
					return
				if game.life<=game.MAX_LIFE*0.4 and game.active_controller().panels.flasks[0].charges>0:
					await _press_key(KEY_1)
				if who=="Mage" and game.mage.ui.mana<20 and game.mage.panels.flasks[1].charges>0:
					await _press_key(KEY_2)
				if who=="Rogue":
					attack_distance = 6.0 if game.rogue.battle.unlocked("M2") else 2.3
				if game.guarding and hero.position.distance_to(game.foe.position) < attack_distance:
					if who in ["Warrior","Necromancer","Druid"]:
						await _basic_attack(game.warrior,camera,game.foe.global_position)
					elif who=="Rogue":
						await _rogue_volley(game.rogue,camera,game.foe.global_position)
					else:
						await _fireball(camera,game.foe.global_position)
					if not game.guarding:
						kills += 1
					continue
				var offset := route[i]-hero.position
				offset.y = 0
				if offset.length() < 0.18:
					break
				var direction := Vector2(offset.x,offset.z).normalized().rotated(camera.rotation.y)
				Input.action_press("left" if direction.x<0 else "right",absf(direction.x))
				Input.action_press("forward" if direction.y<0 else "back",absf(direction.y))
			if checkpoints.has(i) and (game.cleared != checkpoints[i] or is_instance_valid(court.gates[checkpoints[i]-1])):
				push_error("Map %d failed at gate %d" % [id,checkpoints[i]])
				quit(1)
				return
		_stop_moving()
		if game.won or game.cleared != Court.SEALS or kills != 6 or not hero.is_on_floor() or not court.portal.visible:
			push_error("Incomplete run on map %d, kills %d, seals %d" % [id,kills,game.cleared])
			quit(1)
			return
		var level: int = game.active_controller().battle.level
		assert(game.maps_cleared==1 and game.result.text=="MAP COMPLETED")
		hero.position = court.waypoint_position
		await physics_frame
		assert(not game.won)
		game.visit_waypoint()
		game.enter_portal(Court.VILLAGE)
		await scene_changed
		var next = current_scene
		if not next or next.get_node("Court").map_id!=Court.VILLAGE or next.cleared!=0 or next.maps_cleared!=1:
			push_error("Portal failed on "+Court.NAMES[id])
			quit(1)
			return
		if next.get_node("GameUI").chosen_class!=who or next.active_controller().battle.level!=level:
			push_error("Portal lost character progress")
			quit(1)
			return
		print("PASS: ",Court.NAMES[id]," seed ",seed_base+id," • six fights, five gates, portal to ",Court.NAMES[next.get_node("Court").map_id]," • ",who," level ",level," • ",frames," movement frames")
		root.remove_child(next)
		next.free()
	quit()
