extends "res://tests/trade.gd"

func check_interruptions(who: String) -> void:
	await start(who,0)
	var world = current_scene
	var active = world.active_controller()
	var portal = active.ui.town_portal
	for enemy in world.population.enemies:
		enemy.delay = 9999
	active.battle.level = 20
	await key(KEY_Z)
	Input.action_press("right")
	await physics_frame
	await physics_frame
	Input.action_release("right")
	check(portal.remaining==0 and not portal.circle.visible,who+" walked without interrupting")
	await key(KEY_Z)
	if who=="Mage":
		await key(KEY_Q)
		check(portal.remaining==0,"Preparing an element did not interrupt")
		await key(KEY_Q)
		await key(KEY_Z)
		active.ui.mana = 0
		check(not active.cast_spell("Fireball",world.player.position),"Cast without mana")
		active.ui.mana = active.ui.max_mana
	else:
		active.cooldowns.M1 = 1.0
		await click(Vector2(640,320))
		active.cooldowns.M1 = 0.0
	check(portal.remaining>0,who+" interrupted on a rejected skill")
	await process_frame
	await button(active.hud.buttons.M1)
	check(portal.remaining==0 and not portal.cast_bar.visible,who+" hotbar skill did not interrupt")
	if who=="Druid" or who=="Necromancer":
		await key(KEY_Z)
		if who=="Druid":
			await key(KEY_Q)
		else:
			active.souls = 100
			await key(KEY_T)
		check(portal.remaining==0,who+" transformation did not interrupt")
	await key(KEY_Z)
	Input.action_press("special_ability")
	await physics_frame
	await physics_frame
	Input.action_release("special_ability")
	check(portal.remaining==0 and not portal.vortex,who+" special ability did not interrupt")

