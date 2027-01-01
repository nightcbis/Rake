extends "res://tests/menus.gd"

func dismiss(title: String) -> void:
	await process_frame
	var escapes: Array[Button] = []
	for control in current_scene.find_children("*","Button",true,false):
		if not control.is_visible_in_tree():
			continue
		if control.get_parent().name=="Controls" and control.focus_mode==Control.FOCUS_NONE: # Binding labels include X.
			continue
		if control.text=="Esc":
			escapes.append(control)
		check(control.text not in ["X","×","Close","Save","Save & Close","Save Game","Save controls"],title+" has an obsolete button")
	check(escapes.size()==1,title+" needs one Esc button")
	if escapes.size()!=1:
		return
	var esc := escapes.front() as Button
	var parent := esc.get_parent() as Control
	check(esc.position.y<32 and parent.size.x-esc.get_rect().end.x<32,title+" Esc is not at top right")
	await click("Esc")
	check(not is_instance_valid(esc) or not esc.is_visible_in_tree(),title+" did not dismiss")

func run() -> void:
	Save.legacy_slot = "user://test-windows-%s.save" % Time.get_ticks_usec()
	var w = Main.instantiate()
	root.add_child(w)
	current_scene = w
	var ui = w.get_node("GameUI")
	ui.menu._select()
	ui.menu._name_character("Necromancer")
	await dismiss("Character name")
	await dismiss("Class selection")
	ui.choose("Mage")
	var panels = ui.panels
	var hud = w.active_controller().hud
	for page in ["Bag","Spells","Talents"]:
		hud.toggle(page)
		await dismiss(page)
		check(not paused,page+" kept the game paused")
	var trade = panels.trade
	w.player.gold = 12
	trade._open_market()
	var shop = trade.dialog
	var before: int = panels.flasks[0].charges
	shop.potion_slots[0].pressed.emit()
	shop.buy.pressed.emit()
	await dismiss("Shop")
	check(panels.flasks[0].charges==before+1 and w.player.gold==10,"Lost shop purchase")
	trade._open_stash()
	trade.dialog.deposit.pressed.emit()
	await dismiss("Stash")
	check(w.player.gold==9 and Save.read_stash().gold==1,"Lost deposit on Esc")
	trade._open_crafting()
	await dismiss("Crafting")
	trade._open(trade.GemStation.new())
	await dismiss("Gem Station")
	panels.open_zone_map()
	panels._browse_world()
	await dismiss("World map")
	panels.world_map._confirm_reset(w)
	await dismiss("Reset confirmation")
	await dismiss("Zone map")
	panels._open_portal_menu()
	await dismiss("Waypoint")
	hud.toggle("Pause")
	panels._open_settings()
	panels._open_camera()
	await dismiss("Camera")
	panels._open_graphics()
	await dismiss("Graphics")
	panels._open_controls()
	await dismiss("Controls")
	await dismiss("Settings")
	panels.cheats.open()
	await dismiss("Cheats")
	panels._ask_leave(false)
	await dismiss("Leave confirmation")
	await dismiss("Pause")
	check(not paused,"Game did not resume")
	if not failed:
		print("PASS: top-right Esc controls, nested windows, shop purchases and stash deposits")
	quit(1 if failed else 0)
