extends "res://tests/trade.gd"

func run() -> void:
	Save.legacy_slot = "user://test-scaling-%s.save" % Time.get_ticks_usec()
	check_rolls()
	await check_equipment()
	await check_class_damage()
	if not failed:
		print("PASS: item level scaling, drops, shop, combat, tooltips and save/load")
	quit(1 if failed else 0)

func check_class_damage() -> void:
	var weapons := {"Mage":"Staff","Druid":"Staff","Necromancer":"Scythe","Warrior":"Sword","Rogue":"Knife"}
	for who in weapons:
		await start(who,0)
		var battle = current_scene.population
		var bag = current_scene.player.bag
		var panel = current_scene.get_node("GameUI").panels.inventory_panel
		panel.refresh()
		var base := int(panel.values[2].text)
		var weapon: Dictionary = Catalog.ITEMS.threefold_agony.duplicate(true)
		weapon.type = weapons[who]
		weapon.mods = Catalog._scaled_mods({"damage":7},1,weapon.type)
		weapon.erase("skill")
		weapon.erase("skill_modifier")
		Catalog.ITEMS["test_weapon"] = weapon
		bag.slots[2] = "test_weapon"
		check(bag.toggle("test_weapon",-1,2,who),"Equip test weapon for "+who)
		panel.refresh()
		check(int(panel.values[2].text)==base+7,who+" inventory weapon bonus")
		var before: float = battle.boss.hp
		battle.hurt(battle.boss,10)
		check(battle.boss.hp==before-17 and current_scene.enemy_life==before-17,who+" weapon damage")
		bag.toggle("test_weapon")
		bag.slots[2] = ""
		Catalog.ITEMS.erase("test_weapon")

func check_rolls() -> void:
	var base := {"armor":8,"damage":8}
	for kind in ["Cloth","Leather","Chain","Plate"]:
		var i := ["Cloth","Leather","Chain","Plate"].find(kind)
		var stats := Catalog._scaled_mods(base,1,kind)
		check(stats.armor==6+2*i and stats.damage==12-2*i,kind+" material scaling")
	check(Catalog._scaled_mods(base,1,"Staff")==base,"Material scaling affected weapons")
	check(Catalog._scaled_mods(base,51,"Cloth").damage==24,"Damage level scaling")
	check(Catalog.ITEMS.iron_encore.mods.armor==21,"Base unique armor")
	# Change only the level in the same seeded roll, including targeted cheat IDs.
	for rank in [0,1,2,4]:
		for suffix in ["37","0_3_37"]:
			var low := "loot_%d_1_%s" % [rank,suffix]
			var high := "loot_%d_51_%s" % [rank,suffix]
			check(Catalog.ensure_generated(low) and Catalog.ensure_generated(high),"Invalid seeded ID")
			var first: Dictionary = Catalog.ITEMS[low]
			var last: Dictionary = Catalog.ITEMS[high]
			check(first.name==last.name and first.slot==last.slot and first.type==last.type,"Level changed item identity")
			check(first.mods.keys()==last.mods.keys(),"Level changed affix selection")
			for key in first.mods:
				check(last.mods[key]>first.mods[key],"No growth for "+key)
			check_reload(high)
	var ember := Catalog.unique_at_level("triune_ember",21)
	check(Catalog.ITEMS[ember].mods=={"damage":20,"health":22,"resource_reduction":2,"Fireball":14},"Incorrect level 21 stats")
	check(Catalog.ITEMS.triune_ember.mods.damage==14 and Catalog.ITEMS[ember].skill_modifier=="triple_fireball","Corrupted design")
	var max_hood := Catalog.unique_at_level("forecast_rot",Save.Passives.MAX_LEVEL)
	var max_boots := Catalog.unique_at_level("second_windfall",Save.Passives.MAX_LEVEL)
	check(Catalog.ITEMS[max_boots].mods.speed==2 and Catalog.ITEMS[max_hood].mods.resource_reduction==3,"Utility caps")
	for rank in Catalog.TIERS.size():
		var roll: int = [99,20,10,2,1][rank]
		var item := FixedLoot.new([1,roll]).roll(-1,5,false,60)
		check(Catalog.tier(item)==rank and Catalog.ITEMS[item].level in range(58,63),"Loot level or rarity")
		check_reload(item)
	for id in Catalog.market_stock(53):
		check(Catalog.ITEMS[id].level==51,"Merchant level")
		check_reload(id)

