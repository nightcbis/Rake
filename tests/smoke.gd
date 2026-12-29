extends SceneTree
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func run() -> void:
	var world := load(ProjectSettings.get_setting("application/run/main_scene")).instantiate() as Node3D
	# The full-range blink assertion requires a straight, unobstructed approach.
	# tests/dungeon.gd covers all five caves and tests/casters.gd checks collisions.
	world.get_node("Court").map_id = 0
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	for option in current_scene.find_children("*", "Button", true, false):
		if option.text.begins_with("Mage"):
			option.pressed.emit()
			break
	var hero := world.get_node("Player") as CharacterBody3D
	for i in 5:
		await physics_frame
	check(root.get_camera_3d() != null and hero.is_on_floor(), "Camera or floor missing")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://court.png")
	Input.action_press("forward")
	for i in 10:
		await physics_frame
	Input.action_release("forward")
	check(hero.position.z < 1.5, "Movement failed")
	Input.action_press("caster_move")
	await physics_frame
	await physics_frame
	Input.action_release("caster_move")
	check(hero.visible and hero.travel_cooldown==0, "Level 1 Mage used Blink")
	world.mage.battle.level = world.mage.battle.level_for("Space")
	await physics_frame
	var before := hero.position
	Input.action_press("forward")
	Input.action_press("caster_move")
	await physics_frame
	await physics_frame
	Input.action_release("forward")
	Input.action_release("caster_move")
	check(not hero.visible and hero.position.y<0.1, "Mage did not vanish on the ground")
	for i in 10:
		await physics_frame
	check(hero.visible and (hero.position-before).dot(-root.get_camera_3d().basis.z.slide(Vector3.UP).normalized())>3.8 and hero.is_on_floor(), "Mage blink failed")
	var mage := world.find_child("Mage", true, false)
	check(mage != null, "Mage missing")
	if mage:
		var q := InputEventKey.new()
		q.keycode = KEY_Q
		q.pressed = true
		Input.parse_input_event(q)
		await process_frame
		var q2 := q.duplicate()
		Input.parse_input_event(q2)
		await process_frame
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		# The close shoulder view can place the guardian’s lower body behind the hotbar.
		click.position = root.get_camera_3d().unproject_position(world.foe.global_position+Vector3.UP*1.65)
		root.push_input(click, true)
		# Wait for the aimed projectile to reach the guardian.
		for i in 39:
			await physics_frame
	check(world.enemy_life < world.guardian_max_life and world.life > 0, "Combat failed")
	if failed:
		quit(1)
		return
	print("PASS: camera, floor, movement, grounded blink, opening combat")
	quit()
