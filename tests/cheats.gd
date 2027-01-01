extends "res://tests/menus.gd"

const Items = preload("res://scripts/ItemCatalog.gd")

const WEARABLE := {
	"Mage":["Cloth","Staff"],"Necromancer":["Cloth","Scythe"],
	"Warrior":["Plate","Chain","Sword"],"Druid":["Leather","Staff"],"Rogue":["Leather","Knife"]
}
var combinations := 0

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
	w.player.set_meta("crafting_resources",{"Red Particle":7,"Rare Material":2})
	var initial: Dictionary = w.player.bag.snapshot()
	for i in 2:
		await click("Gem particles   +100 each")
		var counts: Dictionary = Save.saved_runs().Mage.crafting_resources
		for color in Items.Gems.COLORS:
			check(counts[Items.Gems.particle(color)]==100*(i+1)+(7 if color=="Red" else 0),"Wrong "+color+" particle balance")
		check(counts["Rare Material"]==2 and initial==w.player.bag.snapshot(),"Particle cheat changed other materials or items")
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
	await click("Unlock map")
	check(w.waypoint_destinations()==[0],"Specific map unlock")
	await click("Unlock all maps")
	check(w.waypoint_destinations()==range(Court.COMBAT_COUNT),"Unlock all maps in town")
	await test_items(panel,"Mage")
	panel.item_type.select(0)
	panel.item_type.item_selected.emit(0)
	for i in bag.slots.count(""):
		panel.spawn_button.pressed.emit()
	check(panel.spawn_button.disabled,"Full backpack")
	check(Save.write_run(ui)==OK and Save.saved_runs().Mage.bag==bag.snapshot(),"Spawned gear failed to save")
	await escape()
	check(paused and ui.panels.pause_frame.is_visible_in_tree(),"Back to pause menu")
	await click("Main Menu")
	await click("Continue")
	await click("Load Game")
	await click("Load Mage")
	check(current_scene.player.gold==gold+1234 and current_scene.population.level==Save.Passives.MAX_LEVEL,"Cheat progress failed to load")
	check(current_scene.player.get_meta("crafting_resources")["Red Particle"]==207,"Particle cheat did not survive reload")
	await escape()
	await click("Main Menu")
	await click("Continue")
	await test_delete()
	await test_other_classes()
	if not failed:
		print("PASS: gold, gem particles, level bounds, talents, %d gear combinations, potions, save/load and confirmed character deletion" % combinations)
	quit(1 if failed else 0)

