extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Village = preload("res://scripts/Village.gd")
const Save = preload("res://scripts/RunSave.gd")
const Stash = preload("res://scripts/Stash.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const FixedLoot = preload("res://tests/FixedLoot.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func start(who: String, zone := Court.VILLAGE) -> void:
	if current_scene:
		var old := current_scene
		root.remove_child(old)
		old.free()
	var world = Main.instantiate()
	world.get_node("Court").map_id = zone
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	world.get_node("GameUI").choose(who)
	await physics_frame
	await physics_frame

func resume(who: String) -> void:
	set_meta("rake_resume",Save.saved_runs()[who])
	reload_current_scene()
	await scene_changed
	await physics_frame
	await physics_frame

func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event,true)
		await process_frame
	await process_frame

func mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event,true)
	await process_frame

func drag(source: Control, destination: Vector2) -> void:
	var pos := source.get_global_rect().get_center()
	await mouse(pos,true)
	for point in [pos+Vector2(18,0),destination]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.relative = point-pos
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		await process_frame
		pos = point
	await mouse(destination,false)

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		root.push_input(event,true)
		await process_frame

func visit(site: String, x: float) -> void:
	current_scene.player.position = Vector3(x,0,1.5)
	await physics_frame
	await physics_frame
	await click(root.get_camera_3d().unproject_position(Village.TARGETS[site].get_center()))

func button(b: Button) -> void:
	await click(b.get_global_rect().get_center())

func check_loot_table() -> void:
	for example in [[-1,false,5,1],[-1,true,7,2],[0,false,10,3],[4,false,10,3],[5,false,75,4]]:
		var rolls: int = example[3]
		var successes := 0
		for value in range(1,101):
			var table := FixedLoot.new([value,100,100,100,100])
			var id := table.roll(example[0],5,example[1])
			if not id.is_empty():
				successes += 1
				check(Catalog.tier(id)==0,"All enemy types must be able to drop Common items")
			check(table.rolls.size()==(4 if id.is_empty() else 4-rolls),"Wrong number of rarity rolls")
		check(successes==example[2],"Wrong equipment chance for "+str(example))
		# Place the only Epic roll in every possible position.
		for i in rolls:
			var values := [1,100,100,100,100]
			values[i+1] = 2
			var winner := FixedLoot.new(values).roll(example[0],5,example[1])
			check(Catalog.tier(winner)==3,"Best rarity lost at roll "+str(i+1))
	var counts := [0,0,0,0,0]
	for value in range(1,101):
		var id := FixedLoot.new([1,value]).roll(-1,5,false)
		check(id in Catalog.stock(),"Loot includes starter gear or an unknown item")
		counts[Catalog.tier(id)] += 1
	check(counts==[42,40,15,2,1],"Wrong rarity distribution "+str(counts))

