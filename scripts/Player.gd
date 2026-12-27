extends CharacterBody3D

signal strike
@export var speed := 6.0
@export var jump_speed := 7.5
@onready var animator := $Hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
var cooldown := 0.0
var hero_model: Node3D
var cast_animation: StringName

func _ready() -> void:
	for clip in ["Idle", "Stride"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle")
	hero_model = $Hero

func equip_class(choice: String) -> void:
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

# The mage model has non-looping gestures. Scale each to its spell and
# restart it even for two consecutive casts of the same kind.
func play_cast(clip: StringName, seconds: float) -> void:
	if not animator or not animator.has_animation(clip):
		return
	cast_animation = clip
	animator.play(clip, 0.06, animator.get_animation(clip).length / seconds)
	animator.seek(0.0, true)

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("left", "right", "forward", "back")
	velocity.x = direction.x * speed
	velocity.z = direction.y * speed
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_speed
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	# Mouse facing
	var camera = get_viewport().get_camera_3d()
	if camera != null:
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

	cooldown = maxf(0, cooldown - delta)
	if animator.is_playing() and animator.current_animation == cast_animation:
		return
	if cooldown < 0.15:
		if direction.length_squared() > 0.01:
			animator.play("Stride", 0.12)
		else:
			animator.play("Idle", 0.15)
