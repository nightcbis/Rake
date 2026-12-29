extends SceneTree

const Save = preload("res://scripts/RunSave.gd")
const Inventory = preload("res://scripts/Inventory.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func key(code: Key, unicode := 0) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = unicode
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	root.push_input(event,true)
	await process_frame

func click(button: Button) -> void:
	var pos := button.get_global_rect().get_center()
	await mouse(pos,true)
	await mouse(pos,false)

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

func start(hero: String) -> void:
	var scene = load("res://scenes/Main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.get_node("GameUI").choose(hero)
	await physics_frame
	await physics_frame

func mage() -> void:
	await start("Mage")
	var w = current_scene
	var ui = w.get_node("GameUI")
	var panels = ui.panels
	var view = panels.inventory_panel
	var bag: Inventory = w.player.bag
	w.player.gold = 9
	w.life = 50
	await key(KEY_I)
	check(paused and view.visible and view.slots.size()==20 and bag.slots.count("")==11,"Missing slots")
	for kind in ["Helmet","Weapon","Armor","Legs","Shoes","Ring","Charm"]:
		check(view.equipment[kind].item=="" and view.equipment[kind].is_visible_in_tree(),"Missing empty "+kind+" slot")
	check(view.gold_label.text.ends_with("9") and view.values[2].text=="25","Starting stats")
	var facing: float = w.player.hero_model.rotation.y
	var angle: float = view.preview.model.rotation.y
	await drag(view.portrait,view.portrait.get_global_rect().get_center()+Vector2(80,0))
	check(view.preview.model.rotation.y!=angle and w.player.hero_model.rotation.y==facing,"Rotating the preview changed the player")
	await drag(view.slots[6],view.equipment.Helmet.get_global_rect().get_center())
	await drag(view.slots[0],view.equipment.Weapon.get_global_rect().get_center())
	check(bag.worn.is_empty() and bag.slots[6]=="sword" and bag.slots[0]=="health" and w.life==50,"Incompatible drops changed inventory")
	await drag(view.slots[6],view.equipment.Weapon.get_global_rect().get_center())
	check(bag.slots[6]=="" and view.equipment.Weapon.item=="sword" and view.values[2].text=="29","Equipping weapon by drag")
	await drag(view.equipment.Weapon,view.slots[1].get_global_rect().get_center())
	check(view.equipment.Weapon.item=="sword" and bag.slots[1]=="resource","Overwrote an occupied backpack cell")
	await drag(view.equipment.Weapon,view.slots[18].get_global_rect().get_center())
	check(view.equipment.Weapon.item=="" and bag.slots[18]=="sword" and view.values[2].text=="25","Dragging weapon back to bag")
	await drag(view.slots[2],view.slots[19].get_global_rect().get_center())
	check(bag.slots[2]=="" and bag.slots[19]=="ring" and bag.worn.is_empty(),"Moving to an empty slot")
	await drag(view.slots[0],view.slots[19].get_global_rect().get_center())
	check(bag.slots[0]=="ring" and bag.slots[19]=="health" and w.life==50 and bag.worn.is_empty(),"Swap consumed or equipped an item")
	await drag(view.slots[19],Vector2(1180,200))
	check(bag.slots[19]=="health" and panels.flasks[0].charges==5,"Dropping outside lost a potion")
	await click(view.slots[0])
	check(bag.worn==["ring"] and view.values[2].text=="27","Ring damage")
	await click(view.action)
	check(bag.worn.is_empty() and view.values[2].text=="25","Unequipping from details")
	for i in [0,3,4,5]:
		await click(view.slots[i])
	check(w.player.speed==7 and view.values[4].text=="7" and view.values[3].text=="15%","Boots and vest")
	check(w.life==50 and w.max_life==120 and w.mage.hud.bars[0].max_value==120,"Charm and health bar")
	w.life = 10
	await click(view.slots[19])
	check(w.life==100 and panels.flasks[0].charges==4 and view.values[0].text=="100 / 120","Moved potion and bonus health")
	w.damage_player(20)
	check(w.life==83,"Armor mitigation")
	w.restore_life(100)
	check(w.life==120,"Healing was capped at base life")
	await click(view.equipment.Charm)
	check(w.max_life==100 and w.life==100,"Removing the charm must cap current health")
	await click(view.slots[bag.slots.find("charm")])
	await drag(view.slots[7],view.equipment.Legs.get_global_rect().get_center())
	await click(view.slots[8])
	await click(view.slots[18])
	check(view.equipment.Helmet.item=="helm" and view.equipment.Legs.item=="leggings" and view.equipment.Armor.item=="vest","Armor pieces displayed in wrong slots")
	check(view.equipment.Shoes.item=="boots" and view.equipment.Ring.item=="ring" and view.equipment.Charm.item=="charm","Missing equipped items")
	check(bag.slots.count("")==18 and bag.worn.size()==7,"Equipped items still use backpack space")
	check(view.values[2].text=="31" and view.values[3].text=="28%","Gear damage and armor totals")
	w.damage_player(25)
	check(w.life==82,"Armor pieces did not reduce incoming damage together")
	await click(view.name_button)
	view.editor.text = "Nora"
	view.editor.caret_column = 4
	await key(KEY_I,105)
	await key(KEY_ENTER)
	check(paused and view.visible and bag.character_name=="Norai" and not view.editor.visible,"Renaming triggered a hotkey")
	await click(view.name_button)
	view.editor.text = "Cancel"
	await key(KEY_ESCAPE)
	check(paused and view.visible and bag.character_name=="Norai" and not view.editor.visible,"Esc did not cancel renaming")
	await key(KEY_I)
	check(not paused and view.preview==null,"Preview still open")
	var snapshot := bag.snapshot()
	check(Inventory.valid(snapshot),"Valid inventory rejected")
	var duplicate := snapshot.duplicate(true)
	duplicate.worn.append("ring")
	check(not Inventory.valid(duplicate),"Duplicate worn item allowed")
	check(Save.write_run(ui)==OK,"Save failed")
	var disk = Save.saved_runs()["Mage"]
	check(disk.bag==snapshot,"On-disk gear")
	var old = disk.duplicate(true)
	old.erase("bag")
	check(not Save._validated_run(old).is_empty(),"Old save rejected")
	var legacy := Inventory.new()
	legacy.restore({},old.boots)
	check(legacy.worn==["boots"] and not legacy.slots.has("boots") and legacy.slots.size()==20,"Old boots not preserved")
	var prior := {"name":"Mira","slots":["health","resource","ring","vest","boots","charm"],"worn":["boots","ring"]}
	while prior.slots.size()<20:
		prior.slots.append("")
	prior.slots[19] = prior.slots[3]
	prior.slots[3] = ""
	check(Inventory.valid(prior),"Old backpack rejected")
	legacy.restore(prior,true)
	check(Inventory.valid(legacy.snapshot()) and legacy.character_name=="Mira" and legacy.slots[19]=="vest","Lost prior item positions or character name")
	check(legacy.equipped_in("Shoes")=="boots" and legacy.equipped_in("Ring")=="ring" and legacy.slots.has("sword"),"Old worn flags or new starter equipment missing")
	set_meta("rake_resume",disk)
	reload_current_scene()
	await scene_changed
	w = current_scene
	check(w.player.bag.snapshot()==snapshot and w.player.speed==7 and w.max_life==120,"Reloaded gear")
	w.enter_portal(0)
	await scene_changed
	w = current_scene
	check(w.player.bag.snapshot()==snapshot and w.player.speed==7 and w.max_life==120,"Portal changed gear or slot positions")
	var target = w.population.enemies[0]
	var before: int = target.hp
	w.population.hurt(target,5)
	check(target.hp==before-11,"Sword and ring did not affect combat")
	await key(KEY_I)
	view = w.get_node("GameUI").panels.inventory_panel
	check(view.equipment.Weapon.item=="sword" and view.values[3].text=="28%","Equipped slots missing after reload and travel")
	await click(view.equipment.Shoes)
	check(w.player.speed==6,"Removing saved boots left a speed bonus")
	await key(KEY_ESCAPE)

func other_class(hero: String) -> void:
	await start(hero)
	var w = current_scene
	var view = w.get_node("GameUI").panels.inventory_panel
	await key(KEY_I)
	check(view.preview.model and view.name_button.text==hero and w.player.bag.worn.is_empty(),hero+" preview or bag leaked between characters")
	var damage := int(view.values[2].text)
	await click(view.slots[2])
	check(damage>0 and int(view.values[2].text)==damage+(10 if hero=="Necromancer" else 2),hero+" damage")
	if hero=="Warrior":
		await click(view.slots[1])
		check(w.warrior.rage==25 and view.values[1].text=="25 / 100","Rage potion")
	await key(KEY_ESCAPE)
	if hero=="Druid":
		w.druid.set_form(true,false)
		await key(KEY_I)
		check(view.captions[2].text.contains("Fang") and view.values[2].text=="15" and view.values[4].text=="7.5","Wolf stats")
		await key(KEY_ESCAPE)
	elif hero=="Necromancer":
		w.necromancer._enter_lich(12)
		await key(KEY_I)
		check(view.preview.model.get_script()==w.necromancer.lich.get_script(),"Lich preview")
		await key(KEY_ESCAPE)

func run() -> void:
	Save.legacy_slot = "user://test-inventory-%d.save" % Time.get_ticks_usec()
	await mage()
	current_scene.queue_free()
	await process_frame
	for hero in ["Warrior","Rogue","Druid","Necromancer"]:
		await other_class(hero)
		current_scene.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for("Mage")))
	if not failed:
		print("PASS: 20 slots, equipment drag/drop, gear bonuses, potions, 3D previews, renaming, migration, save/load and portal travel")
	quit(1 if failed else 0)
