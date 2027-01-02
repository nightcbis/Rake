extends "res://tests/trade.gd"

const Gems = preload("res://scripts/Gemcraft.gd")
const Passives = preload("res://scripts/Passives.gd")
const PATH := [0,1,2,5,34,35,38,67,68,71]
const CHESTS := {"Mage":"ashen_cathedral","Necromancer":"dead_union","Druid":"bark_to_the_future",
	"Rogue":"smoke_and_mirrors","Warrior":"iron_encore"}

func move_pointer(at: Vector2, delta := Vector2.ZERO) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.relative = delta
	motion.button_mask = 0 if delta==Vector2.ZERO else MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)

func drag_item(source: Control, destination: Vector2) -> void:
	var pos := source.get_global_rect().get_center()
	move_pointer(pos)
	await mouse(pos,true)
	move_pointer(pos+Vector2(24,0),Vector2(24,0))
	await process_frame
	move_pointer(destination,destination-pos-Vector2(24,0))
	await process_frame
	await mouse(destination,false)

func frame(label: String) -> void:
	if DisplayServer.get_name()=="headless" or "preview" not in OS.get_cmdline_user_args():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://gems-"+label+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"Capture "+label)
	print(ProjectSettings.globalize_path(path))

func check_recipes() -> void:
	var model := Passives.new()
	var gems := model.gems
	var bag := Save.Inventory.new(gems)
	var counts := {}
	for color: String in Gems.COLORS:
		var key := Gems.particle(color)
		counts[key] = 62
		for i in Gems.COSTS.size():
			var before: int = counts[key]
			check(gems.craft(color,counts,i),"Cannot craft "+color)
			check(before-counts.get(key,0)==2<<i and gems.loose.has(Gems.gem_key(color,i+1)),"Wrong upgrade price or level")
		check(not gems.craft(color,{key:500},5),"Exceeded maximum gem level")
	check(counts.is_empty(),"Unexpected particle balance")
	counts = {"Silver Particle":2,"Red Particle":2}
	check(not gems.craft(Gems.RUNE,counts) and counts.size()==2,"Partial rune consumed particles")
	check(not model.socket_open(100),"Socket unlocked without adjacent talent")
	check(model.restore("Mage",109,range(100)),"Cannot allocate tree")
	for i in Gems.COLORS.size():
		var color: String = Gems.COLORS.keys()[i]
		check(not model.set_socket(100+i,color),"Passive tree accepted "+color)
	model.reset()
	check(gems.loose.size()==5 and gems.sockets.is_empty(),"Reset failed")
	for color in Gems.COLORS:
		counts[Gems.particle(color)] = 20
	check(model.restore("Mage",109,range(100)),"Cannot restore tree")
	for id in range(100,109):
		check(gems.craft(Gems.RUNE,counts) and model.set_socket(id,Gems.RUNE),"Could not stack runes")
	check(gems.reduction()==45 and not gems.craft(Gems.RUNE,counts),"Wrong rune cap")
	model.trim_to_level(15)
	check(gems.sockets=={100:Gems.RUNE} and gems.available(Gems.RUNE)==8,"Lost runes on level down")
	check(model.reset() and bag.slots.count(Gems.RUNE)==9,"Refund lost runes")
	bag.slots.fill("")
	check(model.restore("Mage",20,PATH),"Legacy test path")
	check(gems.restore({"levels":{"Green":3},"sockets":{100:"Green"}},model.socket_open) and gems.loose=={"Green3":1} and gems.sockets.is_empty(),"Legacy tree gem was lost")
	check(gems.runes==0,"Legacy tree gem generated a free rune")
	bag.slots.fill("triune_ember")
	bag.slots[2] = ""
	check(gems.restore({"loose":{"Blue2":2},"runes":2,"sockets":{100:Gems.RUNE}},model.socket_open),"Legacy collection rejected")
	check(bag.slots[2]=="Blue2" and gems.legacy_overflow=={"Blue2":1,Gems.RUNE:1},"Full bag dropped legacy items")
	bag.slots[3] = ""
	bag.slots[4] = ""
	check(gems.restore(gems.snapshot(),model.socket_open) and gems.loose=={"Blue2":2} and gems.runes==2 and gems.legacy_overflow.is_empty(),"Legacy items failed to return")
	bag.slots.fill("triune_ember")
	model.restore("Mage",20,PATH)
	var full_cost := {"Red Particle":6}
	check(not gems.craft("Red",full_cost) and full_cost["Red Particle"]==6,"Charged for crafting into full bag")
	bag.slots[2] = "Red1"
	check(gems.craft("Red",full_cost,1) and bag.slots[2]=="Red2","Upgrade should reuse the source cell")
	bag.slots[2] = Gems.RUNE
	check(model.set_socket(100,Gems.RUNE),"Could not socket from full bag")
	bag.slots[2] = "triune_ember"
	check(not model.reset() and not model.trim_to_level(1) and not model.set_socket(100,""),"Refund lost rune in full bag")
	check(gems.sockets=={100:Gems.RUNE} and model.chosen==PATH,"Changed tree on failed refund")

