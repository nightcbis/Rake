extends "res://scripts/mobs/RiggedEnemy.gd"

# A committed swing keeps the original facing. Damage interrupts the windup.
var elapsed_attack := -1.0

func attack(_battle, _goal: Vector3, _victim) -> void:
	elapsed_attack = 0.0
	set_warning(true)

func set_warning(_active: bool) -> void:
	pass

func step_attack(_battle, _previous: float) -> bool:
	return true

func advance_attack(battle, dt: float) -> bool:
	if elapsed_attack<0:
		return false
	var previous := elapsed_attack
	elapsed_attack += dt
	if step_attack(battle,previous):
		elapsed_attack = -1
		set_warning(false)
		anim.play("Idle",0.12)
	return true

func react_to_hit() -> void:
	elapsed_attack = -1
	set_warning(false)
	super.react_to_hit()

func capture_action(state: Dictionary) -> void:
	if elapsed_attack>=0:
		state.windup = elapsed_attack

func restore_action(state: Dictionary) -> void:
	elapsed_attack = state.get("windup",-1.0)
	if elapsed_attack>=0:
		set_warning(true)
		anim.play("Strike")
		anim.seek(elapsed_attack,true)
