extends SceneTree

var preview := "amberwood"

# Run with a graphical Godot driver. No player saves or menu input are required.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("A graphical driver is required for the preview")
		quit(1)
		return
	var world = preload("res://scenes/Main.tscn").instantiate()
	var court = world.get_node("Court")
	court.map_id = court.OUTDOOR
	court.map_seed = 57320
	root.add_child(world)
	current_scene = world
	var ui = world.get_node("GameUI")
	RenderingServer.frame_post_draw.connect(_capture,CONNECT_ONE_SHOT)
	if "naming" in OS.get_cmdline_user_args():
		preview = "naming"
		ui.menu._select()
		ui.menu.cards[1].pressed.emit()
		ui.menu.name_input.text = "Senna"
		ui.menu.name_input.text_changed.emit("Senna")
		return
	ui.choose("Mage")
	if "loot" in OS.get_cmdline_user_args():
		preview = "loot"
		world.population.drop_gear(Vector3(-2,0,-0.75),"seven_sisters")
		world.population.drop_gear(Vector3(3.5,0,-4),"iron_encore")
		world.get_node("HUD/GearPickup")._physics_process(0.0)
		return
	ui.hide()
	world.mage.hud.hide()
	world.get_node("HUD").hide()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(court.river_x(-55),24,-42)
	camera.look_at(Vector3(court.river_x(-55),0,-55))
	camera.make_current()
	if "mobs" in OS.get_cmdline_user_args():
		preview = "mobs"
		world.player.hide()
		var kinds := ["Ironback","Thornling","Rune Golem","Lantern Wisp","Bone Reaver"]
		var shown := {}
		for unit in world.population.enemies:
			var index := kinds.find(unit.kind)
			unit.body.visible = index>=0 and not shown.has(index)
			if unit.body.visible:
				shown[index] = true
				unit.body.position = Vector3((index-2)*2.65-3,0,0)
				unit.body.rotation.y = PI+[1.01,0.28,-0.23,-0.46,-0.52][index]
		camera.fov = 40
		camera.position = Vector3(-3,5,10.8)
		camera.look_at(Vector3(-3,1.15,0))
	print("Amberwood preview ready")

func _capture() -> void:
	var image := root.get_texture().get_image()
	var path := "user://"+preview+".png"
	if image==null or image.is_empty() or image.save_png(path)!=OK:
		push_error("Could not capture "+preview)
		quit(1)
		return
	print("PASS: ",ProjectSettings.globalize_path(path))
	quit()
