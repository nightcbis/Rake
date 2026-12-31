extends Node3D

const Parts = preload("res://scripts/Undead.gd")
const REACH := 3.25
var amount: int
var age := 0.0
var collecting := false

# Gold and particles bounce once, then fly to a nearby player in clear sight.
func advance(battle, dt: float) -> bool:
	age += dt
	rotation.y += dt*2.7
	var hero = battle.hero
	if not collecting:
		position.y = 0.54 + 0.1*sin(age*4.5) + 0.83*sin(PI*minf(1.0,age/0.4))
		if age < 0.4 or battle.flat(position-hero.position).length() > REACH:
			return false
		collecting = battle.clear_path(position,hero.position)
		if not collecting:
			return false
	var target: Vector3 = hero.position+Vector3.UP
	position = position.move_toward(target,dt*13.0)
	if position.distance_to(target)>0.18:
		return false
	_collect(battle)
	battle.arena.get_node("GameUI").request_autosave()
	return true

func _collect(_battle) -> void:
	pass
