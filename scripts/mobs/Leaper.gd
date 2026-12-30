extends "res://scripts/mobs/RiggedEnemy.gd"

var duration := 0.55
var recovery := 0.0
var launch_point: Vector3
var landing: Vector3
var age := -1.0

func attack(battle, goal: Vector3, _victim) -> void:
	launch_point = body.position
	landing = battle.flat(goal).move_toward(launch_point, 0.48)
	age = 0.0

func advance_attack(battle, dt: float) -> bool:
	if age < 0:
		return false
	var previous := age
	age += dt
	var progress := minf(1, age / duration)
	var next := launch_point.lerp(landing, progress)
	if recovery > 0 and age > duration:
		next = landing.move_toward(launch_point, 2.0 * (age - duration) / recovery)
	if not battle.can_cross(body.position, next):
		_finish()
		return true
	body.position = next
	pose()
	if previous < duration and age >= duration:
		hit_nearest(battle, 1.12)
	if age >= duration + recovery:
		_finish()
	return true

func pose() -> void:
	rig.position.y = altitude + 1.25 * sin(PI * age / duration)

func _finish() -> void:
	age = -1
	rig.position.y = altitude
	rig.rotation.x = 0
	anim.play("Idle", 0.12)

func react_to_hit() -> void:
	if age >= 0:
		_finish()
	super.react_to_hit()

func capture_action(state: Dictionary) -> void:
	if age >= 0:
		state.leap = {"start":launch_point, "end":landing, "age":age}

func restore_action(data: Dictionary) -> void:
	if not data.has("leap"):
		return
	var state: Dictionary = data.leap
	launch_point = state.start
	landing = state.end
	age = state.age
	anim.play("Strike")
	anim.seek(age, true)
	pose()
