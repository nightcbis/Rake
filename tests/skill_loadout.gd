extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Bindings = preload("res://scripts/Bindings.gd")
const Save = preload("res://scripts/RunSave.gd")
const GameUI = preload("res://scripts/GameUI.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func motion(pos: Vector2, delta := Vector2.ZERO) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.relative = delta
	if delta!=Vector2.ZERO:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)

func mouse(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.pressed = down
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event,true)

func drag(source: Control, target: Vector2) -> void:
	var start := source.get_global_rect().get_center()
	motion(start)
	mouse(start,true)
	motion(start+Vector2(18,0),Vector2(18,0))
	await process_frame
	motion(target,target-start-Vector2(18,0))
	await process_frame
	mouse(target,false)
	await process_frame

func run() -> void:
	var prefix := "user://test-loadout-%s" % Time.get_ticks_usec()
	GameUI.settings_path = prefix+".cfg"
	Save.legacy_slot = prefix+".save"
	for who in ["Necromancer","Warrior","Rogue","Druid"]:
		var world = Main.instantiate()
		world.get_node("Court").map_id = 0
		world.get_node("Court").map_seed = 57315
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		ui.choose(who)
		var a = world.active_controller()
		var layout = a.loadout
		var hud = a.hud
		var bindings := Bindings.defaults()
		var key := InputEventKey.new()
		key.keycode = KEY_J
		key.pressed = true
		bindings.ability_3 = key
		Bindings.apply(bindings)
		ui.bindings_changed.emit()
		await process_frame
		await process_frame
		var primary: String = hud.titles.M1.text
		var previous: String = hud.titles.Q.text
		var tint: Color = hud.icons.M1.tint
		var destination: Vector2 = hud.buttons.Q.get_global_rect().get_center()
		hud.toggle("Spells")
		await process_frame
		await process_frame
		check(hud.skill_list.get_global_rect().end.y<hud.travel.position.y,who+" book covers HUD")
		await drag(hud.book_rows.Q,hud.buttons.M1.get_global_rect().get_center())
		check(layout.skill_for("M1")=="M1",who+" equipped a locked skill")
		await drag(hud.book_rows.M1,Vector2(15,480))
		check(layout.skill_for("M1")=="M1",who+" invalid drop changed layout")
		await drag(hud.book_rows.M1,destination)
		check(layout.skill_for("Q")=="M1" and layout.skill_for("M1")=="Q",who+" book drag failed")
		check(hud.titles.Q.text==primary and hud.icons.Q.tint==tint and hud.titles.M1.text==previous,who+" stale HUD")
		check(hud.book_status.M1.text=="Equipped" and hud.book_status.Q.text=="Locked" and hud.shortcut_labels.Q.text=="J",who+" stale status")
		check(hud.buttons.M1.disabled and not hud.buttons.Q.disabled and paused,who+" unlock or pause changed")
		hud.close()
		await process_frame
		motion(Vector2(640,350))
		root.push_input(key,true)
		if who in ["Druid","Warrior"]:
			check(a.repeat_action=="ability_3",who+" repeat still bound to original action")
			Input.action_press("ability_3")
			a.cooldowns.M1 = 0.0
			await physics_frame
			await physics_frame
			Input.action_release("ability_3")
			check(a.cooldowns.M1>0,who+" held attack did not repeat")
		key.pressed = false
		root.push_input(key,true)
		hud._refresh()
		check(a.spear_cooldown>0 if who=="Necromancer" else a.cooldowns.M1>0,who+" J did not cast the equipped skill")
		check(hud.buttons.Q.disabled and hud.timers.Q.value<1,who+" cooldown shown on wrong slot")
		if who=="Necromancer":
			a.spear_cooldown = 0
		else:
			a.cooldowns.M1 = 0.0
		hud._refresh()
		motion(destination)
		mouse(destination,true)
		mouse(destination,false)
		check(a.spear_cooldown>0 if who=="Necromancer" else a.cooldowns.M1>0,who+" clicking the reassigned slot failed")
		a.battle.level = 20
		hud.toggle("Spells")
		await process_frame
		await drag(hud.buttons.Q,hud.buttons.E.get_global_rect().get_center())
		check(layout.skill_for("E")=="M1" and hud.buttons.E.disabled and hud.timers.E.value<1,who+" hotbar drag cleared cooldown")
		if who=="Druid":
			hud.preview.find_children("*","Button",true,false)[0].pressed.emit()
			await process_frame
			await drag(hud.book_rows.M1,destination)
			check(hud.preview_wolf and hud.titles.Q.text=="Thorn Dart" and not a.wolf_form,"Preview changed live form")
			a.set_form(true,false)
			check(hud.titles.Q.text=="Fang" and hud.titles.M1.text=="Human Form","Form lost assignments")
		hud.close()
		var saved: Dictionary = layout.snapshot()
		var carried := Save.capture_hero(ui)
		check(Save.write_run(ui)==OK,who+" save failed")
		var disk := Save.saved_runs()
		check(disk.has(who) and disk[who].skill_slots==saved,who+" disk layout missing")
		layout.restore({"Q":"bad"})
		check(layout.skill_for("M1")=="M1",who+" invalid layout fallback")
		Save.restore_hero(ui,carried,true)
		check(layout.snapshot()==saved and hud.titles.M1.text==("Human Form" if who=="Druid" else previous),who+" portal restore")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.slot_for(who)))
		hud.toggle("Spells")
		await process_frame
		await process_frame
		check(hud.book_rows.size()==11 and hud.buttons.size()==6,who+" book or hotbar count")
		var last: Vector2 = hud.buttons.T.get_global_rect().get_center()
		for i in range(6,11):
			var skill: String = layout.catalog.keys()[i]
			check(a.battle.level_for(skill)==i+2 and layout.slot_for(skill)=="",who+" extra skill unlock order")
			hud.skill_list.scroll_vertical = 312
			await process_frame
			await drag(hud.book_rows[skill],last)
			check(layout.skill_for("T")==skill and hud.book_status.T.text=="Off bar",who+" could not equip "+skill)
			check(hud.titles.T.text==layout.catalog[skill].title and hud.book_status[skill].text=="Equipped","Stale title or status "+skill)
			layout.restore(layout.snapshot())
			check(layout.skill_for("T")==skill,"Lost saved skill "+skill)
			hud.skill_list.scroll_vertical = 0
			await process_frame
			await drag(hud.book_rows.T,last)
			check(layout.skill_for("T")=="T" and hud.book_status[skill].text=="Off bar",who+" could not restore slot")
		hud.close()
		world.queue_free()
		await process_frame
	if not failed:
		print("PASS: four skill books, drag and drop, unlocks, held skills, bindings, cooldowns, forms, saves and larger rosters")
	quit(1 if failed else 0)