func run() -> void:
	Save.legacy_slot = "user://test-town-portal.save"
	for who in Save.CLASSES:
		await check_interruptions(who)
	for id in Court.COMBAT_COUNT:
		var who: String = Save.CLASSES.keys()[id % Save.CLASSES.size()]
		await start(who,id)
		var world = current_scene
		var ui = world.get_node("GameUI")
		var portal = ui.town_portal
		var court = world.get_node("Court")
		var seed_before: int = court.map_seed
		for enemy in world.population.enemies:
			enemy.delay = 9999
		world.maps_cleared = 2
		world.population.hurt(world.population.enemies.front(),999)
		world.population.drop_gear(world.player.position,Catalog.random_item(0))
		var loot_id: String = world.population.gear_drops[0].item
		if court.dungeon:
			court.dungeon.chests[0].hide()
			world.population.hurt(world.population.enemies.back(),999)
		if who=="Mage":
			world.mage.prepare("Q")
			world.mage.prepare("Q")
		if who=="Necromancer":
			world.population.summon("Skeleton",world.player.position)
		await key(KEY_Z)
		check(portal.remaining>0 and portal.cast_bar.visible,"Z did not start casting")
		await key(KEY_ESCAPE)
		var frozen: float = portal.remaining
		for frame in 5:
			await process_frame
		check(paused and portal.remaining==frozen,"Cast advanced during pause")
		await key(KEY_ESCAPE)
		world.damage_player(2)
		check(portal.remaining==0 and not portal.cast_bar.visible,"Damage did not interrupt casting")
		for frame in 122:
			await physics_frame
		check(not portal.vortex,"Interrupted cast still opened a portal")
		await click(ui.minimap.portal_button.get_global_rect().get_center())
		check(portal.remaining>1.94 and portal.remaining<=2,"Icon did not start a two-second cast")
		if who=="Mage":
			check(world.mage.casts.is_empty(),"Portal button also cast a spell")
		for frame in 120:
			if portal.remaining<=0.02:
				break
			await physics_frame
		check(not portal.vortex and portal.remaining>0,"Portal opened before two seconds")
		await physics_frame
		if not portal.vortex:
			check(false,"Missing portal at two seconds on "+Court.NAMES[id])
			break
		var site: Vector3 = portal.position
		check(court.walkable(site) and world.population.can_cross(world.player.position,site),"Unreachable portal")
		var shifted = world.population.spawn(site)
		check(shifted and shifted.home.distance_to(site)>=Court.MOB_SPAWN_CLEARANCE and court.walkable(shifted.home),"Town portal allowed a mob spawn")
		shifted.delay = 9999
		check((site-world.player.position).dot(-world.player.hero_model.global_basis.z)>0,"Portal behind player")
		# Enter during the 50 ms death-drop delay.
		world.population.loot_table = FixedLoot.new([1,100,100])
		world.population.hurt(world.population.enemies.front(),999)
		var expected_drops: int = world.population.gear_drops.size()+1
		var enemy_count: int = world.population.enemies.size()
		var seals: int = world.cleared
		var xp: int = world.population.xp
		var life: float = world.life
		var explored: PackedByteArray = ui.minimap.snapshot()
		await click(root.get_camera_3d().unproject_position(portal.vortex.global_position))
		for frame in 8:
			if current_scene and current_scene.get_node("Court").map_id==Court.VILLAGE:
				break
			await process_frame
		world = current_scene
		ui = world.get_node("GameUI")
		portal = ui.town_portal
		court = world.get_node("Court")
		if court.map_id!=Court.VILLAGE or not portal.vortex:
			check(false,"Portal click failed to open the village return trip")
			break
		check(world.life==life and world.maps_cleared==2 and world.population.xp==xp,"Teleport healed or granted progress")
		check(portal.position==Village.RETURN_PORTAL and court.walkable(portal.position),"Wrong town portal location")
		check(ui.minimap.portal_button.disabled and portal.hint.text==Court.NAMES[id],"Town button or label incorrect")
		await key(KEY_Z)
		check(portal.remaining==0 and current_scene==world,"Cast another town portal in town")
		world.player.gold = 137
		world.life = 93
		ui.panels.flasks[0].charges = 1
		ui.panels.trade.stock.pop_back()
		var stock: Array = ui.panels.trade.stock.duplicate()
		await click(root.get_camera_3d().unproject_position(portal.vortex.global_position))
		world = current_scene
		ui = world.get_node("GameUI")
		court = world.get_node("Court")
		check(court.map_id==id and court.map_seed==seed_before and world.player.position.distance_to(site)<0.1,"Wrong return site")
		check(not ui.town_portal.vortex and ui.town_portal.return_map.is_empty(),"Portal survived return")
		check(world.maps_cleared==2 and world.cleared==seals and world.population.xp==xp,"Progress changed on return")
		check(world.life==93 and world.player.gold==137 and ui.panels.flasks[0].charges==1,"Lost changes from town")
		check(world.population.enemies.size()==enemy_count and ui.minimap.explored.count(255)>=explored.count(255),"Reset encounter or exploration")
		check(world.population.gear_drops.size()==expected_drops and world.population.gear_drops[0].item==loot_id,"Lost dropped gear")
		if court.dungeon:
			check(not court.dungeon.chests[0].visible,"Chest reset on return")
		if who=="Necromancer":
			check(world.population.allies.size()==1 and world.population.allies[0].body.position.distance_to(site)<2,"Lost or stranded summon")
		if who=="Mage":
			check(world.mage.casts.is_empty() and world.mage.prepared_spell=="Fireball","Click consumed a spell")
		if id==0:
			await key(KEY_Z)
			for frame in 121:
				await physics_frame
			var again = ui.town_portal
			await click(root.get_camera_3d().unproject_position(again.vortex.global_position))
			check(current_scene.get_node("GameUI").panels.trade.stock==stock,"Town portal rerolled the shop")
			current_scene.unlock_map(Court.OUTDOOR)
			current_scene.enter_portal(Court.OUTDOOR)
			await scene_changed
			check(current_scene.get_node("GameUI").town_portal.return_map.is_empty(),"Waypoint kept a stale portal")
		print("Checked ",Court.NAMES[id]," • ",who)
	if not failed:
		print("PASS: timed town portals, interruption, both inputs, one-use return, map and hero state")
	quit(1 if failed else 0)
