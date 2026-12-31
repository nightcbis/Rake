extends CharacterBody3D

signal strike
signal skill_used
signal dash_started(from: Vector3, to: Vector3)
signal dash_step(from: Vector3, to: Vector3)
@export var base_speed := 6.0
@onready var animator := $Hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
var cooldown := 0.0
var passives := preload("res://scripts/Passives.gd").new()
var gold := 0
var bag := preload("res://scripts/Inventory.gd").new(passives.gems)
var speed: float:
	get:
		return base_speed+bag.bonus("speed")
var hero_model: Node3D
var cast_animation: StringName

const TRAVEL_RANGE := 4.0
const TRAVEL_COOLDOWN := 2.0
const BLINK_TIME := 0.12
const FOG_TIME := 0.32
const DASH_TIME := 0.22
const BOUND_TIME := 0.34
var has_shield := false
var travel_name := ""
var travel_cooldown := 0.0
var travel_time := 0.0
var travel_start: Vector3
var travel_end: Vector3

func _ready() -> void:
	for clip in ["Idle", "Stride"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle")
	hero_model = $Hero

func equip_class(choice: String) -> void:
	has_shield = choice=="Warrior"
	match choice:
		"Mage": travel_name = "Blink"
		"Necromancer": travel_name = "Mist Form"
		"Rogue": travel_name = "Dash"
		"Druid": travel_name = "Bound"
		_: travel_name = ""
	var model_path := "res://assets/models/" + choice.to_lower() + "-game.glb"
	var model_scene := load(model_path) as PackedScene
	if model_scene != null:
		var new_hero := model_scene.instantiate() as Node3D
		new_hero.name = "Hero"
		remove_child(hero_model)
		hero_model.queue_free()
		add_child(new_hero)
		hero_model = new_hero
		animator = hero_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animator != null:
			for clip in ["Idle", "Stride"]:
				animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			animator.play("Idle")

# Scale each attack gesture to its action and restart it on repeated casts.
func play_cast(clip: StringName, seconds: float) -> void:
	if not animator or not animator.has_animation(clip):
		return
	cast_animation = clip
	animator.play(clip, 0.06, animator.get_animation(clip).length / seconds)
	animator.seek(0.0, true)

func _space_unlocked() -> bool:
	var controller = get_parent().active_controller()
	return controller != null and controller.battle.unlocked("Space")

func travel_recharge() -> float:
	return passives.gems.cooldown(TRAVEL_COOLDOWN)

func _start_travel(direction: Vector2) -> void:
	if not _space_unlocked():
		return
	var heading := Vector3(direction.x,0,direction.y).normalized()
	if heading.is_zero_approx():
		heading = -hero_model.global_basis.z.slide(Vector3.UP).normalized()
	# Sweep the whole capsule to the first obstacle. A ray could clip a corner.
	var motion := heading*TRAVEL_RANGE
	var hit := KinematicCollision3D.new()
	if test_move(global_transform,motion,hit):
		motion = hit.get_travel()
	if motion.length() < 0.25:
		return
	travel_start = global_position
	travel_end = travel_start+motion
	travel_cooldown = travel_recharge()
	get_parent().get_node("GameUI").request_autosave()
	velocity = Vector3.ZERO
	if travel_name == "Bound":
		travel_time = BOUND_TIME
		hero_model.rotation.y = atan2(-heading.x,-heading.z)
		play_cast("Strike",BOUND_TIME)
		return
	if travel_name == "Dash":
		travel_time = DASH_TIME
		hero_model.rotation.y = atan2(-heading.x,-heading.z)
		dash_started.emit(travel_start,travel_end)
		return
	var fog := travel_name == "Mist Form"
	travel_time = FOG_TIME if fog else BLINK_TIME
	# Hide the player node so Lich Form keeps its own visibility when we arrive.
	hide()
	if fog:
		get_parent().necromancer.effect("Mist",travel_start,travel_end,FOG_TIME+0.26)

func _advance_travel(delta: float) -> void:
	travel_time = maxf(0.0,travel_time-delta)
	if travel_name == "Dash":
		var previous := global_position
		var left := travel_time/DASH_TIME
		global_position = travel_start.lerp(travel_end,1.0-left*left)
		dash_step.emit(previous,global_position)
	elif travel_name == "Bound":
		var progress := 1.0-travel_time/BOUND_TIME
		global_position = travel_start.lerp(travel_end,smoothstep(0.0,1.0,progress))
		hero_model.position.y = sin(PI*progress)*0.98
		if travel_time<=0:
			hero_model.position.y = 0
			get_parent().druid.land()
	elif travel_name == "Mist Form":
		var t := smoothstep(0.0,1.0,1.0-travel_time/FOG_TIME)
		global_position = travel_start.lerp(travel_end,t)
	if travel_time <= 0.0:
		global_position = travel_end
		show()

func _face_cursor() -> void:
	var camera = get_viewport().get_camera_3d()
	if camera != null:
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			hero_model.rotation.y = camera.rotation.y
			return
		var mouse_pos = get_viewport().get_mouse_position()
		var ray_origin = camera.project_ray_origin(mouse_pos)
		var ray_normal = camera.project_ray_normal(mouse_pos)

		# Horizontal plane at y=0
		var plane := Plane(Vector3(0, 1, 0), 0)
		var intersection = plane.intersects_ray(ray_origin, ray_normal)

		if intersection != null:
			var offset: Vector3 = intersection - hero_model.global_position
			offset.y = 0
			if offset.length_squared() > 0.001:
				var angle = atan2(-offset.x, -offset.z)
				hero_model.rotation.y = angle

func holding_block() -> bool:
	return has_shield and Input.is_action_pressed("special_ability") and _space_unlocked()

func movement_speed() -> float:
	var wolf: bool = travel_name=="Bound" and get_parent().druid.wolf_form
	return speed*(1.25 if wolf else 1.0)*passives.rate("speed",0.03)*passives.rate("iron",-0.15)

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("left", "right", "forward", "back")
	direction = direction.rotated(-get_viewport().get_camera_3d().rotation.y)
	travel_cooldown = maxf(0.0,travel_cooldown-delta)
	if travel_time > 0.0:
		_advance_travel(delta)
		return
	_face_cursor()
	if not travel_name.is_empty() and travel_cooldown <= 0 and is_on_floor() and Input.is_action_just_pressed("special_ability"):
		_start_travel(direction)
		if travel_time > 0.0:
			return
	var blocking := holding_block()
	var pace := movement_speed()*0.4 if blocking else movement_speed()
	if travel_name=="Bound" and get_parent().druid.wolf_form:
		if not direction.is_zero_approx() and animator.current_animation!=cast_animation:
			hero_model.rotation.y = atan2(-direction.x,-direction.y)
	velocity.x = direction.x*pace
	velocity.z = direction.y*pace
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	cooldown = maxf(0, cooldown - delta)
	if blocking:
		animator.play("Warrior/BraceWalk" if direction.length_squared()>0.01 else "Warrior/Brace",0.08)
		return
	if animator.is_playing() and animator.current_animation == cast_animation:
		return
	if cooldown < 0.15:
		if direction.length_squared() > 0.01:
			animator.play("Stride", 0.12)
		else:
			animator.play("Idle", 0.15)
