extends SceneTree

var failed := false
var world
var necro
var battle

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
	if world:
		root.remove_child(world)
		world.free()
	world = load("res://scenes/Main.tscn").instantiate()
	var court = world.get_node("Court")
	court.map_id = 0
	court.map_seed = 57315
	root.add_child(world)
	current_scene = world
	for button in world.find_children("*","Button",true,false):
		if button.text.begins_with("Necromancer"):
			button.pressed.emit()
			break
	necro = world.necromancer
	battle = necro.battle
	battle.level = battle.unlocks.size()
	await frames(3)
	# Hold the formation still to measure spell damage independently.
	for enemy in battle.enemies:
		enemy.delay = 99.0

func key(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func mouse(button: int, point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	if button == 0:
		return
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = button
		click.pressed = down
		click.position = point
		root.push_input(click,true)
		await process_frame

func run() -> void:
	await start()
	check(necro.BOOK.keys() == ["Q","E","R","T","M1","M2"] and necro.hud.buttons.keys()==necro.BOOK.keys(), "Expected dedicated slots for all six actions")
	await key(KEY_X)
	check(paused and necro.hud.page == "Spells", "Grimoire did not pause")
	await key(KEY_Q)
	check(battle.allies.is_empty(), "Cast through spellbook")
	await key(KEY_ESCAPE)
	await key(KEY_K)
	check(paused and necro.hud.page == "Talents", "Talent menu unavailable")
	check(necro.hud.overlay.get_child(0).learn.disabled,"Early talent")
	battle.level = 10
	check(necro.talents.is_empty(), "Tier bypass")
	necro.hud.overlay.get_child(0)._refresh()
	necro.hud.overlay.get_child(0).learn.pressed.emit()
	check(necro.capacity()==6 and necro.points()==0, "Legion or point budget failed")
	await key(KEY_K)
	await key(KEY_I)
	check(paused and necro.panels.inventory_panel.visible, "Inventory unavailable")
	await key(KEY_ESCAPE)
	var target: Vector3 = world.foe.position
	var spare = battle.enemies[0]
	var start_pos: Vector3 = world.player.position
	var screen := root.get_camera_3d().unproject_position(target+Vector3.UP)
	spare.body.position = target + (target-start_pos).normalized()*1.14
	# Place a second sentry in the blast radius but outside the spear's line.
	battle.enemies[1].body.position = target+Vector3.RIGHT*1.94+Vector3.BACK*0.72
	check(not necro.cast("QR",target) and not necro.cast("E",target) and necro.ui.mana==80, "Invalid casts spent resources")
	necro.ui.mana = 0
	await mouse(MOUSE_BUTTON_LEFT,screen)
	check(necro.shots.size()==1,"Mouse 1 needs a prepared spell or mana")
	necro.dock_cast("M1")
	check(necro.shots.size()==1 and necro.hud.buttons.M1.disabled,"Dock bypassed Bone Spear cooldown")
	check(not necro.cast("M1",target),"Repeated spear before cooldown")
	await frames(36)
	check(battle.boss.hp==8 and spare.hp==1 and necro.souls==6, "Spear failed to pierce or charge souls")
	necro.ui.mana = 80
	world.life = 2
	await mouse(MOUSE_BUTTON_RIGHT,screen)
	check(is_equal_approx(world.life,3.0) and battle.boss.hp==6 and necro.ui.mana<72, "Mouse 2 did not drain")
	await mouse(MOUSE_BUTTON_LEFT,screen)
	await frames(38)
	check(battle.corpses.size()==1,"Missing corpse")
	await mouse(0,root.get_camera_3d().unproject_position(spare.body.position))
	await key(KEY_E)
	check(not world.guarding and battle.corpses.size()==2, "E did not immediately explode the old corpse and kill the group")
	await frames(75)
	check(necro.souls>=72, "Green soul pickups did not arrive")

	await start()
	await mouse(0,screen)
	await key(KEY_R)
	check(necro.fields.size()==1 and necro.ui.mana<63, "R did not cast Plague Storm")
	await frames(99)
	check(battle.boss.hp<10 and battle.boss.plague>0,"Moving storm missed its aim or did not infect")
	await start()
	await mouse(MOUSE_BUTTON_LEFT,necro.hud.buttons.Q.get_global_rect().get_center())
	check(battle.allies.size()==1 and necro.shots.is_empty(), "Dock click failed or fired a spear")
	await key(KEY_Q)
	await key(KEY_Q)
	check(battle.allies.size()==3 and necro.ui.mana<40, "Repeated Q combined instead of summoning twice")
	await key(KEY_R)
	check(necro.fields.size()==1 and battle.allies.size()==3, "Q then R failed to cast independently")
	await key(KEY_Q)
	check(battle.allies.size()==4 and not necro.cast("Q",target), "Summon limit bypassed")
	await frames(415)
	check(not battle.corpses.is_empty() and not world.guarding, "Allies failed to attack")
	necro.souls=99
	await key(KEY_T)
	check(necro.lich_time==0 and necro.souls==99, "Lich below 100 souls")
	necro.souls=100
	await key(KEY_V)
	check(necro.lich_time==0 and necro.souls==100, "Old V binding still active")
	await key(KEY_T)
	check(necro.lich_time>14 and necro.souls==0 and necro.capacity()==8 and not world.player.hero_model.visible, "T did not transform")
	check(battle.allies.size()>4, "Lich failed to raise nearby corpses")
	necro.ui.mana = 0
	check(necro.cast("M1",start_pos) and necro.ui.mana==0, "Lich spent mana")
	var remaining: float = necro.lich_time
	await key(KEY_ESCAPE)
	for i in 8:
		await process_frame
	check(paused and is_equal_approx(remaining,necro.lich_time), "Pause did not freeze Lich Form")
	await key(KEY_ESCAPE)
	await frames(910)
	check(necro.lich_time==0 and world.player.hero_model.visible and battle.allies.size()<=4, "Transformation did not expire cleanly")
	await start()
	world.cleared = 2
	for index in [0,1,2]:
		necro.talents.append(necro.TRAITS[index][0])
	necro.raise_skeleton(world.player.position+Vector3.RIGHT)
	necro.raise_skeleton(world.player.position+Vector3.LEFT)
	check(battle.allies[0].expiry < 0 and battle.allies[1].ranged, "Bone talents missing")
	var ally = battle.allies[0]
	battle.lose_ally(ally)
	await frames(61)
	check(not is_instance_valid(ally.body) and not is_instance_valid(ally.bar), "Dead ally or bar left behind")
	await start()
	world.cleared = 2
	for index in [3,4,5]:
		necro.talents.append(necro.TRAITS[index][0])
	target = world.foe.position
	world.life = world.MAX_LIFE-4
	necro.cast("M2",target)
	check(world.life==world.MAX_LIFE-2,"Siphon missing")
	necro.collect(19)
	check(world.life==world.MAX_LIFE-1,"Second Heart missing")
	necro.raise_skeleton(world.player.position)
	battle.allies[0].hp=2
	necro.cast("M2",target)
	check(battle.allies[0].hp==3 and world.life==world.MAX_LIFE,"Blood Pact missing")
	await start()
	world.cleared = 2
	for index in [6,7,8]:
		necro.talents.append(necro.TRAITS[index][0])
	target = world.foe.position
	var victim = battle.enemies[0]
	victim.body.position = target+Vector3.RIGHT*1.2
	necro.cast("R",target)
	check(necro.fields[0].time==5.2,"Long storm missing")
	battle.infect(victim,5.0)
	battle.hurt(victim,3)
	check(battle.boss.hp==8,"Rupture did not burst")
	battle.infect(battle.boss,5.0)
	world.foe.position = world.player.position+Vector3.FORWARD
	battle.boss.delay = 0
	await frames(23)
	check(battle.boss.delay > 2.5,"Wither did not slow attacks")
	if not failed:
		print("PASS: Necromancer, six direct casts, dock input, no combinations, menus, nine talents, minions, souls and Lich Form")
	quit(1 if failed else 0)
