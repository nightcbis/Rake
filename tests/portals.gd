extends SceneTree

const Save = preload("res://scripts/RunSave.gd")
const Court = preload("res://scripts/Court.gd")
const Main = preload("res://scenes/Main.tscn")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed = true

func run() -> void:
	Save.legacy_slot = "user://test-portal-%s.save" % Time.get_ticks_usec()
	for who in Save.CLASSES:
		var w = Main.instantiate()
		w.get_node("Court").map_id = Court.OUTDOOR
		root.add_child(w)
		current_scene = w
		var ui = w.get_node("GameUI")
		ui.choose(who)
		await physics_frame
		await physics_frame
		var kind := "cloth" if who in ["Mage","Necromancer"] else ("plate" if who=="Warrior" else "leather")
		var boots := "test_shoes_"+kind+"_4"
		check(Save.Inventory.Catalog.ensure_generated(boots),"Legacy test boots failed to decode")
		w.player.bag.slots[2] = boots
		ui.panels.toggle_gear(boots)
		check(w.player.bag.worn.has(boots) and w.player.speed==7,who+" test boots failed to equip")
		ui.panels.flasks[0].charges = 2
		ui.panels.flasks[1].charges = 1
		var a = w.active_controller()
		w.population._award_xp(249)
		check(w.population.level==3 and w.population.xp==9 and w.population.xp_per_level==180,who+" multi-level award")
		w.population.level = 10
		check(w.player.passives.take(w.player.passives.start,10),"Starting passive")
		w.player.passives.sync_training(a)
		match who:
			"Mage":
				check(a.cast_spell("Fire Shield",w.player.position),"Could not cast shield")
				a.prepare("Q")
				a.prepare("Q")
			"Necromancer":
				a.battle.summon("Skeleton",w.player.position)
				a.battle.allies[0].hp = 3
				a.souls = 33
			"Druid":
				check(a.attack("Q",w.player.position),"Could not transform before portal")
		var first_zone := {}
		for lap in 2:
			var court = w.get_node("Court")
			var old_id: int = court.map_id
			check(court.portal.visible and not ui.minimap.portal_known,"Locked waypoint visible on map")
			check(old_id not in w.visited_maps,"Map unlocked just by arriving")
			w.visit_waypoint()
			# Stage the last guardian. Full movement and all six fights run in dungeon.gd.
			if court.dungeon:
				for unit in w.population.enemies.duplicate():
					if unit.seal in [0,2,4]:
						w.population.hurt(unit,999)
				w.population.hurt(w.population.enemies.back(),999)
			else:
				w.intro = false
				w.cleared = Court.SEALS-1
				for i in w.cleared:
					court.gates[i].queue_free()
				w.player.position = court.path.back()
				w.population.hurt(w.population.boss,999)
			ui.minimap._track()
			check(w.map_credited and w.maps_cleared==lap+1,"Credit missing at boss death")
			await w.population.wait_for_drops()
			w.player.position = court.waypoint_position
			w.life = 63
			ui.minimap._track()
			check(ui.minimap.portal_known,"Discovered portal missing on map")
			await physics_frame
			await physics_frame
			check(current_scene==w and not w.won,"Transition began before entering portal")
			if lap==1:
				check(Save.write_run(ui)==OK,"Save at portal failed")
				set_meta("rake_resume",Save.saved_runs()[who])
				reload_current_scene()
				await scene_changed
				w = current_scene
				ui = w.get_node("GameUI")
				a = w.active_controller()
				court = w.get_node("Court")
				check(court.portal.visible and ui.minimap.portal_known and w.maps_cleared==lap+1 and w.map_credited,"Repeated credit on load")
			if lap==0:
				first_zone = Save.capture_zone(ui)
			var before := Save.capture_hero(ui)
			var points: int = a.points() if a else 0
			w.enter_portal(Court.VILLAGE)
			await scene_changed
			w = current_scene
			court = w.get_node("Court")
			ui = w.get_node("GameUI")
			a = w.active_controller()
			check(court.map_id == Court.VILLAGE and ui.chosen_class == who, "Missing village return")
			check(court.gates.is_empty() and not w.guarding and not w.foe.visible and w.population.enemies.is_empty(), "Village has enemies or gates")
			check(w.maps_cleared == lap+1 and w.cleared == 0 and w.total_seals() == (lap+1)*Court.SEALS, "Village seal total")
			check(w.life == before.life and w.population.xp == before.xp and a.points() == points, "Village changed progress")
			check(court.portal.visible and ui.minimap.portal_known and w.player.position.distance_to(court.exit_position) > 3, "Unsafe village arrival")
			if lap == 0:
				w.player.position.x += 1
				check(Save.write_run(ui) == OK, "Could not save in village")
				set_meta("rake_resume", Save.saved_runs()[who])
				reload_current_scene()
				await scene_changed
				w = current_scene
				court = w.get_node("Court")
				check(court.map_id == Court.VILLAGE and w.last_map == old_id and is_equal_approx(w.player.position.x, 1.0), "Village save lost return route")
				check(w.population.enemies.is_empty() and court.portal.visible, "Village reload started combat")
			check(w.waypoint_destinations().has(old_id),"Visited map missing from town")
			w.enter_connected_portal(4 if old_id==Court.OUTDOOR else Court.OUTDOOR)
			await scene_changed
			w = current_scene
			court = w.get_node("Court")
			ui = w.get_node("GameUI")
			a = w.active_controller()
			check(not paused and ui.chosen_class==who and court.map_id in range(Court.COMBAT_COUNT) and court.map_id!=old_id,who+" did not enter a new map")
			check(w.maps_cleared==lap+1 and w.cleared==(0 if lap==0 else first_zone.cleared) and w.total_seals()==(lap+1)*Court.SEALS,"Incorrect total seals")
			check(court.portal.visible and ui.minimap.portal_known == (court.map_id in w.visited_maps),"Stale map discovery")
			check(w.player.position.distance_to(court.arrival_position(Court.VILLAGE))<0.2,"Unsafe arrival")
			check(w.life==before.life and w.player.bag.worn.has(boots) and w.player.speed==7 and ui.panels.flasks[0].charges==2 and ui.panels.flasks[1].charges==1,who+" lost health or items")
			check(w.population.level==before.level and w.population.xp==before.xp and w.population.xp_per_level==460 and w.player.passives.chosen==before.passives,who+" lost XP or talents")
			if a:
				check(a.points()==points,who+" lost skill points")
				if lap==0:
					check(w.intro and w.guarding and a.battle.boss!=null and a.battle.enemies.size()==20,who+" missing new encounter")
				else:
					check(court.map_seed==first_zone.map_seed and court.dungeon.boss_defeated and w.map_credited,who+" reset cleared encounter")
					check(a.battle.enemies.size()==first_zone.enemies.size() and not w.guarding,who+" respawned enemies")
			match who:
				"Mage": check(a.levels[0]==1 and a.prepared_spell=="Fireball" and a.fire_time()>55,"Mage shield or recipe")
				"Necromancer":
					check(a.souls==before.souls and a.battle.allies.size()==1 and a.battle.allies[0].hp==3 and a.battle.allies[0].body.position.distance_to(w.player.position)<3,"Lost minion")
					check(a.battle.corpses.size()==(0 if lap==0 else first_zone.corpses.size()),"Wrong zone corpses")
					check(a.battle.loot.size()==(0 if lap==0 else first_zone.loot.size()),"Wrong zone souls")
				"Warrior","Rogue": check(a.ranks[0]==1,who+" talent reset")
				"Druid": check(a.ranks[0]==1 and a.wolf_form and a.wolf.visible and a.hud.titles.M2.text=="Rend","Druid form or talent reset")
		root.remove_child(w)
		w.free()
		print("Checked ",who," • two village round trips and save/load")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for(who)))
	if not failed:
		print("PASS: waypoint discovery, boss credit, village round trips, character progression, summons, items, save/load")
	quit(1 if failed else 0)
