extends SceneTree

var failed := false
var world
var hero
var caster

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await physics_frame

func click(button: Button) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func start(who: String) -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	world.get_node("Court").map_id = 0
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	for button in world.find_children("*","Button",true,false):
		if button.text.begins_with(who):
			button.pressed.emit()
			break
	await frames(4)
	hero = world.player
	caster = world.mage if world.mage else world.necromancer
	if caster:
		caster.ui.mana_regen = 0.0
		caster.battle.level = caster.battle.unlocks.size()
		for enemy in caster.battle.enemies:
			enemy.delay = 9999

func test_flasks() -> void:
	var bag = caster.panels
	var slots = bag.flasks
	var hud = caster.hud
	var ui = caster.ui
	check(slots.size()==2 and hud.flask_buttons.size()==2,"Missing flask slots")
	await key(KEY_1)
	await key(KEY_2)
	check(slots[0].charges==5 and slots[1].charges==3,"Full meters consumed charges")
	if world.mage:
		await key(KEY_Q)
		await key(KEY_Q)
	world.life = 1
	ui.mana = 0
	await key(KEY_1)
	check(world.life==26 and ui.mana==0 and slots[0].charges==4,"Wrong health flask")
	check(hud.stats[0].text.contains("26 / 100") and hud.bars[0].value==26,"Flask healing missing from HUD")
	await key(KEY_2)
	check(ui.mana==ui.max_mana*0.25 and slots[1].charges==2,"Wrong mana flask")
	await click(hud.flask_buttons[0])
	check(world.life==51 and slots[0].charges==3 and hud.flask_counts[0].text=="3","HUD charge mismatch")
	if world.mage:
		check(caster.prepared_spell=="Fireball" and caster.casts.is_empty(),"Using a flask disturbed the prepared spell")
	else:
		check(caster.shots.is_empty(),"Flask click launched Bone Spear")
	await key(KEY_I)
	check(paused and bag.inventory_panel.visible,"Inventory did not open")
	await key(KEY_1)
	await key(KEY_2)
	await key(KEY_SPACE)
	check(slots[0].charges==3 and slots[1].charges==2 and hero.travel_cooldown==0,"Hotkeys bypassed menu")
	for b in bag.inventory_panel.find_children("*","Button",true,false):
		if b.text.contains("Mana Potion"):
			check(b.text.contains("25%"),"Bag strength missing")
			await click(b)
			break
	check(ui.mana==ui.max_mana*0.5 and slots[1].charges==1 and hud.flask_counts[1].text=="1","Bag and dock charges differ")
	await key(KEY_ESCAPE)
	world.life = world.MAX_LIFE-0.25
	ui.mana = ui.max_mana-1
	await key(KEY_1)
	await key(KEY_2)
	check(world.life==world.MAX_LIFE and ui.mana==ui.max_mana,"Flask exceeded maximum")
	ui.mana = 0
	await key(KEY_2)
	check(ui.mana==0 and slots[1].charges==0,"Used empty flask")
	world.life = 1.25
	caster.take_hit()
	check(world.life==0.25,"Damage lost quarter life")
	world.restore_life(1.0)
	check(world.life==1.25,"Healing lost quarter life")
	world.life = world.MAX_LIFE

func test_space() -> void:
	var start_pos: Vector3 = hero.position
	Input.action_press("forward")
	await key(KEY_SPACE)
	Input.action_release("forward")
	await frames(3)
	check(not hero.visible and hero.travel_time>0 and hero.position.y<0.05,"Space failed to hide caster or triggered a jump")
	check(hero.travel_end.distance_to(hero.travel_start)>3.95,"Shortened travel on open ground")
	if world.mage:
		check(hero.position==hero.travel_start,"Mage drifted during blink")
	else:
		var cloud = caster.get_child(-1)
		check(cloud.get("spell")=="Mist" and cloud.surface.get_surface_count()==1,"Missing fog effect")
		check(hero.position.z<hero.travel_start.z and hero.position.z>hero.travel_end.z,"Fog did not travel")
	var remaining: float = hero.travel_time
	paused = true
	await frames(5)
	check(hero.travel_time==remaining,"Travel advanced during pause")
	paused = false
	await frames(24)
	check(hero.visible and hero.is_on_floor() and hero.position.z<start_pos.z-3.9,"Travel failed to finish on the ground")
	var end_pos: Vector3 = hero.position
	await key(KEY_SPACE)
	await frames(10)
	check(hero.position.distance_to(end_pos)<0.02 and hero.visible,"Cooldown bypassed")
	await frames(90)
	check(hero.travel_cooldown==0 and caster.hud.travel_status.text=="Ready","Travel failed to recharge")
	var wall: Vector3 = world.get_node("Court")._at(-10)
	hero.position = wall+Vector3.FORWARD*2
	await frames(3)
	Input.action_press("back")
	await key(KEY_SPACE)
	Input.action_release("back")
	await frames(25)
	var wall_gap: float = wall.z-hero.position.z
	check(wall_gap>0.88 and wall_gap<1.2 and hero.visible,"Failed capsule sweep at a cave wall")
	hero.travel_cooldown = 0.0
	# Place the player on the approach to a real locked gate and try to cross.
	var gate = world.get_node("Court").gates[0]
	hero.position = gate.position+Vector3.BACK*2
	await frames(3)
	Input.action_press("forward")
	await key(KEY_SPACE)
	Input.action_release("forward")
	await frames(25)
	var gap: float = hero.position.z-gate.position.z
	check(gap>0.72 and gap<1.1 and hero.visible,"Passed through or stopped too far from a locked gate")
	if world.necromancer:
		caster.souls = 100
		await key(KEY_T)
		hero.travel_cooldown = 0.0
		Input.action_press("back")
		await key(KEY_SPACE)
		Input.action_release("back")
		check(not caster.lich.is_visible_in_tree(),"Lich visible in Mist Form")
		await frames(25)
		check(caster.lich.is_visible_in_tree() and not hero.hero_model.visible,"Mist Form lost the Lich")

func run() -> void:
	for who in ["Mage","Necromancer","Druid"]:
		await start(who)
		check(world.life==100 and world.MAX_LIFE==100 and world.status.text.contains("100 / 100"),who+" base health")
		if caster:
			check(caster.hud.bars[0].max_value==100 and caster.hud.bars[0].value==100,who+" health bar")
			await test_flasks()
			await test_space()
			world.life = 0
			await key(KEY_1)
			check(world.life==0,"Flask revived a defeated player")
		else:
			var panel = world.find_child("LifePanel",true,false)
			check(panel.get_node("ValueLabel").text=="100/100",who+" health counter")
			await key(KEY_SPACE)
			await frames(6)
			check(hero.position.y>0.4,"Jump disabled for another class")
		root.remove_child(world)
		world.free()
		if not failed:
			print("Checked ",who)
	if not failed:
		print("PASS: both flask slots, exact healing and mana, bag, dock, Space movement, fog, pause, gates, Lich Form and Druid jump")
	quit(1 if failed else 0)
