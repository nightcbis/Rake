extends "res://scripts/mobs/Enemy.gd"

const MODEL = preload("res://assets/models/mage-game.glb")
const Parts = preload("res://scripts/Undead.gd")
const VIOLET := Color("bd58ff")

func _init(health: int):
	super(MODEL.instantiate(), "Mage", health)
	body.scale = Vector3.ONE * 0.94
	reach = 8.0
	attack_interval = 3.25
	# A broken halo distinguishes hostile casters from the playable Mage.
	for i in 6:
		var offset := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6) * 0.42
		Parts.piece(body, Vector3.UP * 2.53 + offset, Vector3(0.12, 0.32, 0.12), VIOLET, "point", 3.2)

func bar_height() -> float:
	return 2.78

func attack(battle, goal: Vector3, _victim) -> void:
	battle.launch(Sigil.new(battle.flat(body.position), battle.flat(goal)))

class Sigil extends Node3D:
	const RADIUS := 1.85
	const WINDUP := 1.15
	var source: Vector3
	var elapsed: float
	var charge: Node3D

	func _init(origin: Vector3, target: Vector3, age := 0.0):
		source = origin
		position = target
		elapsed = age
		charge = Parts.joint(self, Vector3.ZERO)
		for i in 24:
			var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 24) * RADIUS
			var b := a.rotated(Vector3.UP, TAU / 24)
			Parts.rod(self, a + Vector3.UP * 0.08, b + Vector3.UP * 0.08, 0.055, VIOLET, "shaft", 2.2)
			if i % 4 == 0:
				Parts.rod(charge, a, a.rotated(Vector3.UP, TAU / 3), 0.05, Color("ff80db"), "shaft", 2.8)
		_sample()

	func _sample() -> void:
		var progress := minf(1, elapsed / WINDUP)
		charge.scale = Vector3.ONE * lerpf(0.16, 1.0, progress)
		charge.rotation.y = progress * TAU / 3
		charge.position.y = 0.11 + maxf(0, elapsed - WINDUP) * 5.0

	func _inside(battle, point: Vector3) -> bool:
		return position.distance_squared_to(battle.flat(point)) <= RADIUS * RADIUS and battle.can_cross(position, point)

	func advance(battle, dt: float) -> bool:
		var previous := elapsed
		elapsed += dt
		_sample()
		if previous < WINDUP and elapsed >= WINDUP:
			if not battle.can_cross(source, position):
				return true
			for ally in battle.allies.duplicate():
				if _inside(battle, ally.body.position):
					battle.hit_target(ally)
			if _inside(battle, battle.hero.position):
				battle.hit_target(null)
		return elapsed >= WINDUP + 0.18

	func capture() -> Dictionary:
		return {"kind":"Mage", "at":position, "source":source, "elapsed":elapsed}
