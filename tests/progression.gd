extends SceneTree

const Catalog = preload("res://scripts/SpellCatalog.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func click(where: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = where
		root.push_input(event,true)
		await process_frame

func key(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func verify_level(who: String, active) -> void:
	var battle = active.battle
	var hud = active.hud
	var keys: Array = Catalog.SPELLS.keys() if who=="Mage" else ["Q","E","R","T","M1","M2"]
	keys.append("Space")
	var available := 0
	for id in keys:
		check(battle.level_for(id)>0,who+" missing level for "+id)
		if battle.unlocked(id):
			available += 1
			continue
		if id=="Space":
			check(hud.travel_status.text=="Lv 3",who+" Space label")
		elif who=="Mage":
			check(not active.cast_spell(id,active.arena.foe.position),"Early cast "+id)
		elif who=="Necromancer":
			check(not active.cast(id,active.arena.foe.position),"Early Necromancer "+id)
			check(hud.buttons[id].disabled and hud.costs[id].text=="Lv %d" % battle.level_for(id),"Early Necromancer dock "+id)
		else:
			check(not active.attack(id,active.arena.foe.position),who+" early attack "+id)
			check(hud.buttons[id].disabled and hud.costs[id].text=="Lv %d" % battle.level_for(id),who+" locked dock "+id)
	check(available==battle.level,who+" did not unlock one ability per level")
	check(hud.xp_label.text.begins_with("Level %d " % battle.level),who+" level HUD")
	check(battle.unlocked("M1")==(who!="Mage"),who+" incorrect basic attack availability")
	check(not battle.unlocked("unknown"),"Unrecognised skill allowed")

func check_opening(who: String, active) -> void:
	var world = active.arena
	var battle = active.battle
	var hud = active.hud
	for unit in battle.enemies:
		unit.delay = 9999
	var target := root.get_camera_3d().unproject_position(world.foe.position+Vector3.UP)
	active.ui.mana_regen = 0.0
	if who=="Warrior":
		active.rage = 100
	elif who=="Necromancer":
		active.souls = 100
	# Holding Space at level 1 must neither start movement nor raise a shield.
	var action := "warrior_block" if who=="Warrior" else "caster_move"
	Input.action_press(action)
	await physics_frame
	await physics_frame
	check(not world.player.holding_block() and world.player.travel_cooldown==0,who+" early Space")
	Input.action_release(action)
	verify_level(who,active)
	if who=="Mage":
		active.levels.assign([2,0,0,0])
		check(not active.unlocked("Inferno") and Catalog.stats("Inferno",active.levels).damage==11,"Mastery should buff, never bypass level")
		active.levels.assign([0,0,0,0])
		await key(KEY_E)
		await key(KEY_Q)
		await click(target)
		check(active.fire_time()==0 and active.ui.mana==100 and hud.costs.M1.text=="Lv 2" and hud.buttons.M1.disabled,"Early EQ")
		await click(target,MOUSE_BUTTON_RIGHT)
		await click(target)
		for i in 30:
			await physics_frame
		check(world.enemy_life==40 and active.ui.mana==100 and active.casts.is_empty() and hud.buttons.M1.disabled,"Empty Mage click after clearing elements")
		await key(KEY_Q)
		await key(KEY_Q)
		await click(target)
		for i in 40:
			await physics_frame
		check(world.enemy_life==15 and active.ui.mana==80 and not hud.buttons.M1.disabled and active.prepared_spell=="Fireball","Level 1 QQ Fireball")
	else:
		var button: Button = hud.buttons.Q
		await click(button.get_global_rect().get_center())
		await key(KEY_Q)
		await click(target,MOUSE_BUTTON_RIGHT)
		check(active.ui.mana==active.ui.max_mana,who+" locked action spent mana")
		if who=="Necromancer":
			check(active.souls==100 and battle.allies.is_empty() and active.shots.is_empty(),"Locked summons, shots or soul spending")
		else:
			for id in active.cooldowns:
				check(active.cooldowns[id]==0,who+" locked input triggered "+id)
			if who=="Warrior":
				check(active.rage==100,"Locked attack spent Rage")
		await click(target)
		if who=="Necromancer":
			check(not active.shots.is_empty(),"Level 1 Bone Spear")
		else:
			check(active.cooldowns.M1>0,who+" level 1 M1")

func run() -> void:
	for who in ["Mage","Necromancer","Rogue","Warrior","Druid"]:
		var world = load("res://scenes/Main.tscn").instantiate()
		world.get_node("Court").map_id = 0
		world.get_node("Court").map_seed = 57315
		root.add_child(world)
		current_scene = world
		for option in world.find_children("*","Button",true,false):
			if option.text.begins_with(who):
				option.pressed.emit()
				break
		await process_frame
		await process_frame
		var active = world.active_controller()
		var hud = active.hud
		var battle = active.battle
		check(world.life==100 and hud.bars[0].value==100 and hud.bars[0].max_value==100,who+" did not start at 100 HP")
		check(battle.level==1 and battle.xp==0 and hud.xp_bar.max_value==100 and hud.xp_label.text.contains("0 / 100 XP"),who+" initial level")
		check(hud.unlock_hint.text.contains("Lv 2"),who+" next unlock hint")
		await check_opening(who,active)
		var enemy = battle.enemies[0]
		battle.hurt(enemy,1)
		check(battle.xp==0,who+" XP without a kill")
		battle.hurt(enemy,enemy.hp)
		battle.hurt(enemy,999)
		await process_frame
		await process_frame
		check(battle.xp==5 and hud.xp_bar.value==5,who+" incorrect enemy XP")
		for i in 8:
			battle.hurt(battle.enemies[0],999)
		check(battle.xp==45 and battle.level==1,who+" incorrect regular kill total")
		battle._award_xp(50) # Start the guardian fight 5 XP short of level 2.
		battle.hurt(battle.boss,999)
		await process_frame
		await process_frame
		check(battle.xp==5 and battle.level==2 and hud.xp_bar.value==5 and hud.xp_bar.max_value==140 and hud.xp_label.text.contains("5 / 140 XP"),who+" guardian XP or rollover")
		check(hud.unlock_hint.text.begins_with("Unlocked"),who+" announcement")
		verify_level(who,active)
		if who=="Mage":
			active.prepare("E")
			active.prepare("Q")
			await click(Vector2(640,350))
			check(active.fire_time()>59 and active.ui.mana==60,"EQ did not unlock at level 2")
		elif who=="Necromancer":
			check(not hud.buttons.M2.disabled and hud.costs.M2.text=="9 MP","Blood Drain stayed locked")
		elif who=="Druid":
			check(not hud.buttons.Q.disabled and hud.buttons.M2.disabled,"Wolf Form should unlock before Entangle")
			await key(KEY_Q)
			check(active.wolf_form and hud.titles.M1.text=="Fang","Q did not transform at level 2")
		else:
			check(not hud.buttons.M2.disabled,who+" M2 stayed locked")
		var cap := 13 if who=="Mage" else 7
		for expected in range(3,cap+1):
			var required := 100+(expected-2)*40
			check(battle.xp_per_level==required and hud.xp_bar.max_value==required,who+" incorrect XP cost at level "+str(expected-1))
			battle._award_xp(required-battle.xp-1)
			check(battle.level==expected-1,who+" premature level up")
			battle._award_xp(1)
			await process_frame
			await process_frame
			check(battle.level==expected and battle.xp==0,who+" XP threshold")
			verify_level(who,active)
			if expected==3:
				check(hud.travel_status.text in ["Hold","Ready"],who+" Space did not unlock")
		# Ability announcements end while talent progression continues.
		while hud.shown_level < cap:
			var before: int = hud.shown_level
			hud.unlock_time = 0.001
			await process_frame
			await process_frame
			check(hud.shown_level==before+1 and hud.unlock_hint.text.contains(hud._unlock_text(battle.unlocks[before])),who+" skipped unlock announcement")
			if before==hud.shown_level:
				break
		hud.unlock_time = 0.001
		await process_frame
		await process_frame
		check(hud.unlock_hint.text.contains("talent point" if cap>=10 else "Talents at level 10"),who+" last announcement")
		battle._award_xp(999999)
		await process_frame
		await process_frame
		check(battle.level==battle.MAX_LEVEL and hud.xp_label.text.ends_with("MAX") and hud.xp_bar.ratio==1,who+" cap")
		print(who,"   ",hud.xp_label.text)
		world.queue_free()
		await process_frame
		await physics_frame
	if not failed:
		print("PASS: all five classes earn 5/10 XP, 100/140/180 progression, HUD, rollover and every ability unlock")
	quit(1 if failed else 0)