func test_items(panel, hero: String) -> void:
	var bag = current_scene.player.bag
	var battle = current_scene.population
	var offered := []
	var potions := []
	for i in panel.item_type.item_count:
		panel.item_type.select(i)
		var choice: Array = panel.item_type.get_selected_metadata()
		if choice[0]=="Potion":
			panel.item_type.item_selected.emit(i)
			check_effect(panel,hero)
			var stack = panel.panels.potion_stacks[choice[1]]
			potions.append(stack.title())
			var before: int = stack.charges
			await click("Spawn item")
			check(stack.charges==before+1 and panel.rarity.disabled and panel.randomize_button.disabled,"Potion stack "+stack.title())
			continue
		offered.append(choice)
		for rank in Items.TIERS.size():
			panel.rarity.select(rank)
			panel.rarity.item_selected.emit(rank)
			check_effect(panel,hero)
			var id: String = panel.preview.item
			combinations += 1
			var variants := Items.spawn_pool(choice[0],choice[1],rank)
			if rank==3 and variants.is_empty():
				check(id=="" and panel.spawn_button.disabled and panel.randomize_button.disabled,"Missing Unique must be disabled")
				check(panel.missing_icon.is_visible_in_tree() and panel.title.text=="No uniques exist for this slot" and panel.detail.text=="","Missing Unique state")
				continue
			check(not panel.missing_icon.visible and not panel.spawn_button.disabled,"Stale missing Unique state")
			check(panel.randomize_button.disabled==(rank==3 and variants.size()==1),"Wrong Randomize state "+id)
			if rank==3:
				check(id.begins_with("unique_") and Items.ITEMS[id].has("skill_modifier"),"Placeholder Unique offered")
				if variants.size()>1:
					check(Items.SKILLS[Items.ITEMS[id].skill][0]==hero,"Class variant not shown first")
			if not panel.randomize_button.disabled:
				var previous := id
				var snapshot: Dictionary = bag.snapshot()
				if i==0:
					await click("Randomize")
				else:
					panel.randomize_button.pressed.emit()
				check_effect(panel,hero)
				id = panel.preview.item
				check(id!=previous and bag.snapshot()==snapshot,"Reroll failed or spawned an item")
				check(panel.item_type.selected==i and panel.rarity.selected==rank,"Reroll changed selection")
				if rank!=3:
					check(not Items.ITEMS.has(previous),"Discarded roll still cached")
			check(Items.ITEMS[id].level==battle.level and Items.can_wear(id,hero),"Unusable gear "+id)
			check(Items.ITEMS[id].slot==choice[0] and Items.gear_type(id)==choice[1] and Items.tier(id)==rank,"Wrong gear "+id)
			check(panel.detail.position.x+panel.detail.get_minimum_size().x<panel.randomize_button.position.x,"Stats overlap buttons for "+id)
			for key in Items.ITEMS[id].mods:
				check(panel.detail.text.contains(Items.describe(id,key,hero)),"Missing preview stat "+key)
			panel.spawn_button.pressed.emit()
			check_effect(panel,hero)
			check(bag.slots[2]==id and Items.ITEMS.has(id) and Save.Inventory.valid(bag.snapshot()),"Wrong item in backpack "+id)
			bag.slots[2] = ""
	var expected := []
	for slot in Items.SPAWN_TYPES:
		for kind in Items.SPAWN_TYPES[slot]:
			if kind=="Accessory" or kind in WEARABLE[hero]:
				expected.append([slot,kind])
	check(offered==expected,hero+" type filters")
	check(potions==["Health Potion","Rage Potion" if hero=="Warrior" else "Mana Potion"],hero+" potion filters")

func check_effect(panel, hero: String) -> void:
	var id: String = panel.preview.item
	var expected := Items.modifier_text(id,hero) if Items.ITEMS.has(id) else ""
	check(panel.effect.text==expected and panel.effect.is_visible_in_tree()==(expected!=""),"Incorrect Unique effect for "+id)
	if id.ends_with("_threefold_agony"):
		check(panel.effect.text=="Fire three piercing spears in a fan.","Threefold Agony effect missing")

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
	check(menu.delete_prompt!=null and root.gui_get_focus_owner()==button("Esc"),"Delete must ask first and focus Esc")
	await click("Esc")
	await click("Delete")
	await escape()
	check(menu.delete_prompt==null and menu.rows.size()==2 and Save.saved_runs().Mage==first,"Cancel deleted the character")
	# A replaced save must not be deleted using a stale confirmation.
	await click("Delete")
	var replacement := first.duplicate(true)
	replacement.bag.name = "New hero"
	check(Save._write_file(Save.slot_for("Mage"),replacement)==OK,"Set up changed save")
	await click("Delete character")
	check(Save.saved_runs().Mage==replacement,"Deleted a changed save")
	await click("Esc")
	await click("Load Game")
	await click("Delete")
	await click("Delete character")
	var remaining := Save.saved_runs()
	check(remaining.size()==1 and remaining.get("Mage-2")==second and menu.rows.size()==1,"Wrong character deleted or legacy save returned")
	check(Save.read_stash()==stash,"Unrelated pending transfer changed")
	await click("Delete")
	await click("Delete character")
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
		await test_items(panel,hero)
		for i in 9:
			panel.up.pressed.emit()
		var skills = w.player.passives
		check(skills.take(skills.start,10),hero+" cannot spend a talent")
		skills.sync_training(w.active_controller())
		await click("Level down")
		check(w.population.level==9 and skills.chosen.is_empty() and w.active_controller().hud.xp_label.text.begins_with("Level 9"),hero+" level or HUD")
		await escape()
		await click("Main Menu")
		await click("Continue")
