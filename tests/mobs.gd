extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Save = preload("res://scripts/RunSave.gd")
var world
var battle
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func start() -> void:
	world = Main.instantiate()
	world.get_node("Court").map_id = 6
	world.get_node("Court").map_seed = 57321
	root.add_child(world)
	current_scene = world
	world.get_node("GameUI").choose("Mage")
	battle = world.population
	for unit in battle.enemies:
		unit.delay = 9999
	await frames(2)

func resident(kind: String):
	for unit in battle.enemies:
		if unit.kind == kind:
			return unit
	return null

func stage(kind: String, distance: float):
	world.life = 100
	world.mage.invulnerable = 0
	var unit = resident(kind)
	unit.body.position = battle.flat(world.player.position) + Vector3.FORWARD * distance
	unit.delay = 0
	unit.elapsed = 0
	return unit

func resume() -> void:
	var snapshot := Save.capture(world.get_node("GameUI"))
	set_meta("rake_resume", bytes_to_var(var_to_bytes(snapshot)))
	reload_current_scene()
	await scene_changed
	world = current_scene
	battle = world.population
	check(battle.enemies.size() == snapshot.enemies.size(), "Survivor count changed")
	for i in battle.enemies.size():
		check(battle.enemies[i].kind == snapshot.enemies[i].kind, "Lost mob type on reload")

func check_archer() -> void:
	var archer = stage("Archer", 6.0)
	await frames(8)
	check(battle.attacks.size() == 1 and world.life == 100, "Expected an arrow in flight")
	await resume()
	check(battle.attacks.size() == 1, "Arrow lost on reload")
	await frames(30)
	check(world.life == 98.5 and battle.attacks.is_empty(), "Arrow did not land once")
	archer = stage("Archer", 6.0)
	var origin: Vector3 = world.player.position
	await frames(6)
	world.player.position.x += 2
	await frames(50)
	check(world.life == 100, "Arrow followed a sidestep")
	world.player.position = origin
	archer.delay = 0
	await frames(6)
	battle.level = battle.level_for("Stone Wall")
	check(world.mage.cast_spell("Earth Shield", origin), "Could not cast Earth Shield")
	await frames(30)
	check(world.life == 100 and world.mage.blocks == 0, "Earth Shield did not absorb the arrow")
	archer.delay = 9999

func check_mage() -> void:
	var mage = stage("Mage", 5.5)
	var origin: Vector3 = world.player.position
	await frames(20)
	check(battle.attacks.size() == 1 and world.life == 100, "Missing spell warning")
	world.player.position.x += 2.5
	await frames(70)
	check(world.life == 100 and battle.attacks.is_empty(), "Spell followed the player")
	world.player.position = origin
	mage.delay = 0
	await frames(45)
	await resume()
	await frames(30)
	check(world.life == 98.5, "Spell did not hit on schedule after reload")
	await resume()
	await frames(15)
	check(world.life == 98.5 and battle.attacks.is_empty(), "Spell repeated after reload")
	mage = resident("Mage")
	battle.hurt(mage, 1)
	battle.hurt(mage, 999)
	check(battle.xp == 5, "Enemy Mage XP")

func check_bat() -> void:
	var bat = stage("Bat", 5.0)
	var origin: Vector3 = world.player.position
	await frames(12)
	check(bat.rig.position.y > bat.altitude and world.life == 100, "Bat did not rise before diving")
	await resume()
	bat = resident("Bat")
	await frames(21)
	check(bat.rig.position.y < 1.1 and bat.body.position.distance_to(origin) < 0.8, "Bat did not dive")
	await frames(35)
	check(world.life == 98.5 and bat.body.position.distance_to(origin) > 1.5, "Bat strike or retreat failed")
	bat = stage("Bat", 5.0)
	await frames(10)
	var wall := origin + Vector3.FORWARD * 2
	check(world.mage.cast_spell("Stone Wall", wall), "Could not cast Stone Wall")
	await frames(35)
	check(bat.body.position.z < wall.z and world.life == 100, "Bat crossed a barrier")
	bat.delay = 9999
	await frames(210)

func check_spider() -> void:
	var spider = stage("Spider", 6.0)
	var origin: Vector3 = world.player.position
	await frames(12)
	check(spider.anim.current_animation == "Stride" and spider.body.position.z > -5, "Spider did not run")
	await frames(20)
	check(spider.rig.position.y > 1.5 and world.life == 100, "Spider jump missing or early damage")
	await resume()
	spider = resident("Spider")
	await frames(20)
	check(world.life == 98.5 and is_equal_approx(spider.rig.position.y, spider.altitude), "Landing after reload")
	spider = stage("Spider", 3.0)
	await frames(5)
	world.player.position.x += 2
	await frames(30)
	check(world.life == 100 and spider.body.position.distance_to(origin) < 0.6, "Spider tracked a moving target midair")
	world.player.position = origin
	spider.delay = 9999

