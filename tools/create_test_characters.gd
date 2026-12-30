extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Save = preload("res://scripts/RunSave.gd")
const Court = preload("res://scripts/Court.gd")
const LEVEL := 20

func _initialize() -> void:
	_generate.call_deferred()

func _already_created(hero: String, nickname: String) -> bool:
	for data in Save.saved_runs().values():
		if data.hero==hero and data.level==LEVEL and data.get("bag",{}).get("name","")==nickname:
			return true
	return false

func _generate() -> void:
	print("Rake test characters in ",OS.get_user_data_dir())
	for hero in Save.CLASSES:
		var nickname := "%s %d" % [hero,LEVEL]
		if _already_created(hero,nickname):
			print("Kept ",nickname)
			continue
		var world = Main.instantiate()
		world.get_node("Court").map_id = Court.VILLAGE
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		world.player.bag.character_name = nickname
		ui.choose(hero)
		var battle = world.population
		for i in range(1,LEVEL):
			battle._award_xp(battle.xp_per_level)
		world.active_controller().hud.shown_level = LEVEL
		await physics_frame
		await physics_frame
		# choose() normally reserves the first available slot. Recheck before
		# writing in case another character was saved while the scene loaded.
		ui.character_slot = Save.next_slot(hero)
		var id := Save.character_id(hero,ui.character_slot)
		var result := Save.write_run(ui)
		if result!=OK:
			push_error("Could not save %s (%s)" % [nickname,error_string(result)])
			quit(1)
			return
		var saved: Dictionary = Save.saved_runs().get(id,{})
		if saved.is_empty() or saved.hero!=hero or saved.level!=LEVEL or saved.bag.name!=nickname or saved.map_id!=Court.VILLAGE:
			push_error("Could not verify "+nickname)
			quit(1)
			return
		print("Created ",nickname," in ",Save.slot_for(id))
		world.queue_free()
		await process_frame
	print("PASS: all five level 20 characters are available under Load Game.")
	quit()