func check_gear() -> void:
	var limits := {"Armor":2,"Weapon":2,"Helmet":1,"Ring":1}
	for slot in Catalog.RANDOM_SLOTS:
		var cap: int = limits.get(slot,0)
		for rank in [0,1,2,4]:
			var seen := {}
			for seed in (64 if rank==2 else 1):
				var id := "loot_%d_1_%d_0_%d" % [rank,Catalog.RANDOM_SLOTS.find(slot),seed]
				check(Catalog.ensure_generated(id),"Invalid seeded ID")
				var count := Catalog.socket_count(id)
				check(count>=0 and count<=cap,"Slot limit exceeded")
				seen[count] = true
				Catalog.ITEMS.erase(id)
				check(Catalog.ensure_generated(id) and Catalog.socket_count(id)==count,"Sockets rerolled")
			if rank==2:
				check(seen.size()==cap+1,slot+" missing a Rare socket roll")
			else:
				check(seen=={cap if rank==4 else 0:true},slot+" incorrect guaranteed socket count")
	for design in Catalog.STANDARD_ITEMS:
		var id := Catalog.unique_at_level(design,22)
		check(Catalog.socket_count(id)==limits.get(Catalog.ITEMS[id].slot,0),"Unique sockets on "+id)
	var bag := Save.Inventory.new()
	bag.slots[2] = "triune_ember"
	bag.slots[3] = "triune_ember"
	bag.slots[4] = "winter_contract"
	bag.slots[5] = "tideglass"
	for i in 2:
		check(bag.gems.craft("Blue",{"Blue Particle":2}),"Craft duplicate color")
	check(not bag.set_gem(false,4,1,"Blue1") and not bag.set_gem(false,5,0,"Blue1"),"Invalid socket accepted")
	check(not bag.set_gem(false,2,0,Gems.RUNE),"Gear accepted a rune")
	check(bag.set_gem(false,2,0,"Blue1") and bag.set_gem(false,2,1,"Blue1"),"Could not fill both sockets")
	check(bag.slots[3]=="triune_ember" and bag.resource_reduction()==0,"Backpack applied gems")
	check(bag.toggle(bag.slots[2]) and bag.resource_reduction()==4,"Duplicate colors do not stack")
	var fitted: String = bag.worn[0]
	check(bag.toggle(fitted,6) and bag.resource_reduction()==0,"Unequipping left active gems")
	bag.swap(6,7)
	Catalog.ITEMS.erase(fitted)
	check(Save.Inventory.valid(bag.snapshot()) and Catalog.gem_slots(bag.slots[7])==PackedStringArray(["Blue1","Blue1"]),"Lost gem on swap or reload")
	var original := bag.slots.duplicate()
	bag.slots.fill(fitted)
	check(bag.take_gear(7)=="" and not bag.set_gem(false,7,0,"") and bag.slots.count(fitted)==bag.CAPACITY,"Lost gems on full bag")
	bag.slots.assign(original)
	check(bag.take_gear(7)=="triune_ember" and bag.gems.loose=={"Blue1":2},"Removing gear lost gems")
	for bad in ["socket|triune_ember|Rune|","socket|triune_ember|Green6|","socket|winter_contract|Red1|Red1","socket|tideglass|Blue1"]:
		check(not Catalog.ensure_generated(bad),"Invalid gem save key accepted")

