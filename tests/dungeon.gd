extends SceneTree

const MOVE := ["left", "right", "forward", "back"]

func _initialize() -> void:
	run.call_deferred()

func _stop_moving() -> void:
	for action in MOVE:
		Input.action_release(action)

func _fireball(camera: Camera3D, target: Vector3) -> void:
	for i in 2:
		for down in [true,false]:
			var q := InputEventKey.new()
			q.keycode = KEY_Q
			q.pressed = down
			Input.parse_input_event(q)
			await process_frame
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = camera.unproject_position(target)
		Input.parse_input_event(click)
		await process_frame

func run() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var args := OS.get_cmdline_user_args()
	var seed_base := 57315 if args.is_empty() else int(args[0])
	for id in 5:
		var game := scene.instantiate() as Node3D
		var court := game.get_node("Court")
		court.map_id = id
		court.map_seed = seed_base+id
		root.add_child(game)
		current_scene = game
		for option in game.find_children("*","Button",true,false):
			if option.text.begins_with("Mage"):
				option.pressed.emit()
				break
		var hero := game.get_node("Player") as CharacterBody3D
		var camera := game.get_node("Camera3D") as Camera3D
		await physics_frame
		await physics_frame
		var frames := 0
		var kills := 0
		var route: Array[Vector3] = []
		var checkpoints := {}
		for d in range(0,court.stride*25+1):
			var offset_x := 0.0
			if "galleries" in args:
				for gallery: Vector2i in court.galleries:
					var x: float = court._at(gallery.x).x+gallery.y*9.4
					offset_x += (x-court._at(d).x)*(1.0-smoothstep(3.5,10.5,absf(d-gallery.x)))
			route.append(court._at(d,offset_x))
			if d > 0 and d%(court.stride*5) == 0:
				checkpoints[route.size()-1] = d/(court.stride*5)
		route.append(court.exit_position)
		for i in route.size():
			var start := frames
			while not game.won:
				await physics_frame
				frames += 1
				_stop_moving()
				if game.life <= 0 or frames-start > 520 or hero.position.y < -0.5:
					push_error("Cave %d blocked at %d: %s to %s, seals %d" % [id,i,hero.position,route[i],game.cleared])
					quit(1)
					return
				if game.guarding and hero.position.distance_to(game.foe.position) < 6.0:
					await _fireball(camera,game.foe.global_position)
					if not game.guarding:
						kills += 1
					continue
				var offset := route[i]-hero.position
				offset.y = 0
				if offset.length() < 0.18:
					break
				var direction := offset.normalized()
				Input.action_press("left" if direction.x<0 else "right",absf(direction.x))
				Input.action_press("forward" if direction.z<0 else "back",absf(direction.z))
			if checkpoints.has(i) and (game.cleared != checkpoints[i] or is_instance_valid(court.gates[checkpoints[i]-1])):
				push_error("Cave %d failed at gate %d" % [id,checkpoints[i]])
				quit(1)
				return
		_stop_moving()
		if not game.won or game.cleared != 5 or kills != 6 or not hero.is_on_floor():
			push_error("Incomplete run in cave %d, kills %d, seals %d" % [id,kills,game.cleared])
			quit(1)
			return
		print("PASS: ",court.NAMES[id]," seed ",court.map_seed," • six fights, five gates, exit • ",frames," movement frames")
		root.remove_child(game)
		game.free()
	quit()
