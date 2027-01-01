extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Bindings = preload("res://scripts/Bindings.gd")
const CasterGlyph = preload("res://scripts/CasterGlyph.gd")
const GameUI = preload("res://scripts/GameUI.gd")
const Save = preload("res://scripts/RunSave.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func press(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func mouse(button: MouseButton, point := Vector2(640,350)) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = point
		event.pressed = down
		root.push_input(event,true)

func bind_key(panel, action: String, key: int) -> void:
	panel.buttons[action].pressed.emit()
	press(key)

func has_label(parent: Node, value: String) -> bool:
	for label in parent.find_children("*","Label",true,false):
		if label.text == value:
			return true
	return false

func edit_controls(ui, hud) -> void:
	press(KEY_ESCAPE)
	ui.panels._open_settings()
	ui.panels._open_controls()
	var panel = ui.panels.controls_panel
	check(panel.buttons.size()==Bindings.ACTIONS.size() and not panel.buttons.has("jump"),"Unexpected Controls rows")
	mouse(MOUSE_BUTTON_LEFT,panel.buttons.ability_3.get_global_rect().get_center())
	press(KEY_J)
	check(panel.buttons.ability_3.text=="J" and Bindings.label("ability_3")=="Q","Preview changed live binding or mouse capture failed")
	panel.open()
	press(KEY_ESCAPE)
	ui.panels._open_controls()
	check(panel.buttons.ability_3.text=="Q","Back retained unsaved edits")
	bind_key(panel,"ability_3",KEY_J)
	bind_key(panel,"ability_4",KEY_ESCAPE)
	check(panel.buttons.ability_3.text=="J" and panel.buttons.ability_4.text=="E","Cancelling capture lost earlier changes")
	bind_key(panel,"inventory",KEY_K)
	check(panel.swap_footer.visible and panel.swap_with=="talents","Missing conflict warning")
	press(KEY_ESCAPE)
	check(panel.buttons.inventory.text=="I","Cancelled swap applied")
	bind_key(panel,"inventory",KEY_K)
	panel._swap()
	check(panel.buttons.inventory.text=="K" and panel.buttons.talents.text=="I","Swap failed")
	bind_key(panel,"ability_1",KEY_H)
	bind_key(panel,"ability_2",KEY_Y)
	bind_key(panel,"special_ability",KEY_B)
	bind_key(panel,"world_map",KEY_U)
	check(panel.buttons.town_portal.text=="Z","Town portal default key")
	bind_key(panel,"town_portal",KEY_P)
	bind_key(panel,"camera_zoom_in",KEY_Z)
	panel.buttons.ability_4.pressed.emit()
	mouse(MOUSE_BUTTON_MIDDLE)
	panel.buttons.spellbook.pressed.emit()
	mouse(MOUSE_BUTTON_XBUTTON1)
	panel.buttons.flask_1.pressed.emit()
	mouse(MOUSE_BUTTON_XBUTTON2)
	panel.sensitivity.value = 130
	check(hud.shortcut_labels.Q.text=="Q" and ui.mouse_sensitivity==100 and ui.minimap.portal_button.keycap.text=="Z","Draft leaked to HUD")
	var path := GameUI.settings_path
	GameUI.settings_path = path+"/missing/settings.cfg"
	press(KEY_ESCAPE)
	check(panel.visible and Bindings.label("ability_3")=="Q" and hud.shortcut_labels.Q.text=="Q" and ui.mouse_sensitivity==100,"Failed save applied changes")
	GameUI.settings_path = path
	press(KEY_ESCAPE)
	check(not panel.visible and hud.shortcut_labels.Q.text=="J" and ui.mouse_sensitivity==130,"Save missed live HUD")
	ui.panels._open_controls()
	panel._defaults()
	check(panel.buttons.ability_3.text=="Q" and Bindings.label("ability_3")=="J","Defaults applied before Save")
	panel.open()
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	press(KEY_ESCAPE)
	check(not paused,"Could not leave Controls")
	press(KEY_Q)
	check(hud.master.chain.is_empty(),"Previous key still selects Fire")
	press(KEY_J)
	press(KEY_J)
	await process_frame
	await process_frame
	check(hud.master.prepared_spell=="Fireball" and hud.recipe.text=="J → J","Remapped Fireball recipe")
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_camera_3d().unproject_position(hud.master.hero.global_position+Vector3.FORWARD)
	root.push_input(motion,true)
	press(KEY_H)
	check(hud.master.casts.size()==1,"Keyboard cast failed: "+hud.master.message)
	press(KEY_Y)
	mouse(MOUSE_BUTTON_MIDDLE)
	check(hud.master.chain=="E","Mouse-bound rune or keyboard clear failed")
	press(KEY_Y)
	var camera = ui.get_node("Crosshair")
	var old_zoom: float = camera.target_distance
	press(KEY_Z)
	check(camera.target_distance<old_zoom and ui.town_portal.remaining==0,"Keyboard zoom failed or started the old portal bind")
	press(KEY_P)
	check(ui.town_portal.remaining>0,"Remapped town portal failed")
	ui.get_parent().damage_player(1)
	press(KEY_U)
	check(ui.panels.world_map!=null,"Remapped world map failed")
	press(KEY_U)
	check(not paused,"Remapped world map failed to close")

func run() -> void:
	GameUI.settings_path = "user://test-bindings-%s.cfg" % Time.get_ticks_usec()
	var old := ConfigFile.new()
	old.set_value("bindings","mage_fire",[{"type":"key","keycode":KEY_K}])
	old.set_value("bindings","mage_cast",[{"type":"mouse","button":2}])
	old.set_value("bindings","mage_clear",[{"type":"mouse","button":1}])
	Bindings.restore(old)
	check(Bindings.slot_label("Q")=="K" and Bindings.label("talents")=="Q","Legacy K and Talents conflict")
	check(Bindings.slot_label("M1")=="M2" and Bindings.slot_label("M2")=="M1","Legacy mouse swap")
	for who in Save.CLASSES:
		InputMap.load_from_project_settings()
		var world = Main.instantiate()
		world.get_node("Court").map_id = 0
		world.get_node("Court").map_seed = 57315
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		ui.choose(who)
		var a = world.active_controller()
		var hud = a.hud
		await process_frame
		await process_frame
		if who=="Mage":
			await edit_controls(ui,hud)
		check(ui.minimap.portal_button.keycap.text=="P",who+" portal key did not update or reload")
		check(hud.shortcut_labels.M1.text=="H" and hud.shortcut_labels.Q.text=="J" and hud.shortcut_labels.E.text=="M3",who+" HUD keys")
		check(hud.travel_key.text=="B" and hud.flask_keys[0].text=="M5" and ui.minimap.menu_buttons.spellbook.keycap.text=="M4",who+" secondary shortcuts")
		mouse(MOUSE_BUTTON_XBUTTON1)
		check(hud.page=="Spells",who+" mouse-bound spellbook")
		if hud.overlay:
			if who=="Mage":
				check(has_label(hud.overlay,"J → J") and has_label(hud.overlay,"J·J"),"Spellbook recipe mismatch")
			else:
				check(not has_label(hud.overlay,"H") and not has_label(hud.overlay,"J") and not has_label(hud.overlay,"M3"),who+" spellbook still shows keys")
				check(has_label(hud.overlay,"Equipped") and has_label(hud.overlay,"Locked"),who+" missing skill states")
			if who=="Necromancer":
				var keys := []
				for icon in hud.overlay.find_children("*","Control",true,false):
					if icon is CasterGlyph:
						keys.append(icon.key)
						var slot: String = a.loadout.slot_for(icon.key)
						check(has_label(icon.get_parent(),a.BOOK[icon.key].title),"Wrong spellbook title for "+icon.key)
						if slot:
							check(icon.tint==hud.icons[slot].tint,"Wrong spellbook icon for "+icon.key)
				check(keys==a.BOOK.keys(),"Missing Necromancer spellbook icons")
		mouse(MOUSE_BUTTON_XBUTTON1)
		check(not paused,who+" book toggle")
		press(KEY_K)
		check(hud.page=="Bag",who+" swapped inventory")
		press(KEY_I)
		check(hud.page=="Talents",who+" swapped talents")
		press(KEY_ESCAPE)
		world.life = 10
		mouse(MOUSE_BUTTON_XBUTTON2)
		check(world.life==85,who+" mouse potion")
		if who!="Mage":
			press(KEY_H)
			check(a.shots.size()==1 if who=="Necromancer" else a.cooldowns.M1>0,who+" rebound attack")
		var hero := Save.capture_hero(ui)
		check(hero.get("hero")==who and not hero.has("jump"),who+" broken character capture")
		if who=="Druid":
			hud.toggle("Pause")
			ui.panels._open_settings()
			ui.panels._open_controls()
			ui.panels.controls_panel._defaults()
			ui.panels.controls_panel._save()
			check(hud.shortcut_labels.Q.text=="Q" and hud.shortcut_labels.M1.text=="M1","Restore defaults missed HUD")
		root.remove_child(world)
		world.free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameUI.settings_path))
	if not failed:
		print("PASS: staged bindings, swaps, migration, failed save, reload, five class HUDs, spellbooks and gameplay")
	quit(1 if failed else 0)