func check_station() -> void:
	await start("Mage")
	var world = current_scene
	var ui = world.get_node("GameUI")
	var hero = world.player
	var tree = hero.passives
	var gems = tree.gems
	world.population.level = 20
	check(tree.restore("Mage",20,PATH),"Socket paths")
	tree.sync_training(world.mage)
	hero.position = Village.GEM_STATION+Vector3.LEFT*2.15
	ui.overhead_distance = 15
	ui.get_node("Crosshair").set_overhead(true)
	await physics_frame
	await process_frame
	await frame("town")
	hero.set_meta("crafting_resources",{"Common Material":10,"Rare Material":2})
	world.mage.hud.toggle("Pause")
	ui.panels.cheats.open()
	await button(ui.panels.cheats.particles)
	await frame("cheats")
	ui.panels.cheats.close()
	world.mage.hud.close()
	await process_frame
	var materials: Dictionary = hero.get_meta("crafting_resources")
	hero.bag.slots[2] = "triune_ember"
	ui.panels.toggle_gear("triune_ember")
	hero.bag.slots[2] = "winter_contract"
	hero.bag.slots[3] = "ashen_cathedral"
	hero.bag.slots[4] = "triune_ember"
	var center: Vector3 = Village.TARGETS.Gems.get_center()
	await click(root.get_camera_3d().unproject_position(center))
	var station = ui.panels.trade.dialog
	check(station!=null and paused,"Cannot open Gem Station")
	if not station:
		return
	for color in Gems.COLORS:
		check(station.amounts[color].text=="100","Cheat particles missing at station")
	for item in ["Red","Blue","Green",Gems.RUNE,"Silver","Gold",Gems.RUNE]:
		await button(station.rows[item])
		await button(station.craft)
	check(gems.loose.size()==5 and gems.runes==2 and hero.bag.slots.count("Red1")==1,"Station craft failed")
	check(materials["Green Particle"]==94 and materials["Gold Particle"]==94,"Wrong recipe costs")
	await button(station.rows.Gold)
	await button(station.craft)
	check(hero.bag.slots.has("Gold2") and not hero.bag.slots.has("Gold1"),"Level did not change in backpack")
	await button(station.rows.Green)
	await frame("station")
	await button(station.switch_page)
	var socket_page = station.sockets
	check(socket_page.slots.size()==2 and socket_page.choices.has("Green1"),"Gear selection")
	await button(socket_page.choices.Green1)
	check(world.max_life==131 and not gems.loose.has("Green1"),"Equipped gem not active")
	await button(socket_page.upgrade)
	check(world.max_life==141 and materials["Green Particle"]==90,"Equipped gem upgrade")
	await button(socket_page.slots[1])
	await frame("gear")
	await button(socket_page.choices.Red1)
	check(hero.bag.bonus("damage")==16,"Second gem not active")
	await frame("filled")
	await button(socket_page.remove)
	check(hero.bag.bonus("damage")==14 and gems.loose.has("Red1"),"Removal failed")
	await button(socket_page.gear.get_child(1))
	check(socket_page.slots.size()==1,"Helmet allowed a second socket")
	await button(socket_page.choices.Blue1)
	check(hero.bag.resource_reduction()==2,"Backpack gem applied before equipping")
	station._talents()
	await process_frame
	var map = world.mage.hud.overlay.get_child(0)
	await click(map.get_global_transform()*map._pos(100))
	check(map.selected==100 and not map.learn.disabled,"Socket selection")
	await frame("tree")
	await button(map.learn)
	check(is_equal_approx(hero.travel_recharge(),1.9),"Blink cooldown")
	await button(map.learn)
	check(gems.available(Gems.RUNE)==2 and hero.travel_recharge()==2.0,"Rune removal")
	await drag_item(map.carried_rune,map.get_global_transform()*map._pos(100))
	check(gems.available(Gems.RUNE)==1 and gems.sockets.has(100),"Passive view drag failed")
	world.mage.hud.close()
	await process_frame
	world.mage.hud.toggle("Bag")
	var inventory = ui.panels.inventory_panel
	check(inventory.particle_values.Green.text=="Green  90" and inventory.values[6].text=="5%","Inventory totals")
	await frame("inventory")
	var tooltip = inventory.slots[4]._make_custom_tooltip(inventory.slots[4].tooltip_text)
	var labels := PackedStringArray()
	for label in tooltip.find_children("*","Label",true,false):
		labels.append(label.text)
	check(labels.has("Sockets   ·   0 / 2 filled") and labels.has("Sockets   ·   1 / 2 filled"),"Gear comparison omitted sockets")
	check(labels.has("-20") and labels.has("36") and "\n".join(labels).contains("+20 max health"),"Comparison missed gem health bonus")
	tooltip.free()
	await check_drags(inventory,hero.bag)
	world.mage.hud.close()
	var saved: Dictionary = Save.saved_runs().Mage
	check(saved.gemcraft==gems.snapshot() and saved.crafting_resources==materials,"Missing autosave")
	var damaged := saved.duplicate(true)
	damaged.gemcraft.sockets[106] = "Green"
	check(Save._validated_run(damaged).is_empty(),"Duplicate socket in save")
	await resume("Mage")
	check(current_scene.player.passives.gems.snapshot()==saved.gemcraft and current_scene.max_life==141,"Gem reload")
	check(current_scene.player.bag.snapshot()==saved.bag,"Fitted gear changed on reload")
	current_scene.enter_connected_portal(Court.OUTDOOR)
	await scene_changed
	check(current_scene.player.passives.gems.snapshot()==saved.gemcraft and current_scene.player.bag.snapshot()==saved.bag,"Portal lost gems")

