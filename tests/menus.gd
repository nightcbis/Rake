extends SceneTree

const Save = preload("res://scripts/RunSave.gd")
const Main = preload("res://scenes/Main.tscn")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func button(title: String) -> Button:
	for b in current_scene.find_children("*","Button",true,false):
		if b.text==title and b.is_visible_in_tree():
			return b
	check(false,"Missing button "+title)
	return null

func click(title: String) -> void:
	var b := button(title)
	if not b:
		return
	var point := b.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	await process_frame

func escape() -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = KEY_ESCAPE
		root.push_input(e,true)
		await process_frame

func setup_run(w, who: String) -> void:
	var ui = w.get_node("GameUI")
	var c = w.get_node("Court")
	ui.panels.equip_boots()
	ui.panels.flasks[0].charges = 2
	ui.panels.flasks[1].charges = 1
	ui.mana_regen = 0.0
	ui.mana = mini(37,ui.max_mana)
	# Remain inside the opening encounter, which despawns at z < -14.
	w.player.position = c.path[1]
	w.player.travel_cooldown = 1.8
	w.life = 62.5
	w.timer = 22.0
	var a = w.active_controller()
	if not a:
		w.enemy_life = 2
		ui.panels.learned.append("Fire I")
		return
	var battle = a.battle
	battle.hurt(battle.enemies[0],999)
	if who!="Necromancer":
		battle.hurt(battle.boss,999)
		w.cleared = 1
		c.gates[0].queue_free()
		w.player.position = c.path[6]
		if who=="Mage" or who=="Warrior":
			w.foe.position = c.path[10]
			w.enemy_life = w.guardian_max_life
			w.guarding = true
			battle._guard()
	battle._award_xp(battle.xp_per_level*5)
	for unit in battle.enemies:
		unit.delay = 45
	battle.hurt(battle.boss if battle.boss else battle.enemies[0],1)
	match who:
		"Mage":
			a.learn(0)
			check(a.cast_spell("Fire Shield",w.player.position),"Could not prepare shield")
			a._arcane_bolt(c._at(6*c.stride+3))
			check(a.casts.size()==1,"No bolt in flight before save")
			a.prepare("Q")
			a.prepare("Q")
		"Necromancer":
			a.learn(0)
			a.raise_skeleton(w.player.position)
			battle.allies[0].hp = 3
			battle.infect(battle.enemies[0],4.5)
			a.souls = 83
			a.cast("M1",w.player.position+Vector3.FORWARD*5)
			check(a.cast("R",w.player.position+Vector3.FORWARD*5),"No plague storm before save")
		"Rogue":
			a.learn(0,0)
			a.cooldowns.Q = 1.8
			a._poison(battle.enemies[0],4)
			a.attack("M2",w.player.position+Vector3.FORWARD*4)
		"Warrior":
			a.learn(0,0)
			a.rage = 67
			a.cooldowns.R = 4.5
			a.attack("E",w.player.position)