func check_reload(id: String) -> void:
	var record: Dictionary = Catalog.ITEMS[id].duplicate(true)
	Catalog.ITEMS.erase(id)
	check(Catalog.ensure_generated(id) and Catalog.ITEMS[id]==record,"Item changed after loading "+id)

func check_equipment() -> void:
	await start("Necromancer",Court.OUTDOOR)
	var arena = current_scene
	var ui = arena.get_node("GameUI")
	arena.population.level = 51
	var player = arena.player
	var bag = player.bag
	var weapon := Catalog.unique_at_level("threefold_agony",51)
	var hood := Catalog.unique_at_level("forecast_rot",51)
	var chest := Catalog.unique_at_level("dead_union",51)
	var boots := "loot_0_51_3_3_9"
	var ring := "loot_0_1_5_0_1"
	var charm := "loot_0_1_6_0_12"
	for id in [boots,ring,charm]:
		check(Catalog.ensure_generated(id),"Invalid equipment fixture "+id)
	var slot = ui.panels.inventory_panel.slots[2]
	slot.display_item(weapon,null)
	for level in [50,51,52]:
		arena.population.level = level
		var tip = slot._make_custom_tooltip(slot.tooltip_text)
		var label: Label = tip.find_child("ItemLevel",true,false)
		var expected := Color("ff5252") if level<51 else Color("f6ecd7")
		check(label.text=="Item level 51" and label.get_theme_color("font_color")==expected,"Wrong level highlight at player level %d" % level)
		check(tip.find_child("ItemType",true,false).get_theme_color("font_color")==Color("f6ecd7"),"Usable scythe type shown in red")
		tip.free()
	for id in ["triune_ember","iron_encore"]:
		slot.display_item(id,null)
		var tip = slot._make_custom_tooltip(slot.tooltip_text)
		var kind: Label = tip.find_child("ItemType",true,false)
		check(kind.text==Catalog.gear_type(id) and kind.get_theme_color("font_color")==Color("ff5252"),"Missing type warning for "+id)
		check(tip.find_child("ItemLevel",true,false).get_theme_color("font_color")==Color("f6ecd7"),"Type warning changed level color")
		tip.free()
	arena.population.level = 51
	var health: float = arena.max_life
	for id in [weapon,hood,chest,boots,ring,charm]:
		bag.slots[2] = id
		ui.panels.toggle_gear(id,-1,2)
	check(arena.max_life==health+96 and bag.armor()==15 and bag.reduced_cost(10)==4,"Equipment totals")
	check(player.speed==7.5 and Catalog.tooltip(boots,"Necromancer").contains("+1.5 move speed"),"Fractional speed")
	ui.panels.inventory_panel.refresh()
	check(bag.magic_find()==8 and ui.panels.inventory_panel.values[7].text=="8%","Magic Find should stack")
	check(Catalog.tooltip(charm,"Necromancer").contains("+5% Magic Find"),"Magic Find tooltip")
	var active = arena.active_controller()
	check(active.hud._description("M1").contains("60 damage") and active.hud._description("Q").contains("31%"),"Scaled skill descriptions")
	var target = arena.population.spawn(Vector3.FORWARD*2)
	target.maximum = 1000
	target.hp = 1000
	check(active.cast("M1",target.body.position),"Could not cast Bone Spear")
	active._projectiles(0.13)
	check(is_equal_approx(target.hp,1000-3*60.0),"Actual damage differs from tooltip")
	arena.population.level = 60
	check(bag.bonus("damage")==24,"Character level changed existing gear")
	check(Save.write_run(ui)==OK,"Save failed")
	for id in [weapon,hood,chest,boots,ring,charm]:
		Catalog.ITEMS.erase(id)
	await resume("Necromancer")
	player = current_scene.player
	check(player.speed==7.5 and player.bag.bonus("damage")==24,"Reload changed equipped bonuses")
	ui = current_scene.get_node("GameUI")
	check(player.bag.magic_find()==8,"Reload changed Magic Find")
	ui.panels.toggle_gear(ring)
	check(player.bag.magic_find()==5,"Unequipped ring still contributes Magic Find")
	var legacy := Save.capture_hero(ui)
	legacy.erase("base_speed")
	legacy.speed = 7.0
	Save.restore_hero(ui,legacy)
	check(player.speed==7.5,"Old speed bonus counted twice")
	ui.panels.toggle_gear(boots)
	check(player.speed==6.0,"Unequipping left residual speed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for("Necromancer")))
