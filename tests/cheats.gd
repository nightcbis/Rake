extends "res://tests/menus.gd"

const Items = preload("res://scripts/ItemCatalog.gd")

func run() -> void:
	Save.legacy_slot = "user://test-cheats-%s.save" % Time.get_ticks_usec()
	var w = Main.instantiate()
	w.get_node("Court").map_id = Court.VILLAGE
	root.add_child(w)
	current_scene = w
	var ui = w.get_node("GameUI")
	ui.choose("Mage")
	await process_frame
	await escape()
	await click("Cheats")
	var panel = ui.panels.cheats
	var battle = w.population
	check(paused and panel.is_visible_in_tree() and panel.down.disabled,"Open Cheats at level one")
	var gold: int = w.player.gold
	panel.amount.text = "-3"
	await click("Add gold")
	check(w.player.gold==gold,"Negative gold accepted")
	panel.amount.text = "1234"
	await click("Add gold")
	check(w.player.gold==gold+1234,"Gold did not reach player")
	for i in 9:
		panel.up.pressed.emit()
	var skills = w.player.passives
	check(battle.level==10 and skills.take(skills.start,10),"Talent unlock at level ten")
	skills.sync_training(w.active_controller())
	await click("Level down")
	check(battle.level==9 and skills.chosen.is_empty() and w.mage.levels[0]==0,"Excess talent after level down")
	battle.level = battle.MAX_LEVEL-1
	await click("Level up")
	check(panel.up.disabled and battle.level==battle.MAX_LEVEL and battle.xp==0,"Level cap")
	var bag = w.player.bag
	var combinations := 0
	for i in panel.item_type.item_count:
		panel.item_type.select(i)
		var choice: Array = panel.item_type.get_selected_metadata()
		if choice[0]=="Potion":
			panel.item_type.item_selected.emit(i)
			var stack = ui.panels.potion_stacks[choice[1]]
			var before: int = stack.charges
			await click("Spawn item")
			check(stack.charges==before+1 and panel.rarity.disabled,"Potion stack "+stack.title())
			continue
		for rank in Items.TIERS.size():
			panel.rarity.select(rank)
			panel.rarity.item_selected.emit(rank)
			var id: String = panel.preview.item
			check(Items.ITEMS[id].slot==choice[0] and Items.gear_type(id)==choice[1] and Items.tier(id)==rank,"Wrong gear "+id)
			check(not id.begins_with("test_") or id not in Items.stock(),"Test item in market or loot")
			panel.spawn_button.pressed.emit()
			check(bag.slots[2]==id and Save.Inventory.valid(bag.snapshot()),"Wrong item in backpack "+id)
			bag.slots[2] = ""
			combinations += 1
	check(combinations==110,"Missing type or rarity")
	panel.item_type.select(0)
	panel.item_type.item_selected.emit(0)
	for i in bag.slots.count(""):
		panel.spawn_button.pressed.emit()
	check(panel.spawn_button.disabled,"Full backpack")
	check(Save.write_run(ui)==OK and Save.saved_runs().Mage.bag==bag.snapshot(),"Spawned gear failed to save")
	await escape()
	check(paused and ui.panels.pause_frame.is_visible_in_tree(),"Back to pause menu")
	await click("Main Menu")
	await click("Don't Save")
	await click("Load Game")
	await click("Load Mage")
	check(current_scene.player.gold==gold+1234 and current_scene.population.level==Save.Passives.MAX_LEVEL,"Cheat progress failed to load")
	await escape()
	await click("Main Menu")
	await click("Don't Save")
	await test_delete()
	await test_other_classes()
	if not failed:
		print("PASS: gold, level bounds, talents, %d gear combinations, potions, save/load and confirmed character deletion" % combinations)
	quit(1 if failed else 0)

func test_delete() -> void:
	var first: Dictionary = Save.saved_runs().Mage
	var second := first.duplicate(true)
	second.slot = 2
	second.bag.name = "Sol"
	check(Save._write_file(Save.slot_for("Mage-2"),second)==OK,"Set up second character")
	check(Save._write_file(Save.legacy_slot,first)==OK,"Set up legacy copy")
	var stash := Save.read_stash()
	stash.gold = 500
	stash.pending = second
	check(Save._write_file(Save.stash_path(),stash)==OK,"Set up pending stash transfer")
	await click("Load Game")
	var menu = current_scene.get_node("GameUI").menu
	await click("Delete")
	check(menu.delete_prompt!=null and root.gui_get_focus_owner()==button("No"),"Delete must ask first and focus No")
	await click("No")
	await click("Delete")
	await escape()
	check(menu.delete_prompt==null and menu.rows.size()==2 and Save.saved_runs().Mage==first,"Cancel deleted the character")
	# A replaced save must not be deleted using a stale confirmation.
	await click("Delete")
	var replacement := first.duplicate(true)
	replacement.bag.name = "New hero"
	check(Save._write_file(Save.slot_for("Mage"),replacement)==OK,"Set up changed save")
	await click("Yes")
	check(Save.saved_runs().Mage==replacement,"Deleted a changed save")
	await click("Back")
	await click("Load Game")
	await click("Delete")
	await click("Yes")
	var remaining := Save.saved_runs()
	check(remaining.size()==1 and remaining.get("Mage-2")==second and menu.rows.size()==1,"Wrong character deleted or legacy save returned")
	check(Save.read_stash()==stash,"Unrelated pending transfer changed")
	await click("Delete")
	await click("Yes")
	check(Save.saved_runs().is_empty() and button("Load Game").disabled,"Final character still listed")
	stash.erase("pending")
	check(Save.read_stash()==stash,"Deleting pending character disturbed stash")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.stash_path()))

func test_other_classes() -> void:
	for hero in Save.CLASSES:
		if hero=="Mage":
			continue
		var w = current_scene
		var ui = w.get_node("GameUI")
		ui.choose(hero)
		await process_frame
		await escape()
		await click("Cheats")
		var panel = ui.panels.cheats
		for i in 9:
			panel.up.pressed.emit()
		var skills = w.player.passives
		check(skills.take(skills.start,10),hero+" cannot spend a talent")
		skills.sync_training(w.active_controller())
		await click("Level down")
		check(w.population.level==9 and skills.chosen.is_empty() and w.active_controller().hud.xp_label.text.begins_with("Level 9"),hero+" level or HUD")
		await escape()
		await click("Main Menu")
		await click("Don't Save")