func drops() -> void:
	check_loot_table()
	for who in Save.CLASSES:
		await start(who,0)
		var battle = current_scene.population
		battle.loot_table = FixedLoot.new([100,10,100,1,25])
		var victim = battle.enemies[0]
		battle.hurt(victim,999)
		battle.hurt(victim,999)
		battle.hurt(battle.boss,999)
		check(battle.gold_drops.size()==2,who+" should get one drop per kill")
		check(battle.gear_drops.size()==1,who+" expected one failed and one successful roll")
		check(Catalog.tier(battle.gear_drops[0].item)==4,"Guardian did not drop Legendary gear")
		for gear in battle.gear_drops:
			check(gear.item in Catalog.stock(),"Drop outside equipment pool")
		check(current_scene.player.gold==0,"Gold awarded before reaching the drop")
		for drop in battle.gold_drops:
			check(drop.amount in range(1,4),"Unexpected gold amount")
		if who=="Necromancer":
			check(battle.loot.size()==2,"Gold displaced soul drops")
	await start("Mage",0)
	var w = current_scene
	var battle = w.population
	var ui = w.get_node("GameUI")
	for enemy in battle.enemies:
		enemy.delay = 9999
	var victim = battle.enemies[0]
	victim.body.position = w.player.position+Vector3.FORWARD*5
	battle.loot_table = FixedLoot.new([1,50,50])
	battle.hurt(victim,999)
	for i in 35:
		await physics_frame
	var value: int = battle.gold_drops[0].amount
	var gear_id: String = battle.gear_drops[0].item
	var gear_position: Vector3 = battle.gear_drops[0].position
	await key(KEY_G)
	check(battle.gear_drops.size()==1,"Picked up equipment from too far away")
	check(w.player.gold==0 and Save.write_run(ui)==OK,"Save with uncollected gold")
	await resume("Mage")
	w = current_scene
	battle = w.population
	check(battle.gold_drops.size()==1 and battle.gold_drops[0].amount==value,"Lost a drop on reload")
	check(battle.gear_drops.size()==1 and battle.gear_drops[0].item==gear_id and battle.gear_drops[0].position==gear_position,"Equipment rerolled or moved on load")
	w.player.position = battle.gold_drops[0].position.slide(Vector3.UP)
	for i in 45:
		await physics_frame
	check(w.player.gold==value and battle.gold_drops.is_empty(),"Nearby gold was not collected exactly once")
	var prompt = w.get_node("HUD/GearPickup")
	check(prompt.visible and prompt.title.text==Catalog.ITEMS[gear_id].name,"Missing pickup prompt")
	var previous_barrier: Callable = battle.barrier
	battle.barrier = func(_from,_to): return true
	await key(KEY_G)
	check(not prompt.visible and battle.gear_drops.size()==1,"Picked up gear through a barrier")
	battle.barrier = previous_barrier
	var bag = w.player.bag
	var before: Array = bag.slots.duplicate()
	bag.slots.fill("vest")
	await key(KEY_G)
	check(prompt.disabled and battle.gear_drops.size()==1 and bag.slots.count("vest")==bag.CAPACITY,"Full bag lost equipment")
	bag.slots.assign(before)
	await key(KEY_ESCAPE)
	await key(KEY_G)
	check(battle.gear_drops.size()==1,"Looted while paused")
	await key(KEY_ESCAPE)
	await key(KEY_G)
	check(bag.slots.count(gear_id)==1 and battle.gear_drops.is_empty(),"Equipment pickup failed")
	battle.drop_gear(w.player.position,gear_id)
	await physics_frame
	await physics_frame
	await button(prompt)
	check(bag.slots.count(gear_id)==2 and battle.gear_drops.is_empty(),"Click pickup failed for duplicate gear")
	check(Save.write_run(w.get_node("GameUI"))==OK,"Save after collecting gold")
	await resume("Mage")
	w = current_scene
	check(w.player.gold==value and w.population.gold_drops.is_empty(),"Reload duplicated or lost gold")
	check(w.player.bag.slots.count(gear_id)==2 and w.population.gear_drops.is_empty(),"Reload duplicated or lost equipment")
	w.cleared = Court.SEALS
	if w.get_node("Court").dungeon:
		w.get_node("Court").dungeon.boss_defeated = true
	w.guarding = false
	w.intro = false
	w._refresh()
	w.player.position = w.get_node("Court").exit_position
	for i in 6:
		await process_frame
	check(current_scene.get_node("Court").map_id==Court.VILLAGE and current_scene.player.gold==value,"Lost gold on return")
	current_scene.enter_portal(2)
	await scene_changed
	check(current_scene.player.gold==value,"Lost gold when entering combat")