func check_drags(inventory,bag) -> void:
	var red: int = bag.slots.find("Red1")
	var gold: int = bag.slots.find("Gold2")
	var rune: int = bag.slots.find(Gems.RUNE)
	check(red>=0 and gold>=0 and rune>=0 and inventory.slots[gold].count.text=="Lv 2","Inventory items missing")
	if red<0 or gold<0 or rune<0:
		return
	var before: Dictionary = bag.snapshot()
	await drag_item(inventory.slots[red],inventory.slots[2].get_global_rect().get_center())
	check(bag.snapshot()==before,"Dropping a gem on full gear moved it")
	await drag_item(inventory.slots[red],inventory.equipment.Weapon.get_global_rect().get_center())
	check(bag.slots[red]=="" and bag.bonus("damage")==16,"Drag to equipped weapon failed")
	var glyph = inventory.slots[3].glyph
	await drag_item(inventory.slots[gold],glyph.global_position+glyph.socket_center(1))
	check(bag.slots[gold]=="" and Catalog.gem_slots(bag.slots[3])==PackedStringArray(["","Gold2"]),"Drag to specific backpack socket failed")
	check(bag.bonus("damage")==16,"Backpack gem incorrectly active")
	var start_pos: Vector2 = inventory.slots[rune].get_global_rect().get_center()
	move_pointer(start_pos)
	await mouse(start_pos,true)
	var move := InputEventMouseMotion.new()
	move.position = start_pos+Vector2(22,0)
	move.relative = Vector2(22,0)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	await process_frame
	check(is_instance_valid(inventory.rune_map) and inventory.rune_map.visible,"Rune tree didn't open on drag")
	if not is_instance_valid(inventory.rune_map):
		await mouse(start_pos,false)
		return
	var map = inventory.rune_map
	move.position = map.get_global_transform()*map._pos(103)
	move.relative = move.position-start_pos
	root.push_input(move,true)
	await process_frame
	await frame("drag")
	await mouse(move.position,false)
	await process_frame
	check(not map.visible and bag.slots[rune]=="" and bag.gems.sockets.has(103) and inventory.values[6].text=="10%","Inventory rune drop failed")

