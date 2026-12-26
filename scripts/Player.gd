extends CharacterBody3D

signal strike
@export var speed := 6.0
@export var jump_speed := 7.5
@onready var animator := $Hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
var cooldown := 0.0

func _ready() -> void:
	for clip in ["Idle", "Stride"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle")

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("left", "right", "forward", "back")
	velocity.x = direction.x * speed
	velocity.z = direction.y * speed
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_speed
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	position.x = clampf(position.x, -12, 12)
	position.z = clampf(position.z, -12, 12)
	cooldown = maxf(0, cooldown - delta)
	if cooldown == 0 and Input.is_action_pressed("attack"):
		cooldown = 0.62
		animator.play("Strike", 0.08)
		strike.emit()
	elif cooldown < 0.15:
		if direction.length_squared() > 0.01:
			$Hero.rotation.y = lerp_angle($Hero.rotation.y, atan2(-direction.x, -direction.y), 0.28)
			animator.play("Stride", 0.12)
		else:
			animator.play("Idle", 0.15)