func trade() -> void:
	await start("Mage")
	var w = current_scene
	w.player.gold = 9
	var panels = w.get_node("GameUI").panels
	var shop = panels.trade
	w.mage.prepare("Q")
	w.mage.prepare("Q")
	for site in Village.TARGETS:
		await visit(site,0)
		check(not paused and not shop.dialog and w.mage.chain=="QQ","Distant interaction opened the menu or cast a spell")
	await visit("Market",3.3)
	check(paused and shop.dialog!=null and w.mage.chain=="QQ","Nearby market click")
	var market = shop.dialog
	check(market.stock_slots.size() in range(5,8) and market.bag_slots.size()==20,"Market stock and backpack sizes")
	var stock: Array = market.stock_slots.map(func(slot): return slot.item)
	check(stock==shop.stock and Catalog.valid_market_stock(stock),"Market gear outside the allowed tiers")
	for slot in market.bag_slots:
		check(slot.item==w.player.bag.slots[slot.index],"Backpack order")
	w.player.gold = 4
	await button(market.stock_slots.back())
	check(market.buy.disabled,"Unaffordable item")
	w.player.gold = 9
	await button(market.stock_slots[0])
	var free_slot: int = w.player.bag.slots.find("")
	await button(market.buy)
	check(w.player.gold==7 and market.bag_slots[free_slot].item==market.selected.item and w.player.bag.slots[free_slot]==market.selected.item,"Market purchase")
	await button(market.bag_slots[free_slot])
	await button(market.sell)
	check(w.player.gold==8 and w.player.bag.slots[free_slot]=="" and not market.sell.visible,"Sell gear once")
	check(market.potion_slots.size()==3,"Missing potion stock")
	for i in 2:
		var count: int = panels.flasks[i].charges
		var balance: int = w.player.gold
		await button(market.potion_slots[i])
		await button(market.buy)
		check(panels.flasks[i].charges==count+1 and w.player.gold==balance-2,"Purchase potion")
		await button(market.bag_slots[i])
		await button(market.sell)
		check(panels.flasks[i].charges==count and w.player.gold==balance-1,"Sell one potion")
	w.player.gold = 9
	await key(KEY_I)
	check(not panels.inventory_panel.visible,"Inventory opened behind the shop")
	await key(KEY_ESCAPE)
	await visit("Market",3.3)
	check(shop.dialog.stock_slots.map(func(slot): return slot.item)==stock,"Reopening the shop rerolled gear")
	await key(KEY_ESCAPE)
	await key(KEY_I)
	check(paused and panels.inventory_gold.is_visible_in_tree() and panels.inventory_gold.text.ends_with("9"),"Gold missing in inventory")
	await key(KEY_ESCAPE)
	panels.toggle_gear("vest")
	check(Save._write_file(Save.stash_path(),{"gold":0,"potions":[0,0,0]})==OK,"Old stash setup")
	await visit("Stash",-1.7)
	var chest = shop.dialog
	check(paused and chest.bag_slots.size()==20 and chest.chest_slots.size()==50 and chest.withdraw.disabled,"Empty shared inventory")
	check(chest.bag_slots[4].global_position.x<chest.chest_slots[0].global_position.x,"Reversed stash panels")
	check(not panels.inventory_panel.visible and chest.find_children("*","SubViewport",true,false).is_empty(),"Stash exposed the character model")
	check(chest.bag_slots[3].item=="" and chest.session.backpack==w.player.bag.slots,"Stash showed worn gear or lost bag order")
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	await process_frame
	await button(chest.deposit)
	await button(chest.bag_slots[0])
	shift.pressed = false
	Input.parse_input_event(shift)
	await process_frame
	check(chest.session.gold(true)==9 and chest.deposit.disabled and chest.session.staged.potions[0]==5,"Shift should transfer the entire stack")
	await drag(chest.bag_slots[6],chest.chest_slots[49].get_global_rect().get_center())
	check(chest.chest_slots[49].item=="sword" and chest.bag_slots[6].item=="","Gear drop in final stash cell")
	await button(chest.undo_button)
	await key(KEY_ESCAPE)
	check(w.player.gold==9 and Save.read_stash().gold==0 and w.player.bag.slots[6]=="sword" and panels.flasks[0].charges==5,"Cancel changed inventory")
	await visit("Stash",-1.7)
	chest = shop.dialog
	await button(chest.deposit)
	await button(chest.deposit)
	await button(chest.bag_slots[0])
	await button(chest.bag_slots[1])
	await button(chest.bag_slots[6])
	await drag(chest.chest_slots[2],chest.chest_slots[49].get_global_rect().get_center())
	await drag(chest.bag_slots[2],chest.bag_slots[17].get_global_rect().get_center())
	await key(KEY_ESCAPE)
	check(not paused and w.player.gold==7 and panels.flasks[0].charges==4,"Stash deposit")
	var saved := Save.read_stash()
	check(saved.gold==2 and saved.potions==[1,1,0] and saved.slots[49]=="sword" and saved.slots[0]=="health","Incorrect stash contents")
	check(w.player.bag.slots[17]=="ring" and w.player.bag.slots[6]=="" and w.player.bag.armor()==15,"Backpack changes lost or armor unequipped")
	await key(KEY_I)
	check(panels.inventory_panel.title.text.find("Dawnsteel")==-1,"Stashed item still selected in inventory")
	await key(KEY_ESCAPE)
	await start("Warrior")
	shop = current_scene.get_node("GameUI").panels.trade
	await visit("Stash",-1.7)
	chest = shop.dialog
	check(chest.session.gold(true)==2 and chest.chest_slots[49].item=="sword" and chest.bag_slots[3].item=="vest","Wrong character inventory or stash")
	await button(chest.chest_slots[1])
	check(chest.session.staged.potions[1]==1 and chest.undo_button.disabled,"Warrior took an unusable flask")
	await button(chest.withdraw)
	await button(chest.chest_slots[0])
	await drag(chest.chest_slots[49],chest.bag_slots[12].get_global_rect().get_center())
	await button(chest.escape_button)
	check(current_scene.player.gold==1 and Save.read_stash().gold==1,"Warrior withdrawal")
	check(current_scene.player.bag.slots.count("sword")==2 and Save.read_stash().slots[49]=="","Shared gear transfer")
	await resume("Mage-2")
	check(current_scene.get_node("GameUI").panels.trade.stock==stock,"Saving the stash or loading rerolled gear")
	check(Save.saved_runs().Mage.map_id==0 and Save.saved_runs().get("Mage-2",{}).get("map_id")==Court.VILLAGE,"A second Mage overwrote the first")
	check(current_scene.player.gold==7 and Save.read_stash().potions==[0,1,0],"Loading Mage rewound the shared inventory")
	check(not current_scene.player.bag.slots.has("sword") and current_scene.player.bag.slots[17]=="ring","Reload recreated deposited gear")
	await resume("Warrior")
	check(current_scene.player.gold==1 and current_scene.get_node("GameUI").panels.flasks[0].charges==6,"Withdrawn resources lost on reload")
	await key(KEY_I)
	var view = current_scene.get_node("GameUI").panels.inventory_panel
	await button(view.slots[12])
	check(view.slots[6].item=="sword" and view.slots[12].item=="" and view.equipment.Weapon.item=="sword","Equipping the second copy moved the first")
	await button(view.slots[6])
	check(view.equipment.Weapon.item=="sword","Clicking spare removed equipped gear")
	await key(KEY_ESCAPE)
	var before := Save.read_stash()
	var after := before.duplicate(true)
	after.gold = 99
	check(Save.save_transfer(current_scene.get_node("GameUI"),before,after)!=OK,"Overdraft accepted")
	check(Save.read_stash()==before and current_scene.player.gold==1,"Failed transfer changed balance")
	after = before.duplicate(true)
	after.potions[1] = 0
	after.slots[1] = ""
	check(Save.save_transfer(current_scene.get_node("GameUI"),before,after)!=OK,"Warrior took Mana Potions")

	after = before.duplicate(true)
	after.slots[3] = "vest"
	check(Save.save_transfer(current_scene.get_node("GameUI"),before,after)!=OK,"Created free gear by transferring")
	check(Save.read_stash()==before,"Bad transfer changed stash")

