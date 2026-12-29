extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Village = preload("res://scripts/Village.gd")
const Save = preload("res://scripts/RunSave.gd")
const Stash = preload("res://scripts/Stash.gd")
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

func drops() -> void:
	for who in Save.CLASSES:
		await start(who,0)
		var battle = current_scene.population
		var victim = battle.enemies[0]
		battle.hurt(victim,999)
		battle.hurt(victim,999)
		battle.hurt(battle.boss,999)
		check(battle.gold_drops.size()==2,who+" should get one drop per kill")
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
	battle.hurt(victim,999)
	for i in 35:
		await physics_frame
	var value: int = battle.gold_drops[0].amount
	check(w.player.gold==0 and Save.write_run(ui)==OK,"Save with uncollected gold")
	await resume("Mage")
	w = current_scene
	battle = w.population
	check(battle.gold_drops.size()==1 and battle.gold_drops[0].amount==value,"Lost a drop on reload")
	w.player.position = battle.gold_drops[0].position.slide(Vector3.UP)
	for i in 45:
		await physics_frame
	check(w.player.gold==value and battle.gold_drops.is_empty(),"Nearby gold was not collected exactly once")
	check(Save.write_run(w.get_node("GameUI"))==OK,"Save after collecting gold")
	await resume("Mage")
	w = current_scene
	check(w.player.gold==value and w.population.gold_drops.is_empty(),"Reload duplicated or lost gold")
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
	check(market.stock_slots.size()==50 and market.bag_slots.size()==20,"Market grid sizes")
	for slot in market.bag_slots:
		check(slot.item==w.player.bag.slots[slot.index],"Backpack order")
	await button(market.stock_slots[49])
	check(market.buy.disabled,"Unaffordable item")
	await button(market.stock_slots[0])
	var free_slot: int = w.player.bag.slots.find("")
	await button(market.buy)
	check(w.player.gold==7 and market.bag_slots[free_slot].item==market.selected.item and w.player.bag.slots[free_slot]==market.selected.item,"Market purchase")
	await button(market.bag_slots[free_slot])
	await button(market.sell)
	check(w.player.gold==8 and w.player.bag.slots[free_slot]=="" and not market.sell.visible,"Sell gear once")
	check(market.potion_slots.size()==2,"Missing potion stock")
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
	await button(chest.save_button)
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
	check(chest.session.staged.potions[1]==1 and chest.save_button.disabled,"Warrior took an unusable flask")
	await button(chest.withdraw)
	await button(chest.chest_slots[0])
	await drag(chest.chest_slots[49],chest.bag_slots[12].get_global_rect().get_center())
	await button(chest.save_button)
	check(current_scene.player.gold==1 and Save.read_stash().gold==1,"Warrior withdrawal")
	check(current_scene.player.bag.slots.count("sword")==2 and Save.read_stash().slots[49]=="","Shared gear transfer")
	await resume("Mage")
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
	check(shop.dialog.save_button.disabled and Save.read_stash().is_empty(),"Damaged stash could be overwritten")
	await key(KEY_ESCAPE)
	check(Save.saved_runs().size()==2,"Damaged stash hid character slots")

func run() -> void:
	Save.legacy_slot = "user://test-trade-%s.save" % Time.get_ticks_usec()
	await drops()
	await trade()
	limits()
	await recovery()
	for path in [Save.slot_for("Mage"),Save.slot_for("Warrior"),Save.stash_path()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not failed:
		print("PASS: gold, shop, 20/50 slots, gear and flask transfers, full grids, cancel, migration, recovery and cross-class reload")
	quit(1 if failed else 0)
