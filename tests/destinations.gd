extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Save = preload("res://scripts/RunSave.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		failed = true

func click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = point
		root.push_input(event,true)
		await process_frame
	await process_frame

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func run() -> void:
	for id in Court.COMBAT_COUNT:
		var who: String = Save.CLASSES.keys()[id % Save.CLASSES.size()]
		var w = Main.instantiate()
		root.add_child(w)
		current_scene = w
		var ui = w.get_node("GameUI")
		ui.choose(who)
		var panels = ui.panels
		w.last_map = 0 # The first selection deliberately revisits the map just cleared.
		w.maps_cleared = 2
		w.population._award_xp(249)
		w.life = 72
		w.player.position.x += id*0.5
		# Keep the portal below the HUD shortcuts in the overhead view.
		w.player.position.z -= 2
		await physics_frame
		await physics_frame
		var center: Vector3 = w.get_node("Court").portal.global_position
		var camera := root.get_camera_3d()
		var point := camera.unproject_position(center)
		if who == "Mage":
			w.mage.prepare("Q")
			await click(camera.unproject_position(center+Vector3(2,1.7,0)),MOUSE_BUTTON_RIGHT)
			check(not paused and w.mage.chain.is_empty(),"A click outside the rim should clear the spell")
			w.mage.prepare("Q")
			w.mage.prepare("Q")
			await click(point,MOUSE_BUTTON_RIGHT)
			check(paused and panels.portal_menu != null and w.mage.chain=="QQ","Portal click consumed the prepared spell or failed to open")
			await key(KEY_I)
			check(not panels.inventory_panel.visible,"Inventory opened behind the map picker")
			await key(KEY_ESCAPE)
			check(not paused and panels.portal_menu==null and not w.won,"Escape should return to the village")
		await click(point,MOUSE_BUTTON_RIGHT)
		if not paused or not panels.portal_menu:
			check(false,who+" could not open the village portal")
			break
		var rows = panels.portal_menu.find_children("*","Button",true,false)
		check(rows.size()==Court.COMBAT_COUNT+1,"Expected all combat maps and Cancel")
		for i in Court.COMBAT_COUNT:
			check(rows[i].text==Court.NAMES[i] and rows[i].is_visible_in_tree(),"Wrong destination at row "+str(i))
			check(root.get_visible_rect().encloses(rows[i].get_global_rect()),"Destination outside the viewport")
		if id == 0:
			await click(rows.back().get_global_rect().get_center())
			check(not paused and panels.portal_menu==null and not w.won,"Cancel should return to the village")
			await click(point,MOUSE_BUTTON_RIGHT)
			rows = panels.portal_menu.find_children("*","Button",true,false)
		await click(rows[id].get_global_rect().get_center())
		await process_frame
		w = current_scene
		check(not paused and w.get_node("Court").map_id==id,"Did not enter "+Court.NAMES[id])
		check(w.get_node("GameUI").chosen_class==who and w.life==72 and w.maps_cleared==2,"Travel changed hero or awarded a clear")
		check(w.population.level==3 and w.population.xp==9 and w.population.enemies.size()==(20 if id<=Court.OUTDOOR else 21),"Lost progress or missing encounter")
		if who == "Mage":
			check(w.mage.prepared_spell=="Fireball","Travel lost the prepared spell")
		if id == 0:
			var court = w.get_node("Court")
			court.dungeon.boss_defeated = true
			w.guarding = false
			w._refresh()
			w.player.position = court.exit_position+Vector3.BACK*3
			await physics_frame
			await physics_frame
			await click(root.get_camera_3d().unproject_position(court.portal.global_position),MOUSE_BUTTON_RIGHT)
			check(court.portal.visible and not paused and w.mage.chain.is_empty(),"Combat exits should leave right-click to the hero")
		root.remove_child(w)
		w.free()
	if not failed:
		print("PASS: village portal clicks, cancellation, all destinations, replay and hero carryover")
	quit(1 if failed else 0)