func limits() -> void:
	# All checks below use a separate draft, without touching either live inventory.
	var panels = current_scene.get_node("GameUI").panels
	var draft := Stash.new(panels,Save.read_stash())
	var initial := draft.backpack.duplicate()
	var rage: int = panels.flasks[1].charges
	draft.move(false,1,true,49)
	check(draft.staged.slots[49]=="rage" and draft.staged.potions[2]==rage and draft.carried[1].charges==0,"Dragging a Rage stack")
	draft.move(true,49,false,15)
	check(draft.backpack[15]=="resource" and draft.backpack[1]=="" and draft.carried[1].charges==rage,"Repositioned flask binding")
	check(draft.staged.slots[49]=="" and draft.staged.potions[2]==0,"Empty potion stack left in stash")
	draft.move(false,15,false,1)
	check(draft.backpack==initial and not draft.changed(),"Reverting all edits left a dirty draft")
	draft.staged.slots.fill("helm")
	draft.staged.potions.fill(0)
	check(draft.transfer(false,2,false)!="" and draft.backpack==initial,"Full stash lost a gear item")
	check(draft.transfer(false,0,false)!="" and draft.carried[0].charges==panels.flasks[0].charges,"Full stash consumed a potion")
	draft.move(false,2,true,49)
	check(draft.staged.slots[49]=="ring" and draft.backpack[2]=="helm","Occupied cells did not swap")
	for i in draft.backpack.size():
		if draft.backpack[i]=="":
			draft.backpack[i] = "vest"
	check(draft.transfer(true,49,false)!="" and draft.staged.slots[49]=="ring","Full backpack lost gear")
	check(panels.player.bag.slots==initial and Save.read_stash().slots.count("helm")==0,"Draft mutated live state")

