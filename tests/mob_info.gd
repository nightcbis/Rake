extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Save = preload("res://scripts/RunSave.gd")
var failed := false
var popup

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func move_pointer(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion,true)
	await process_frame
	await process_frame

func hover(unit, title: String, rank: String) -> void:
	var point: Vector3 = unit.body.global_position+Vector3.UP*unit.body.scale.x
	await move_pointer(root.get_camera_3d().unproject_position(point))
	check(popup.visible and popup.target==unit,"Wrong hover target for "+title+" "+rank)
	check(popup.title.text==title and popup.rank_label.text==rank.to_upper(),"Wrong title or rank for "+rank)
	check(popup.get_theme_stylebox("panel").border_color==popup.TINTS[rank],"Wrong popup color for "+rank)
	check(popup.health.value==unit.hp and popup.health.max_value==unit.maximum,"Wrong health for "+rank)
	check(popup.level_label.text=="Lv. %d"%current_scene.population.level,"Wrong level")
	check(popup.hp_label.text=="%d / %d HP"%[unit.hp,unit.maximum],"Wrong HP text")
	check(not popup.get_global_rect().intersects(current_scene.status.get_global_rect()),"Popup overlaps objective")
	check(not popup.get_global_rect().intersects(current_scene.heading.get_global_rect()),"Popup overlaps heading")

func run() -> void:
	Save.legacy_slot = "user://test-mob-info-%s.save" % Time.get_ticks_usec()
	for id in [0,Court.OUTDOOR,Court.CASTLE]:
		var world = Main.instantiate()
		var court = world.get_node("Court")
		court.map_id = id
		court.map_seed = 57315+id
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		ui.choose("Necromancer" if id==0 else "Mage")
		var battle = world.population
		popup = world.get_node("HUD/MobInfo")
		for unit in battle.enemies:
			unit.delay = 9999
		for child in court.get_children():
			if child is MeshInstance3D and child.mesh is TorusMesh:
				check(not is_equal_approx(child.mesh.outer_radius,2.578) and not is_equal_approx(child.mesh.outer_radius,3.728),"Guardian or boss ground circle remains")
		await physics_frame
		await physics_frame
		var guardian = battle.boss
		guardian.body.position = Vector3.FORWARD*6
		var mage = battle.enemies.filter(func(e): return e.kind=="Mage").front()
		mage.body.position = Vector3(-3,0,-2)
		battle.hurt(mage,1)
		await hover(mage,"Mage","Patrol" if mage.in_patrol else "Normal")
		battle.hurt(mage,0.5 if id==0 else 5.0)
		await process_frame
		await process_frame
		check(popup.health.value==mage.hp,"Hover health did not update after damage")
		battle.hurt(mage,999)
		await process_frame
		await process_frame
		check(not popup.visible,"Dead enemy kept the popup open")
		var patrol = battle.enemies.filter(func(e): return e.in_patrol).front()
		patrol.body.position = Vector3(-3,0,-2)
		await hover(patrol,patrol.kind,"Patrol")
		await hover(guardian,"Revenant","Guardian")
		battle.hurt(guardian,30)
		battle.level = 11
		await process_frame
		await process_frame
		check(guardian.maximum==180 and guardian.hp==135 and world.enemy_life==135,"Lost health ratio")
		check(popup.level_label.text=="Lv. 11" and popup.hp_label.text=="135 / 180 HP","Stale hover after leveling")
		var before: float = world.life
		battle.hit_target(null)
		check(is_equal_approx(before-world.life,14.4),"Incorrect level 11 damage")
		paused = true
		await process_frame
		await process_frame
		check(not popup.visible,"Popup stayed visible over menus")
		paused = false
		if court.dungeon:
			for unit in battle.enemies.duplicate():
				if unit.seal in [1,2,3]:
					battle.hurt(unit,999)
		var boss = battle.enemies.filter(func(e): return e.seal==Court.SEALS).front()
		boss.delay = 9999
		if id==Court.CASTLE:
			boss.body.position = Vector3(3,0,-2)
			await move_pointer(root.get_camera_3d().unproject_position(boss.body.position+Vector3.UP))
			check(not popup.visible,"Hovered a boss through a castle pillar")
		boss.body.position = Vector3(2,0,-4)
		await hover(boss,"Revenant","Boss")
		check(boss.maximum==240,"Incorrect scaled boss HP")
		await move_pointer(Vector2(640,150))
		check(not popup.visible,"Popup remained over empty ground")
		await battle.wait_for_drops()
		root.remove_child(world)
		world.free()
	if not failed:
		print("PASS: mob hover, live health, mob ranks, menus and ground markers across caves, fields and castle")
	quit(int(failed))
