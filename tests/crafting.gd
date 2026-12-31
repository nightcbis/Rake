extends "res://tests/trade.gd"

const Craft = preload("res://scripts/CraftingCatalog.gd")
const Inventory = preload("res://scripts/Inventory.gd")

func right_click(slot: Control) -> void:
	var point := slot.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.position = point
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func right_click_at(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = point
	event.pressed = true
	root.push_input(event,true)
	await process_frame

func check_materials() -> void:
	var colors := []
	for rank in Catalog.TIERS.size():
		var key: String = Catalog.TIERS[rank]+" Material"
		var hue := Craft.color(key)
		check(hue not in colors,"Two materials have the same color")
		colors.append(hue)
		for slot in Catalog.SPAWN_TYPES:
			for kind in Catalog.SPAWN_TYPES[slot]:
				if rank==3 and Catalog.spawn_pool(slot,kind,rank).is_empty():
					continue
				var id: String = Catalog.unique_at_level(Catalog.spawn_pool(slot,kind,rank).front(),20) if rank==3 else Catalog.random_item_for(slot,kind,rank)
				check(Craft.material_key(id)==key and Catalog.tint(id)==hue,"Wrong material for "+id)
	var legacy := {"Plate Scrap · Rare":2,"Weapon Fragment · Rare":4,"Rare Material":1,
		"Epic Material":1,"shard":3,"moon_shard":2}
	var merged := Craft.restore(legacy)
	check(merged=={"Rare Material":7,"Unique Material":1,"Common Material":3,"moon_shard":2},"Legacy materials lost")
	check(Craft.restore(merged)==merged,"Loading material counts twice changed them")
	check(not Craft.craft("horn_of_thor",merged) and merged==Craft.restore(legacy),"An incomplete recipe consumed materials")

func check_loot_ids() -> void:
	for id in ["loot_2_328","loot_2_0_0_328","loot_4_13_0_0_4294967295"]:
		check(Catalog.ensure_generated(id),"Could not restore "+id)
		check(Catalog.ITEMS[id].level==(13 if id.begins_with("loot_4") else 1),"Incorrect level on "+id)
	for id in ["loot_2_0_21","loot_3_19","loot_1_bad_77","loot_0_1_99_0_7","loot_2_1_0_9_0","loot_0_4294967296"]:
		check(not Catalog.ensure_generated(id),"Invalid loot accepted "+id)
	var stash := {"slots":Stash.initial_slots([0,0,0]),"potions":[0,0,0]}
	var stored := Catalog.random_item_for("Helmet","Chain",2)
	stash.slots[0] = stored
	Catalog.ITEMS.erase(stored)
	check(Stash.valid_slots(stash) and Catalog.gear_type(stored)=="Chain","Stash did not restore generated gear")

func run() -> void:
	Save.legacy_slot = "user://crafting-test-%s.save" % Time.get_ticks_usec()
	check_materials()
	check_loot_ids()
	await start("Mage")
	var w = current_scene
	var ui = w.get_node("GameUI")
	var player = w.player
	var bag: Inventory = player.bag
	player.position = Village.WORKBENCH+Vector3.BACK*2
	await physics_frame
	await physics_frame
	await process_frame
	bag.slots[2] = Inventory.RESERVE
	ui.panels.potion_stacks[2].charges = 4
	var gear := [Catalog.random_item(0),Catalog.random_item(0),Catalog.random_item(0),
		Catalog.random_item(1),Catalog.random_item(1),Catalog.random_item(1),
		Catalog.random_item_for("Weapon","Sword",2),Catalog.random_item_for("Ring","Accessory",2),
		Catalog.random_item_for("Armor","Plate",2),Catalog.unique_at_level("triune_ember",12),Catalog.random_legendary(12)]
	for i in gear.size():
		bag.slots[i+3] = gear[i]
	await click(root.get_camera_3d().unproject_position(Village.TARGETS.Crafting.get_center()))
	var panel = ui.panels.trade.dialog
	check(panel!=null and paused,"The workbench did not open")
	if not panel:
		quit(1)
		return
	for i in 3:
		var stack = ui.panels.potion_stacks[i]
		var slot = panel.slots[i]
		check(slot.flask_kind==stack.kind and slot.count.text=="×%d" % stack.charges,"Wrong potion or count")
		await button(slot)
		check(not panel.salvage.disabled,"Salvage button was disabled before axe mode")
		await right_click(slot)
		check(bag.slots[i]==Inventory.FLASKS[i] and player.get_meta("crafting_resources",{}).is_empty(),"Salvaged a potion")
	for id in Craft.ITEMS:
		check(panel.craft_buttons[id].disabled,"Can craft without materials")
	await button(panel.slots[3])
	check(bag.slots[3]==gear[0] and not panel.salvage.disabled,"Left click should only select gear")
	await button(panel.salvage)
	check(panel.salvage_mode,"Salvage button did not enter axe mode")
	await right_click_at(panel.get_global_rect().position+Vector2(560,560))
	check(not panel.salvage_mode,"Right-click outside item slots did not cancel axe mode")
	await button(panel.salvage)
	for i in range(1,gear.size()):
		await button(panel.slots[i+3])
	await button(panel.slots[3])
	var counts: Dictionary = player.get_meta("crafting_resources",{})
	check(counts=={"Common Material":3,"Uncommon Material":3,"Rare Material":3,"Unique Material":1,"Legendary Material":1},"Incorrect salvage totals")
	for id in Craft.ITEMS:
		check(not panel.craft_buttons[id].disabled,"Recipe failed to unlock "+id)
		await button(panel.craft_buttons[id])
		check(bag.slots.has(id) and panel.craft_buttons[id].disabled,"Recipe did not add a relic to the inventory")
		check(not bag.toggle(id) and bag.slots.has(id),"Relic was incorrectly equippable")
	check(not counts.has("ember_core") and not counts.has("moon_shard") and not counts.has("horn_of_thor"),"Recipe relics remained in the ledger")
	await key(KEY_ESCAPE)
	check(not panel.salvage_mode and ui.panels.trade.dialog==panel,"Esc did not cancel salvage mode")
	await key(KEY_ESCAPE)
	check(ui.panels.trade.dialog==null and not paused,"Esc did not close the table")
	# Simulate a fresh process with no cached rolls in the catalog.
	var drop := Catalog.random_item(2,8)
	var worn := Catalog.random_item_for("Helmet","Cloth",4)
	var original := [Catalog.ITEMS[drop].duplicate(true),Catalog.ITEMS[worn].duplicate(true)]
	bag.slots[3] = drop
	bag.slots[4] = worn
	check(bag.toggle(worn),"Could not equip generated helmet")
	counts["Rare Material"] = 9
	check(Save.write_run(ui)==OK,"Could not save crafting ledger")
	Catalog.ITEMS.erase(drop)
	Catalog.ITEMS.erase(worn)
	var runs := Save.saved_runs()
	check(runs.has("Mage"),"Generated gear hid the saved character")
	if runs.has("Mage"):
		check(Catalog.ITEMS.get(drop)==original[0] and Catalog.ITEMS.get(worn)==original[1],"Rolled gear changed on load")
		await resume("Mage")
		check(current_scene.player.get_meta("crafting_resources",{})==counts,"Crafting counts changed on load")
		current_scene.enter_connected_portal(Court.OUTDOOR)
		await scene_changed
		await physics_frame
		check(current_scene.player.get_meta("crafting_resources",{})==counts,"Crafting counts changed on travel")
		Save.delete_run(runs.Mage)
	if not failed:
		print("PASS: Crafting, materials, potions, recipes, generated gear and save recovery")
	quit(1 if failed else 0)
