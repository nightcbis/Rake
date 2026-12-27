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
	Input.action_press("jump")
	for i in 8:
		await physics_frame
	Input.action_release("jump")
	check(hero.position.y > 0.4, "Jump failed")
	for i in 55:
		await physics_frame
	check(hero.is_on_floor(), "Landing failed")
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
		click.position = Vector2(640, 520)
		Input.parse_input_event(click)
		await process_frame
	check(world.enemy_life < 4 and world.life > 0, "Combat failed")
	if failed:
		quit(1)
		return
	print("PASS: camera, floor, movement, jump, landing, opening combat")
	quit()
