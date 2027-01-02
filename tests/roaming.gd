extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Save = preload("res://scripts/RunSave.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func run() -> void:
	for id in Court.COMBAT_COUNT:
		var w = Main.instantiate()
		var court = w.get_node("Court")
		court.map_id = id
		court.map_seed = 57315+id
		root.add_child(w)
		current_scene = w
		var ui = w.get_node("GameUI")
		var who: String = Save.CLASSES.keys()[id%Save.CLASSES.size()]
		ui.choose(who)
		var battle = w.population
		var entries: Array = battle.enemies.duplicate()
		var seals := {}
		var sections := [0,0,0,0,0]
		for unit in entries:
			check(unit.body.is_inside_tree() and court.walkable(unit.home),who+" invalid spawn "+str(unit.home))
			check(court.mob_spawn_clear(unit.home),who+" spawned inside a portal zone")
			if unit.seal>=0:
				seals[unit.seal] = unit
			elif not court.dungeon:
				var zone := floori(-unit.home.z/(court.stride*5.0))
				if id==Court.CASTLE:
					zone = Court.Castle.STAGE[Court.Castle.room_at(unit.home)]
				sections[zone] += 1
		if court.dungeon:
			check(entries.size()==20 and seals.size()==5 and court.gates.is_empty(),"Incorrect dungeon residents")
		else:
			check(entries.size()==21 and seals.size()==6 and sections.min()>=1,"Missing residents at map entry")
		for i in 96:
			await physics_frame
		for kind in battle.SENTRIES:
			check(entries.any(func(unit): return unit.kind == kind), "Missing " + kind + " on " + Court.NAMES[id])
		var walked := 0
		var groups := {}
		for unit in entries:
			if unit.body.position.distance_to(unit.home)>0.25:
				walked += 1
			if unit.patrol_leader:
				groups[unit.patrol_leader] = groups.get(unit.patrol_leader,1)+1
				var leader = unit.patrol_leader
				check(unit.in_patrol and unit.seal<0 and leader.seal<0 and not leader.patrol_leader,"Invalid patrol follower")
				check(unit.body.position.distance_to(leader.body.position)<3.0,"Patrol split up")
				check(unit.body.position.distance_to(unit.home)>0.25,"Stationary follower")
			if unit.seal==Court.SEALS:
				check(roundi(unit.maximum)==160,"Boss HP differs for "+who+" on "+Court.NAMES[id])
				continue
			var hp := 90 if unit.kind=="Rune Golem" else 60
			if unit.seal>=0 or (court.dungeon and unit.home in court.dungeon.elites):
				hp *= 2
			elif unit.in_patrol:
				hp = roundi(hp*1.5)
			check(roundi(unit.maximum)==hp,"Wrong HP for "+unit.kind)
		check(groups.size()==2,"Missing patrol")
		for leader in groups:
			check(leader.in_patrol and groups[leader] in [4,5],"Invalid patrol size")
		check(walked>=entries.size()-5 and seals[seals.size()-1].body.position.distance_to(seals[seals.size()-1].home)>0.25,"Distant enemies did not patrol")
		# Put one sentry on a clear approach and measure pursuit, impact and feedback.
		for unit in entries:
			unit.delay = 9999
		var chaser = entries[0]
		chaser.body.position = w.player.position+Vector3.FORWARD*5
		chaser.delay = 0.0
		chaser.elapsed = 0.0
		var before: Vector3 = chaser.body.position
		for i in 20:
			await physics_frame
		check(chaser.alert and chaser.body.position.distance_to(before)>2 and chaser.anim.current_animation=="Stride" and chaser.anim.get_playing_speed()>1.5,who+" did not run")
		for i in 20:
			await physics_frame
		check(w.life==w.max_life-battle.MOB_DAMAGE and w.floating_labels.back().label.text==str(int(battle.MOB_DAMAGE)),who+" damage or damage text incorrect")
		if who=="Necromancer":
			var ally = w.necromancer.battle.summon("Skeleton",chaser.body.position+Vector3.RIGHT*0.25)
			chaser.delay = 0
			await physics_frame
			check(ally.hp==maxf(0,ally.maximum-battle.MOB_DAMAGE),"Incorrect damage against summoned ally")
		chaser.delay = 9999
		if court.dungeon:
			w.player.position = seals[1].home
			await physics_frame
			check(battle.enemies==entries and seals[0].body.visible,"Missing guardian")
		else:
			w.player.position = court.path[5]
			await physics_frame
			await physics_frame
			check(battle.boss==seals[1] and battle.enemies==entries and seals[0].body.visible,"Seal approach respawned, moved or removed a resident")
			var gate: Vector3 = court.gates[0].position
			w.player.position = gate+Vector3.BACK*2
			chaser.body.position = gate+Vector3.FORWARD*2
			chaser.home = chaser.body.position
			chaser.destination = chaser.home
			chaser.alert = false
			chaser.delay = 0
			for i in 130:
				await physics_frame
				check(not chaser.alert and chaser.body.position.z<gate.z,"Pursuit crossed a locked seal")
		battle.hurt(seals[1],999)
		battle.hurt(chaser,999)
		check(w.cleared==1 and battle.enemies.size()==entries.size()-2,"Killed enemies were replaced")
		var survivors := {}
		for unit in battle.enemies:
			if unit.patrol_leader and unit.patrol_leader.hp>0:
				survivors[unit.home] = unit.patrol_leader.home
		var data := Save.capture(ui)
		set_meta("rake_resume",data)
		reload_current_scene()
		await scene_changed
		w = current_scene
		battle = w.population
		check(battle.enemies.size()==entries.size()-2 and w.cleared==1,"Reload respawned a defeated enemy")
		for i in battle.enemies.size():
			var unit = battle.enemies[i]
			var state: Dictionary = data.enemies[i]
			check(unit.kind==state.kind and unit.seal==state.seal and unit.home==state.home and unit.destination==state.destination and unit.body.position==state.at,"Lost patrol or guardian on load")
			check((unit.patrol_leader.home if unit.patrol_leader else null)==survivors.get(unit.home),"Changed patrol leader on reload")
		court = w.get_node("Court")
		var centers := [court.waypoint_position]
		for road in court.travel_portals:
			centers.append(road.position)
		for center in centers:
			var shifted = battle.spawn(center+Vector3.UP*2)
			check(shifted and court.walkable(shifted.home) and shifted.home.distance_to(center)>=Court.MOB_SPAWN_CLEARANCE,"Spawn at a portal or waypoint")
		print("Checked ",Court.NAMES[id]," • ",walked," moving at 1.6 s • ",who)
		root.remove_child(w)
		w.free()
	if not failed:
		print("PASS: population at entry, patrols, chase speed, damage, gates, spawn identity and reload")
	quit(1 if failed else 0)