func recovery() -> void:
	# Simulate a shutdown between the stash commit and the class slot update.
	var stash := Save.read_stash()
	var hero: Dictionary = Save.saved_runs().Warrior
	stash.gold += hero.gold
	hero.gold = 0
	stash.pending = hero
	check(Save._write_file(Save.stash_path(),stash)==OK,"Set up interrupted transfer")
	await resume("Warrior")
	check(current_scene.player.gold==0 and Save.read_stash().gold==2,"Interrupted deposit duplicated gold")
	check(Save.write_run(current_scene.get_node("GameUI"))==OK,"Retry interrupted transfer")
	check(not Save.read_stash().has("pending") and Save.saved_runs().Warrior.gold==0,"Transfer did not settle")
	check(Save._write_file(Save.stash_path(),{"gold":2,"potions":[2,0,3]})==OK,"Set up pre-grid stash")
	var migrated := Save.read_stash()
	check(migrated.slots.size()==50 and migrated.slots[0]=="health" and migrated.slots[1]=="rage" and migrated.potions==[2,0,3],"Failed balance migration")
	migrated.slots.resize(49)
	check(Save._write_file(Save.stash_path(),migrated)==OK and Save.read_stash().is_empty(),"Short stash grid accepted")
	var file := FileAccess.open(Save.stash_path(),FileAccess.WRITE)
	file.store_string("incomplete")
	file.close()
	await visit("Stash",-1.7)
	var shop = current_scene.get_node("GameUI").panels.trade
	check(shop.dialog.undo_button.disabled and Save.read_stash().is_empty(),"Damaged stash could be overwritten")
	await key(KEY_ESCAPE)
	check(Save.saved_runs().size()==3,"Damaged stash hid character slots")