func run() -> void:
	# Leave the player's real save untouched, even when run from the editor.
	Save.slot = "user://test-menu-%s.save" % Time.get_ticks_usec()
	var w = Main.instantiate()
	root.add_child(w)
	current_scene = w
	await process_frame
	check(paused and button("Load Game").disabled,"A missing save should disable Load Game")
	await click("New Game")
	for card in w.get_node("GameUI").menu.cards:
		check(is_instance_valid(card.model) and card.model.is_inside_tree() and card.model.find_child("AnimationPlayer",true,false).is_playing(),card.text+" model unavailable")
	await escape()
	check(button("New Game")!=null,"Escape did not go back")
	for who in Save.CLASSES:
		await click("New Game")
		await click(who)
		w = current_scene
		var ui = w.get_node("GameUI")
		if ui.chosen_class!=who:
			push_error("Character selection failed for "+who)
			quit(1)
			return
		check(not paused and w.get_node("HUD").visible,"Opening a run did not restore gameplay")
		check(ui.minimap.visible and ui.minimap.mouse_filter==Control.MOUSE_FILTER_IGNORE,who+" inactive or blocking minimap")
		setup_run(w,who)
		await physics_frame
		await escape()
		check(not ui.minimap.visible,who+" minimap behind pause menu")
		var bag = ui.panels
		check(paused and bag.pause_panel.visible and button("Exit Game")!=null,who+" pause")
		check(button("Exit Game").pressed.is_connected(quit),"Exit Game not connected to quit")
		await click("Save Game")
		var data := Save.read_run()
		if data.is_empty() or data.hero!=who:
			push_error("Save failed for "+who+" "+bag.save_status.text)
			quit(1)
			return
		check(paused and bag.save_status.text=="Game saved" and data.life==62.5,who+" save feedback")
		var discovery: PackedByteArray = ui.minimap.explored.duplicate()
		check(discovery==data.get("explored") and discovery[ui.minimap._cell(w.player.position)]!=0,who+" missing saved exploration")
		var path: Array = w.get_node("Court").path.duplicate()
		var galleries: Array = w.get_node("Court").galleries.duplicate()
		await click("Main Menu")
		check(paused and current_scene.get_node("GameUI").menu.status.text.contains(who) and not button("Load Game").disabled,who+" save summary")
		await click("Load Game")
		w = current_scene
		ui = w.get_node("GameUI")
		var c = w.get_node("Court")
		var a = w.active_controller()
		check(ui.chosen_class==who and not paused,who+" failed to load")
		check(ui.minimap.visible and ui.minimap.explored==discovery,who+" lost exploration after loading")
		check(c.map_id==data.map_id and c.map_seed==data.map_seed and c.path==path and c.galleries==galleries,who+" cave layout changed")
		check(w.player.position.distance_to(data.position)<0.05 and w.life==62.5 and w.guarding==data.guarding and w.cleared==data.cleared and w.enemy_life==data.enemy_life,who+" fight state")
		check(w.cleared==0 or not is_instance_valid(c.gates[0]),who+" cleared seal blocked")
		check(ui.panels.equipped and w.player.speed==7 and ui.panels.flasks[0].charges==2 and ui.panels.flasks[1].charges==1,who+" inventory")
		check(absf(ui.mana-data.mana)<1 and w.player.travel_cooldown>1,who+" resource or cooldown")
		if a:
			check(a.battle.level==data.level and a.battle.xp==data.xp and a.battle.guardians_defeated==data.guardians,who+" progression")
			check(a.battle.enemies.size()==data.enemies.size() and (a.battle.boss!=null)==data.guarding,who+" changed survivors")
			for i in a.battle.enemies.size():
				check(a.battle.enemies[i].hp==data.enemies[i].hp,who+" changed enemy HP")
		match who:
			"Mage":
				check(a.casts.size()==1 and data.actions.size()==1,"Missing bolt after load %d %d" % [a.casts.size(),data.actions.size()])
				check(a.levels[0]==1 and a.prepared_spell=="Fireball" and a.fire_time()>59,"Mage shield, recipe or talent")
			"Necromancer":
				check(a.shots.size()==1 and a.fields.size()==1 and a.battle.allies.size()==1 and a.battle.allies[0].hp==3 and a.knows("Legion") and a.souls==83,"Minion or souls")
				check(a.battle.corpses.size()==1 and a.battle.loot.size()==1 and a.battle.enemies[0].plague>0,"Remains or plague")
			"Rogue":
				check(a.shots.size()==1 and a.poisons.size()==1 and a.ranks[0]==1 and a.cooldowns.Q>0,"Rogue poison or cooldown")
			"Warrior":
				check(a.strikes.size()==1 and a.rage==37 and a.cooldowns.R>0 and a.ranks[0]==1,"Warrior Rage or cooldown")
			"Druid":
				check("Fire I" in ui.panels.learned,"Druid tree")
		await escape()
		await click("Esc   ·   Close")
		check(not paused,who+" cannot resume after loading")
		for i in 45:
			await physics_frame
		match who:
			"Mage": check(a.casts.is_empty() and a.fire_time()>57,"Bolt or shield stopped after loading")
			"Necromancer": check(a.shots.is_empty() and a.fields.size()==1,"Spear or storm stopped after loading")
			"Warrior": check(a.strikes.is_empty(),"Ground Slam stopped after loading")
			"Rogue": check(a.shots.is_empty(),"Knife stopped after loading")
		w.life = 0
		w._refresh()
		await escape()
		check(button("Save Game").disabled,who+" defeat overwrites save")
		await click("Main Menu")
		print("Checked ",who)
	var file := FileAccess.open(Save.slot,FileAccess.WRITE)
	file.store_string("incomplete")
	file.close()
	check(Save.read_run().is_empty(),"Corrupted file accepted")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot))
	if not failed:
		print("PASS: character models, menu buttons, save overwrite, load, map, inventory, all classes and defeat")
	quit(1 if failed else 0)
