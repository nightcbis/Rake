extends SceneTree
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func run() -> void:
	var world := load("res://scenes/Main.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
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
	world.foe.position = hero.position + Vector3.RIGHT
	Input.action_press("attack")
	for i in 125:
		await physics_frame
	Input.action_release("attack")
	check(world.enemy_life == 0 and world.life > 0, "Combat failed")
	if failed:
		quit(1)
		return
	print("PASS: camera, floor, movement, jump, landing, victory")
	quit()
