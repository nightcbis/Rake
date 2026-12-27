extends SceneTree

# Exercise real input so this checks the link between the element chain,
# the mouse ray and the temporary scene created by each successful cast.
const Effect = preload("res://scripts/SpellEffects.gd")
const CASTS := {
	"Fire Blast": [KEY_Q], "Earth Shield": [KEY_E],
	"Water Stream": [KEY_R], "Wind Gust": [KEY_T],
	"Fireball": [KEY_Q, KEY_Q], "Stone Wall": [KEY_E, KEY_E]
}

func _initialize() -> void:
	run.call_deferred()

func _cast(keys: Array, point: Vector2) -> void:
	for code in keys:
		for down in [true, false]:
			var key := InputEventKey.new()
			key.keycode = code
			key.pressed = down
			Input.parse_input_event(key)
			await process_frame
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = point
		root.push_input(click, true)
		await process_frame

func run() -> void:
	var world := load("res://scenes/Main.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	for option in world.find_children("*", "Button", true, false):
		if option.text.begins_with("Mage"):
			option.pressed.emit()
			break
	await physics_frame
	await physics_frame
	var before := world.get_child_count()
	var court := world.get_node("Court")
	var pieces := court.get_child_count()
	var hero := world.get_node("Player")
	var target: Vector3 = hero.global_position
	target += Vector3(2.0, -target.y, -3.0)
	var count := 0
	for spell in CASTS:
		await _cast(CASTS[spell], root.get_camera_3d().unproject_position(target))
		count += 1
		var fx := world.get_child(-1) as Effect
		if not fx or fx.spell != spell or fx.target.distance_to(target) > 0.05 or fx.age <= 0.0:
			push_error("Missing or mistargeted effect for " + spell)
			quit(1)
			return
		if world.get_child_count() != before+count or fx.surface.get_surface_count() != 1:
			push_error("Expected one new effect with visible geometry for " + spell)
			quit(1)
			return
		if not hero.animator.current_animation in ["Strike", "Guard", "Channel"]:
			push_error("Missing casting animation for " + spell)
			quit(1)
			return
		if spell == "Water Stream":
			var hand := fx.origin
			hero.position.x += 0.8
			await process_frame
			await process_frame
			if fx.origin.distance_to(hand) < 0.4 or fx.target.distance_to(target) > 0.05:
				push_error("Water stream lost its source or aim while moving")
				quit(1)
				return
		var time := fx.age
		paused = true
		await process_frame
		await process_frame
		paused = false
		if fx.age != time:
			push_error("Animation advanced during pause for " + spell)
			quit(1)
			return
	for i in 160:
		await process_frame
	if hero.animator.current_animation != "Idle":
		push_error("Mage stayed in the last casting pose")
		quit(1)
		return
	if world.get_child_count() != before or court.get_child_count() != pieces:
		push_error("Cast left behind temporary effects or court geometry")
		quit(1)
		return
	print("PASS: all six mage casts, gestures, moving water source, aim, overlapping effects, pause and cleanup")
	quit()
