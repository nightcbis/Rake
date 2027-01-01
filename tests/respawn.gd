extends "res://tests/minimap.gd"

const Save = preload("res://scripts/RunSave.gd")

func run() -> void:
	Save.legacy_slot = "user://test-respawn-%s.save" % Time.get_ticks_usec()
	set_meta("rake_destination",{"id":Court.OUTDOOR,"road_from":Court.VILLAGE,"hero":"Mage"})
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	await process_frame
	var w = current_scene
	var court = w.get_node("Court")
	var entry: Vector3 = court.arrival_position(Court.VILLAGE)
	check(w.checkpoint==entry and entry!=court.spawn_points[0],"Wrong road entrance")
	w.player.position = court.spawn_points[0]
	w.player.gold = 312
	w.population.enemies[0].hp = 1
	var seed_before: int = court.map_seed
	check(Save.write_run(w.get_node("GameUI"))==OK,"Save failed")
	set_meta("rake_resume",Save.saved_runs().Mage)
	reload_current_scene()
	await scene_changed
	w = current_scene
	check(w.player.position!=entry and w.checkpoint==entry,"Resume moved the checkpoint")
	w.damage_player(10000)
	await press(KEY_ESCAPE)
	var panels = w.get_node("GameUI").panels
	check(paused and not panels.pause_panel.visible and panels.has_node("Defeat"),"Death menu lost focus")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://respawn.png")
	await click(panels.find_child("Checkpoint",true,false))
	w = current_scene
	check(not paused and w.life==w.max_life and w.player.position.distance_to(entry)<0.2,"Checkpoint respawn failed")
	check(w.get_node("Court").map_seed==seed_before and w.population.enemies[0].hp==1 and w.player.gold==312,"Reset zone or character")
	w.damage_player(10000)
	await click(w.get_node("GameUI").panels.find_child("Town",true,false))
	w = current_scene
	check(not paused and w.life==w.max_life and w.get_node("Court").map_id==Court.VILLAGE,"Town respawn failed")
	check(w.zones.has(Court.OUTDOOR) and w.player.gold==312,"Lost previous zone or gold")
	DirAccess.remove_absolute(Save.slot_for("Mage"))
	if not failed:
		print("PASS: checkpoint, resume, defeat menu, town and zone state")
	quit(int(failed))