func check_drops() -> void:
	var battle = current_scene.population
	for unit in battle.enemies:
		unit.delay = 9999
	# Kill three guardians to guarantee a real boss particle roll.
	for i in 3:
		battle.hurt(battle.enemies.filter(func(e): return e.seal>=0).front(),9999)
	var boss = battle.enemies.filter(func(e): return e.seal==Court.SEALS).front()
	battle.hurt(boss,9999)
	check(battle.gem_drops.is_empty(),"Spawned particles before the loot delay")
	await battle.wait_for_drops()
	var bundle = battle.gem_drops.back()
	check(bundle.amount==5 and bundle.color in Gems.COLORS,"Boss drop missing")
	var at: Vector3 = battle.flat(bundle.position)
	var key := Gems.particle(bundle.color)
	var before: int = current_scene.player.get_meta("crafting_resources")[key]
	var ui = current_scene.get_node("GameUI")
	check(Save.write_run(ui)==OK,"Saving ground particles")
	var count: int = battle.gem_drops.size()
	await resume("Mage")
	battle = current_scene.population
	check(battle.gem_drops.size()==count and battle.gem_drops.back().amount==5,"Ground loot changed")
	current_scene.player.position = at
	for i in 45:
		await physics_frame
	check(current_scene.player.get_meta("crafting_resources")[key]==before+5,"Particle pickup")
	check(battle.gem_drops.size()==count-1,"Particles collected twice or through walls")
	check(Save.write_run(current_scene.get_node("GameUI"))==OK and Save.saved_runs().Mage.gem_drops.size()==count-1,"Collected particles came back")

func check_transfers() -> void:
	await start("Mage")
	var ui = current_scene.get_node("GameUI")
	var trade = ui.panels.trade
	var bag = current_scene.player.bag
	bag.slots[2] = "triune_ember"
	check(bag.gems.craft("Gold",{"Gold Particle":2}) and bag.set_gem(false,2,1,"Gold1"),"Fit second socket only")
	var id: String = bag.slots[2]
	var chest := Stash.new(ui.panels,Save.read_stash())
	chest.move(false,2,true,12)
	check(Save.save_transfer(ui,chest.original,chest.staged,chest.backpack)==OK,"Save socketed stash transfer")
	Catalog.ITEMS.erase(id)
	chest = Stash.new(ui.panels,Save.read_stash())
	check(chest.staged.slots[12]==id and Catalog.gem_slots(id)==PackedStringArray(["","Gold1"]),"Stash lost gem")
	chest.move(true,12,false,3)
	check(Save.save_transfer(ui,chest.original,chest.staged,chest.backpack)==OK,"Remove socketed item from stash")
	trade._open_market()
	var market = trade.dialog
	market._right_click(market.bag_slots[3])
	check(bag.gems.loose=={"Gold1":1} and trade.stock.has("triune_ember") and not trade.stock.has(id),"Sale lost or duplicated gem")
	trade.close()
	bag.slots[4] = "ashen_cathedral"
	check(bag.set_gem(false,4,0,"Gold1"),"Insert recovered gem")
	trade._open_crafting()
	var craft = trade.dialog
	craft._begin_salvage()
	craft._select(4)
	check(bag.slots[4]=="" and bag.gems.loose=={"Gold1":1},"Salvage lost gem")
	var hero_id := Save.character_id(ui.chosen_class,ui.character_slot)
	check(Save.saved_runs()[hero_id].bag.slots.count("Gold1")==1,"Recovered gems not saved")
	craft.cancel_salvage()
	trade.close()
	bag.slots[6] = Gems.RUNE
	chest = Stash.new(ui.panels,Save.read_stash())
	chest.move(false,bag.slots.find("Gold1"),true,10)
	chest.move(false,6,true,11)
	check(Save.save_transfer(ui,chest.original,chest.staged,chest.backpack)==OK,"Save loose gem and rune deposit")
	check(bag.gems.loose.is_empty() and bag.gems.runes==0,"Station retained stashed items")
	chest = Stash.new(ui.panels,Save.read_stash())
	chest.move(true,10,false,8)
	chest.move(true,11,false,9)
	check(Save.save_transfer(ui,chest.original,chest.staged,chest.backpack)==OK,"Withdraw loose gem and rune")
	check(bag.gems.loose=={"Gold1":1} and bag.gems.available(Gems.RUNE)==1,"Station missed withdrawn items")
	trade._open_market()
	market = trade.dialog
	var gold: int = current_scene.player.gold
	market._right_click(market.bag_slots[8])
	market._right_click(market.bag_slots[9])
	check(current_scene.player.gold==gold and bag.slots[8]=="Gold1" and bag.slots[9]==Gems.RUNE,"Market sold a loose stone")
	trade.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.stash_path()))