func check_wolf() -> void:
	for other in battle.enemies:
		other.body.position = other.home
	var wolf = stage("Wolf", 10.0)
	await frames(20)
	check(wolf.alert and wolf.body.position.z > -7.5, "Wolf did not sprint from long range")
	wolf = stage("Wolf", 1.25)
	await frames(8)
	check(wolf.bite_in > 0 and world.life == 100, "Missing bite windup")
	await resume()
	await frames(12)
	check(world.life == 98.5, "Bite did not resume")
	wolf = stage("Wolf", 1.25)
	await frames(6)
	world.player.position.z += 2
	await frames(20)
	check(world.life == 100, "Bite hit out of reach")
	battle.hurt(wolf, 1)
	battle.hurt(wolf, 999)
	check(battle.xp == 10, "Wolf XP")

func check_arrow_wall() -> void:
	var archer = stage("Archer", 6.0)
	await frames(6)
	check(battle.attacks.size() == 1, "Archer did not fire before the wall")
	var wall: Vector3 = world.player.position + Vector3.FORWARD * 3
	check(world.mage.cast_spell("Stone Wall", wall), "Could not raise wall in flight")
	await frames(30)
	check(world.life == 100 and battle.attacks.is_empty(), "Arrow passed a new wall")
	archer.delay = 9999

func check_mob_models() -> void:
	for kind in ["Ironback", "Thornling", "Rune Golem", "Lantern Wisp", "Bone Reaver"]:
		var unit = resident(kind)
		check(unit.rig.scene_file_path.ends_with(".glb"), kind + " missing imported model")
		for clip in unit.anim.get_animation_list():
			var motion: Animation = unit.anim.get_animation(clip)
			for i in motion.get_track_count():
				var path := motion.track_get_path(i)
				check(unit.body.has_node(path), "%s %s missing target %s" % [kind, clip, path])

func check_new_mobs() -> void:
	var origin: Vector3 = world.player.position
	var boar = stage("Ironback",6.0)
	await frames(24)
	check(world.life==100 and boar.body.position.distance_to(origin)>5.9,"Ironback skipped its brace")
	await resume()
	await frames(44)
	check(world.life==98.5,"Charge failed after reload")
	boar = stage("Ironback",6.0)
	await frames(8)
	world.player.position.x += 3
	await frames(66)
	check(world.life==100 and absf(boar.body.position.x-origin.x)<0.1,"Charge followed a sidestep")
	boar.delay = 9999
	world.player.position = origin

	var golem = stage("Rune Golem",2.5)
	await frames(30)
	check(golem.ring.visible and world.life==100,"Golem warning missing")
	await resume()
	golem = resident("Rune Golem")
	check(golem.ring.visible,"Lost slam warning on reload")
	await frames(39)
	check(not golem.ring.visible and world.life==98.5,"Slam did not land")
	await frames(15)
	golem = stage("Rune Golem",2.5)
	await frames(10)
	battle.hurt(golem,1)
	golem.delay = 9999
	await frames(60)
	check(not golem.ring.visible and world.life==100,"Interrupted slam still hit")
	golem.body.position = golem.home

	var reaver = stage("Bone Reaver",1.3)
	await frames(25)
	check(world.life==98.5,"Reaver missed first slash")
	await resume()
	await frames(34)
	check(world.life==97,"Reaver missed second slash after reload")
	resident("Bone Reaver").delay = 9999
	await frames(12)

	stage("Thornling",6.0)
	await frames(7)
	check(battle.attacks.size()==3,"Missing thorn spread")
	await resume()
	check(battle.attacks.size()==3,"Missing thorns after reload")
	await frames(52)
	check(world.life==98.5 and battle.attacks.is_empty(),"Thorns failed to land or expire")
	resident("Thornling").delay = 9999

	var patient = resident("Bone Reaver")
	patient.hp = 1
	var wisp = stage("Lantern Wisp",4.0)
	await frames(4)
	check(patient.hp>1 and patient.bar.value==patient.hp and wisp.delay>0,"Wisp failed to heal")
	patient.hp = patient.maximum
	wisp = stage("Lantern Wisp",1.0)
	await frames(4)
	check(world.life==98.5,"Wisp did not fight when allies were healthy")

func run() -> void:
	await start()
	await check_archer()
	await check_mage()
	await check_bat()
	await check_spider()
	await check_wolf()
	await check_arrow_wall()
	root.remove_child(world)
	world.free()
	await start()
	check_mob_models()
	await check_new_mobs()
	root.remove_child(world)
	world.free()
	if not failed:
		print("PASS: mob attacks, evasion and combat reload")
	quit(1 if failed else 0)