func market_cycle() -> void:
	Save.legacy_slot = "user://test-market-%s.save" % Time.get_ticks_usec()
	await start("Mage")
	var ui = current_scene.get_node("GameUI")
	var offers: Array = ui.panels.trade.stock.duplicate()
	check(Catalog.valid_market_stock(offers),"No gear on character creation")
	current_scene.player.gold = 2506
	await visit("Market",3.3)
	var market = ui.panels.trade.dialog
	await button(market.potion_slots[2])
	check(market.title.text=="Rage Potion","Rage missing for Mage")
	var bag = current_scene.player.bag
	var original: Array = bag.slots.duplicate()
	for i in bag.slots.size():
		if bag.slots[i]=="":
			bag.slots[i] = "vest"
	await button(market.potion_slots[2])
	check(market.buy.disabled,"No space for the first off-class potion")
	bag.slots.assign(original)
	await button(market.potion_slots[2])
	await button(market.buy)
	await button(market.buy)
	check(bag.slots.count("reserve")==1 and ui.panels.potion_stacks[2].charges==2,"Rage purchases did not stack")
	check(ui.panels.flasks[1].charges==3 and current_scene.player.gold==2502,"Purchase affected Mana")
	await key(KEY_ESCAPE)
	check(Save.write_run(ui)==OK,"Save market and potion stock")
	await resume("Mage")
	ui = current_scene.get_node("GameUI")
	check(ui.panels.trade.stock==offers and ui.panels.potion_stacks[2].charges==2,"Market or potions changed on load")
	await key(KEY_I)
	var view = ui.panels.inventory_panel
	await button(view.slots[current_scene.player.bag.slots.find("reserve")])
	check(view.action.disabled and ui.panels.potion_stacks[2].charges==2,"Mage consumed a Rage Potion")
	await key(KEY_ESCAPE)
	await visit("Stash",-1.7)
	var chest = ui.panels.trade.dialog
	for value in ["-3","0","2.5","bad","2503"]:
		chest.gold_amount.text = value
		await button(chest.deposit)
		check(chest.session.gold(true)==0 and chest.undo_button.disabled,"Invalid deposit accepted")
	chest.gold_amount.text = "1234"
	await button(chest.deposit)
	chest.gold_amount.text = "234"
	await button(chest.withdraw)
	check(chest.session.gold(true)==1000 and chest.session.gold(false)==1502,"Bulk gold transfer")
	for control in chest.frame.get_children():
		if control is Button and control.text=="100":
			await button(control)
	check(chest.gold_amount.text=="100","Gold preset did not fill the amount")
	var reserve = chest.bag_slots[chest.session.backpack.find("reserve")]
	await button(reserve)
	await button(reserve)
	check(reserve.item=="" and chest.session.staged.potions==[0,0,2],"Stashed reserve should release the backpack slot")
	await button(chest.escape_button)
	check(Save.read_stash().gold==1000 and Save.saved_runs().Mage.gold==1502,"Bulk transfer not committed")
	check(ui.panels.potion_stacks[2].charges==0 and ui.panels.flasks[1].charges==3,"Deposit changed Mana")
	check(not Save.capture_hero(ui).has("market_stock"),"Village offers added to portal luggage")
	current_scene.enter_portal(Court.CASTLE)
	await scene_changed
	check(not Save.capture(current_scene.get_node("GameUI")).has("market_stock"),"Old stock followed the hero out of town")
	current_scene.cleared = Court.SEALS
	current_scene.enter_portal()
	await scene_changed
	var restock: Array = current_scene.get_node("GameUI").panels.trade.stock
	check(current_scene.maps_cleared==1 and Catalog.valid_market_stock(restock),"No fresh market after combat")
	await start("Warrior")
	ui = current_scene.get_node("GameUI")
	current_scene.player.gold = 2
	await visit("Market",3.3)
	market = ui.panels.trade.dialog
	await button(market.potion_slots[2])
	await button(market.buy)
	check(ui.panels.flasks[1].charges==4 and current_scene.player.gold==0,"Warrior Rage purchase missed the hotbar")
	await key(KEY_ESCAPE)
	await visit("Stash",-1.7)
	chest = ui.panels.trade.dialog
	await button(chest.chest_slots[0])
	await button(chest.escape_button)
	check(ui.panels.flasks[1].charges==5 and Save.read_stash().potions[2]==1,"Shared Rage was not usable by Warrior")
	for path in [Save.slot_for("Mage"),Save.slot_for("Warrior"),Save.stash_path()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func run() -> void:
	await market_cycle()
	Save.legacy_slot = "user://test-trade-%s.save" % Time.get_ticks_usec()
	await drops()
	await trade()
	limits()
	await recovery()
	for path in [Save.slot_for("Mage"),Save.slot_for("Mage-2"),Save.slot_for("Warrior"),Save.stash_path()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not failed:
		print("PASS: gear drops, pickup, gold, shop, 20/50 slots, gear and flask transfers, full grids, cancel, migration, recovery and cross-class reload")
	quit(1 if failed else 0)