func check_combat_bonuses(world, who: String) -> void:
	var tree = world.player.passives
	var battle = world.population
	var active = world.active_controller()
	var hud = active.hud
	# Avoid random critical hits and evasion when checking exact HP changes.
	check(tree.restore(who,20,[0,34,35,38,67,68,71]),"Combat socket paths")
	var bag = world.player.bag
	bag.slots[2] = CHESTS[who]
	check(bag.toggle(bag.slots[2]),"Equip chest")
	var armor: float = world.armor_rating()
	check(tree.gems.craft("Silver",{"Silver Particle":2}) and bag.set_gem(true,0,0,"Silver1"),"Silver socket")
	check(tree.gems.craft("Red",{"Red Particle":2}) and bag.set_gem(true,0,1,"Red1"),"Red socket")
	check(world.armor_rating()==armor+2,who+" armor rating")
	var life: float = world.life
	world.damage_player(50)
	check(is_equal_approx(life-world.life,50-(armor+2)/2),who+" incoming damage")
	var target = battle.spawn(world.player.position+Vector3.FORWARD*2)
	var before: float = target.hp
	battle.hurt(target,1)
	check(before-target.hp==3,who+" outgoing damage")
	hud._update_details()
	match who:
		"Mage":
			var stats: Dictionary = active.spell_stats("Fireball")
			check(hud._attributes("Fireball",stats)[2][1]==str(stats.damage+2),"Fireball damage display")
		"Necromancer":
			check(hud._description("Cage").contains("12 damage"),"Bone Cage damage display")
		_:
			var skill: String = {"Warrior":"Titan","Druid":"Storm","Rogue":"T"}[who]
			var data: Dictionary = hud._stats(skill)
			var tooltip: String = hud._description(skill,data)
			check(tooltip.contains(str(data.damage+2)) and tooltip.contains(str(data.damage*2+2)),who+" conditional damage display")
			if who=="Warrior":
				active.rage = 100
			target.stun = 5.0
			target.hp = 150
			target.maximum = 400
			check(active.attack(skill,target.body.position) and target.hp==150-data.damage*2-2,who+" conditional damage")

func check_cooldowns() -> void:
	for who in Save.CLASSES:
		await start(who)
		var world = current_scene
		var active = world.active_controller()
		var tree = world.player.passives
		world.population.level = 20
		check_combat_bonuses(world,who)
		check(tree.restore(who,20,PATH),"Cooldown socket paths")
		world.player.bag.slots[2] = Gems.RUNE
		world.player.bag.slots[3] = Gems.RUNE
		check(tree.set_socket(100,Gems.RUNE) and tree.set_socket(103,Gems.RUNE),"Rune stacking")
		active.hud._update_details()
		if who!="Warrior":
			world.player._start_travel(Vector2.RIGHT)
			check(is_equal_approx(world.player.travel_cooldown,1.8),who+" travel timer")
			world.player._advance_travel(1.0)
		if who=="Mage":
			continue
		var target: Vector3 = world.player.position+Vector3.FORWARD
		if who=="Necromancer":
			check(active.cast("M1",target) and active.hud.buttons.M1.tooltip_text.contains("360 ms"),"Bone Spear")
		else:
			check(active.attack("M1",target),who+" attack")
		var base: float = active.loadout.catalog.M1.cooldown
		check(is_equal_approx(active.cooldowns.M1,base*0.9),who+" cooldown reduction")

func run() -> void:
	Save.legacy_slot = "user://gems-test-%s.save" % Time.get_ticks_usec()
	check_recipes()
	check_gear()
	await check_station()
	if not failed:
		await check_drops()
	await check_transfers()
	await check_cooldowns()
	for data in Save.saved_runs().values():
		Save.delete_run(data)
	if not failed:
		print("PASS: slots by rarity, station, upgrades, rune-only talents, five classes, drops, stash, sale, salvage and save/load")
	quit(1 if failed else 0)
