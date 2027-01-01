extends SceneTree

const Court = preload("res://scripts/Court.gd")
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
	# New characters only carry potions. Give this save fixture boots to equip.
	var material := "Plate" if who=="Warrior" else ("Leather" if who in ["Rogue","Druid"] else "Cloth")
	# Seed 9 rolls only movement speed, leaving skill costs unchanged.
	var boots := "loot_0_1_3_%d_9" % Save.Inventory.Catalog.RANDOM_MATERIALS.Shoes.find(material)
	check(Save.Inventory.Catalog.ensure_generated(boots),"Invalid boots fixture")
	w.player.bag.slots[2] = boots
	ui.panels.toggle_gear(boots,-1,2)
	ui.panels.flasks[0].charges = 2
	ui.panels.flasks[1].charges = 1
	ui.mana_regen = 0.0
	ui.mana = mini(37,ui.max_mana)
	# Remain within the opening guardian's area.
	w.player.position = Vector3.ZERO if c.dungeon else c.path[1]
	w.player.travel_cooldown = 1.8
	w.life = 62.5
	w.timer = 22.0
	var a = w.active_controller()
	var battle = a.battle
	battle.hurt(battle.enemies[0],999)
	if who!="Necromancer":
		battle.hurt(battle.boss,999)
		if c.dungeon:
			battle.hurt(battle.enemies.filter(func(e): return e.seal==3).front(),999)
			w.player.position = c.dungeon.guardians[3]
		else:
			battle._guard()
			battle.hurt(battle.boss,999)
			w.player.position = c.path[6]
			if who=="Mage" or who=="Warrior":
				battle._guard()
		w.life = 62.5
	battle._award_xp(900) # Reach level 6 so Plague Storm can be saved in flight.
	for unit in battle.enemies:
		unit.delay = 45
	battle.hurt(battle.boss if battle.boss else battle.enemies[0],1)
	battle.level = 10
	check(w.player.passives.take(w.player.passives.start,battle.level),"Starting passive")
	w.player.passives.sync_training(a)
	if who!="Mage":
		var extra: String = a.loadout.catalog.keys()[6]
		check(a.loadout.equip(extra,"T"),who+" could not equip level 8 skill")
		a.cooldowns[extra] = 3.0
	match who:
		"Mage":
			ui.mana = 70
			check(a.cast_spell("Fire Shield",w.player.position),"Could not prepare shield")
			a.prepare("Q")
			a.prepare("Q")
			a.cast_primary(w.player.position+Vector3.FORWARD*2)
			check(a.casts.size()==1,"No Fireball in flight before save")
			a.prepare("Q")
			a.prepare("Q")
		"Necromancer":
			battle.summon("Skeleton",w.player.position)
			battle.allies[0].hp = 3
			battle.infect(battle.enemies[0],4.5)
			a.souls = 83
			a.cast("M1",w.player.position+Vector3.FORWARD*5)
			check(a.cast("R",w.player.position+Vector3.FORWARD*5),"No plague storm before save")
		"Druid":
			a.attack("M1",w.player.position+Vector3.FORWARD*5)
			a.attack("Q",w.player.position)
			a.attack("R",w.player.position)
		"Rogue":
			a.cooldowns.Q = 1.8
			a._poison(battle.enemies[0],4)
			a.attack("M2",w.player.position+Vector3.FORWARD*4)
		"Warrior":
			a.rage = 67
			a.cooldowns.R = 4.5
			a.attack("E",w.player.position)

func run() -> void:
	# Leave the player's real save untouched, even when run from the editor.
	Save.legacy_slot = "user://test-menu-%s.save" % Time.get_ticks_usec()
	var w = Main.instantiate()
	root.add_child(w)
	current_scene = w
	await process_frame
	check(paused and button("Load Game").disabled,"A missing save should disable Load Game")
	await click("New Game")
	for card in w.get_node("GameUI").menu.cards:
		check(is_instance_valid(card.model) and card.model.is_inside_tree() and card.model.find_child("AnimationPlayer",true,false).is_playing(),card.text+" model unavailable")
	await click("Mage")
	check(button("Create").disabled,"Blank name accepted")
	await click("Esc")
	await click("Rogue")
	await escape()
	check(paused and w.get_node("GameUI").menu.selection.visible and Save.saved_runs().is_empty(),"Cancel created a character")
	await escape()
	check(button("New Game")!=null,"Escape did not go back")
	var expected := {}
	for who in Save.CLASSES:
		await click("New Game")
		await click(who)
		var editor: LineEdit = current_scene.get_node("GameUI").menu.name_input
		for letter in "  "+who+"  ":
			var key := InputEventKey.new()
			key.pressed = true
			key.unicode = letter.unicode_at(0)
			root.push_input(key,true)
		await process_frame
		if button("Create").disabled:
			push_error("Cannot confirm entered name "+editor.text)
			quit(1)
			return
		await click("Create")
		w = current_scene
		check(w.player.bag.character_name==who,"Name was not stored")
		var ui = w.get_node("GameUI")
		check(w.get_node("Court").map_id == Court.VILLAGE and w.population.enemies.is_empty(), who+" did not start in the village")
		check(w.player.is_on_floor() and ui.minimap.portal_known and w.get_node("Court").portal.visible, "Missing village floor or portal")
		if ui.chosen_class!=who:
			push_error("Character selection failed for "+who)
			quit(1)
			return
		check(not paused and w.get_node("HUD").visible,"Opening a run did not restore gameplay")
		check(ui.minimap.visible and ui.minimap.mouse_filter==Control.MOUSE_FILTER_IGNORE,who+" inactive or blocking minimap")
		# Combat zones now use clickable roads, independent of waypoint discovery.
		w.enter_connected_portal(4)
		await scene_changed
		await physics_frame
		w = current_scene
		ui = w.get_node("GameUI")
		if w.get_node("Court").map_id not in range(Court.COMBAT_COUNT):
			push_error("Walking through the village portal failed")
			quit(1)
			return
		check(ui.chosen_class == who and w.total_seals() == 0 and w.maps_cleared == 0, "First village trip changed progression")
		setup_run(w,who)
		await physics_frame
		await escape()
		check(not ui.minimap.visible,who+" minimap behind pause menu")
		var bag = ui.panels
		check(paused and bag.pause_panel.visible and button("Exit Game")!=null,who+" pause")
		await click("Exit Game")
		check(paused and bag.leave_prompt.visible and bag.quitting,"Exit skipped confirmation")
		check(bag.leave_message.text=="Do you want to exit Rake?","Unexpected exit confirmation")
		await escape()
		check(paused and bag.pause_frame.visible,"Escape did not cancel exit")
		await click("Main Menu")
		check(bag.leave_message.text=="Do you want to return to the main menu?","Unexpected main menu confirmation")
		await click("Esc")
		check(paused and bag.pause_frame.visible,"Esc button did not return to pause")
		check(ui.autosave_now()==OK,"Could not autosave")
		var data: Dictionary = Save.saved_runs().get(who,{})
		if data.is_empty() or data.hero!=who:
			push_error("Save failed for "+who+" "+bag.save_status.text)
			quit(1)
			return
		check(paused and data.life==62.5,who+" save feedback")
		expected[who] = data
		check(Save.saved_runs().size()==expected.size(),who+" overwrote another character")
		var discovery: PackedByteArray = ui.minimap.explored.duplicate()
		check(discovery==data.get("explored") and discovery[ui.minimap._cell(w.player.position)]!=0,who+" missing saved exploration")
		var path: Array = w.get_node("Court").path.duplicate()
		var galleries: Array = w.get_node("Court").galleries.duplicate()
		var obstacles: Array = w.get_node("Court").map_pillars.duplicate()
		var plots: Array = w.get_node("Court").crop_plots.duplicate()
		await click("Main Menu")
		await click("Continue")
		var menu = current_scene.get_node("GameUI").menu
		check(paused and menu.status.text.begins_with(str(expected.size())) and not button("Load Game").disabled,who+" save summary")
		await click("Load Game")
		check(paused and menu.rows.size()==expected.size(),"Wrong number of saved characters")
		for hero in expected:
			var row := button("Load "+hero)
			if not row:
				continue
			var labels := []
			for label in row.find_children("*","Label",true,false):
				labels.append(label.text)
			check(hero in labels and str(expected[hero].level) in labels and Court.NAMES[expected[hero].map_id] in labels,hero+" incorrect level or map")
		await escape()
		check(menu.home.visible and menu.rows.is_empty(),"Could not leave save list with Escape")
		await click("Load Game")
		await click("Esc")
		check(menu.home.visible,"Back did not return to main menu")
		await click("Load Game")
		await click("Load "+who)
		w = current_scene
		var fresh = w.get_node("Court")
		check(fresh.map_id==data.map_id and fresh.map_seed!=data.map_seed and w.zones.is_empty(),who+" menu load reused a map")
		check(w.cleared==0 and w.player.position.distance_to(fresh.spawn_points[0])<0.2 and w.get_node("GameUI").town_portal.return_map.is_empty(),who+" stale encounter or arrival")
		check(w.player.bag.snapshot()==data.bag and w.population.level==data.level and w.visited_maps==data.visited_maps and w.life==data.life,who+" reset changed hero")
		# Exercise exact snapshot restoration separately from the fresh main-menu load.
		set_meta("rake_resume",data)
		reload_current_scene()
		await scene_changed
		w = current_scene
		ui = w.get_node("GameUI")
		var c = w.get_node("Court")
		var a = w.active_controller()
		check(ui.chosen_class==who and not paused,who+" failed to load")
		check(ui.minimap.visible and ui.minimap.explored==discovery,who+" lost exploration after loading")
		check(c.map_id==data.map_id and c.map_seed==data.map_seed and c.path==path and c.galleries==galleries,who+" map layout changed")
		check(c.map_pillars==obstacles and c.crop_plots==plots,who+" scenery moved on reload")
		check(w.player.position.distance_to(data.position)<0.05 and w.life==62.5 and w.guarding==data.guarding and w.cleared==data.cleared and w.enemy_life==data.enemy_life,who+" fight state")
		check(c.gates.is_empty() or w.cleared==0 or not is_instance_valid(c.gates[0]),who+" cleared seal blocked")
		check(not w.player.bag.equipped_in("Shoes").is_empty() and w.player.bag.worn==data.bag.worn and ui.panels.flasks[0].charges==2 and ui.panels.flasks[1].charges==1,who+" inventory")
		check(absf(ui.mana-data.mana)<1 and w.player.travel_cooldown>1,who+" resource or cooldown")
		check(w.population.level==data.level and w.population.xp==data.xp and w.population.guardians_defeated==data.guardians,who+" progression")
		if who!="Mage":
			var extra: String = a.loadout.catalog.keys()[6]
			check(a.loadout.skill_for("T")==extra and a.cooldowns[extra]>0,who+" lost equipped skill or cooldown")
		if a:
			check(a.battle.enemies.size()==data.enemies.size() and (a.battle.boss!=null)==data.guarding,who+" changed survivors")
			for i in a.battle.enemies.size():
				check(a.battle.enemies[i].hp==data.enemies[i].hp,who+" changed enemy HP")
		match who:
			"Mage":
				check(a.casts.size()==1 and data.actions.size()==1,"Missing Fireball after load %d %d" % [a.casts.size(),data.actions.size()])
				check(a.levels[0]==1 and a.prepared_spell=="Fireball" and a.fire_time()>59,"Mage shield, recipe or talent")
			"Necromancer":
				check(a.shots.size()==1 and a.fields.size()==1 and a.battle.allies.size()==1 and a.battle.allies[0].hp==3 and a.knows("Legion") and a.souls==83,"Minion or souls")
				check(a.battle.corpses.size()==1 and a.battle.loot.size()==1 and a.battle.enemies[0].plague>0,"Remains or plague")
			"Rogue":
				check(a.shots.size()==1 and a.poisons.size()==1 and a.ranks[0]==1 and a.cooldowns.Q>0,"Rogue poison or cooldown")
			"Warrior":
				check(a.strikes.size()==1 and a.rage==37 and a.cooldowns.R>0 and a.ranks[0]==1,"Warrior Rage or cooldown")
			"Druid":
				check(a.wolf_form and a.wolf.visible and not a.human.visible and a.hud.titles.M1.text=="Fang","Druid form")
				check(a.shots.size()==1 and a.ranks[0]==1 and a.bark_time>7 and a.cooldowns.Q>0,"Druid combat state")
		await escape()
		await click("Esc")
		check(not paused,who+" cannot resume after loading")
		for i in 45:
			await physics_frame
		match who:
			"Mage": check(a.casts.is_empty() and a.fire_time()>57,"Fireball or shield stopped after loading")
			"Necromancer": check(a.shots.is_empty() and a.fields.size()==1,"Spear or storm stopped after loading")
			"Warrior": check(a.strikes.is_empty(),"Ground Slam stopped after loading")
			"Druid": check(a.shots.is_empty() and a.bark_time>6,"Druid stopped after loading")
			"Rogue": check(a.shots.is_empty(),"Knife stopped after loading")
		w.damage_player(10000)
		await escape()
		check(paused and ui.panels.has_node("Defeat"),who+" missing respawn choice")
		reload_current_scene()
		await scene_changed
		print("Checked ",who)
	# Combat can autosave after loading. Compare against the slot just before creating the second Mage.
	var first_mage: Dictionary = Save.saved_runs().Mage
	await click("New Game")
	await click("Mage")
	var name_field: LineEdit = current_scene.get_node("GameUI").menu.name_input
	name_field.text = "Mira"
	name_field.text_submitted.emit(name_field.text)
	await process_frame
	var second = current_scene.get_node("GameUI")
	check(second.character_slot==2 and Save.write_run(second)==OK,"Second Mage slot")
	current_scene.enter_connected_portal(Court.OUTDOOR)
	await scene_changed
	second = current_scene.get_node("GameUI")
	check(second.character_slot==2 and current_scene.player.bag.character_name=="Mira","Portal lost identity")
	current_scene.player.bag.character_name = "Sol"
	await escape()
	await click("Main Menu")
	await click("Continue")
	await click("Load Game")
	var list = current_scene.get_node("GameUI").menu
	check(list.rows.size()==6 and Save.saved_runs().Mage==first_mage,"First Mage overwritten")
	list.rows.back().grab_focus()
	await process_frame
	await process_frame
	check(list.rows.back().get_parent().get_parent().scroll_vertical>0,"Sixth save not scrollable")
	await click("Load Mage-2")
	check(current_scene.player.bag.character_name=="Sol" and current_scene.get_node("GameUI").character_slot==2,"Loaded wrong Mage")
	await escape()
	await click("Main Menu")
	await click("Continue")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for("Mage-2")))
	# Continue an earlier class after all the others have been saved. Simulate
	# an original single-slot Mage save and check precedence after saving again.
	# Combat can autosave after loading. Compare other slots immediately before and after the overwrite.
	var before_overwrite := Save.saved_runs()
	var old := ProjectSettings.globalize_path(Save.legacy_slot)
	var mage := ProjectSettings.globalize_path(Save.slot_for("Mage"))
	check(DirAccess.rename_absolute(mage,old)==OK,"Set up original save")
	await click("Load Game")
	await click("Load Mage")
	w = current_scene
	check(w.get_node("GameUI").chosen_class=="Mage" and w.life==62.5,"Original save did not load from list")
	w.life = 45
	await escape()
	check(w.get_node("GameUI").autosave_now()==OK,"Could not autosave")
	var runs := Save.saved_runs()
	check(runs.size()==Save.CLASSES.size() and runs.Mage.life==45,"Duplicate entry or stale save after overwriting Mage")
	for hero in expected:
		if hero!="Mage":
			check(runs[hero]==before_overwrite[hero],hero+" changed when resaving Mage")
	var file := FileAccess.open(Save.slot_for("Rogue"),FileAccess.WRITE)
	file.store_string("incomplete")
	file.close()
	await click("Main Menu")
	await click("Continue")
	await click("Load Game")
	runs = Save.saved_runs()
	check(not runs.has("Rogue") and runs.size()==4 and current_scene.get_node("GameUI").menu.rows.size()==4,"Damaged file affected other characters")
	await click("Load Mage")
	check(current_scene.life==45,"Loaded old Mage over newer class-specific save")
	for hero in Save.CLASSES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for(hero)))
	DirAccess.remove_absolute(old)
	if not failed:
		print("PASS: class slots, list, levels, maps, Back, original save, overwrite, damaged file isolation and game state")
	quit(1 if failed else 0)
