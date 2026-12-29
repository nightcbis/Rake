extends "res://scripts/mobs/Enemy.gd"

const MODEL = preload("res://assets/models/archer-game.glb")

func _init(health: int):
	super(MODEL.instantiate(), "Archer", health)
	body.scale = Vector3.ONE * 0.9
	reach = 8.5
	attack_interval = 2.2

func attack(battle, _goal: Vector3, _victim) -> void:
	var heading := -body.basis.z.normalized()
	battle.launch(Arrow.new(body.position + Vector3.UP, heading))

class Arrow extends Node3D:
	const Parts = preload("res://scripts/Undead.gd")
	const SPEED := 13.0
	var heading: Vector3
	var remaining: float

	func _init(origin: Vector3, direction: Vector3, travel := 10.0):
		position = origin
		heading = direction
		remaining = travel
		rotation.y = atan2(-heading.x, -heading.z)
		Parts.rod(self, Vector3.BACK * 0.6, Vector3.ZERO, 0.045, Color("f5ac51"), "shaft", 2.0)
		Parts.rod(self, Vector3.BACK * 0.1, Vector3.FORWARD * 0.15, 0.16, Color("ffedac"), "point", 3.5)
		for side in [-1, 1]:
			Parts.rod(self, Vector3.BACK * 0.42, Vector3(side * 0.08, 0, 0.64), 0.07, Color("bf4026"))

	func advance(battle, dt: float) -> bool:
		var step := minf(remaining, SPEED * dt)
		var end := position + heading * step
		if not battle.can_cross(position, end):
			return true
		# Sweep the whole frame so fast shots can hit an intervening summon.
		var target = null
		var first := INF
		if battle.hero.position.y < 0.7:
			first = _contact(battle.hero.position, end)
		for ally in battle.allies:
			var distance := _contact(ally.body.position, end)
			if distance < first:
				first = distance
				target = ally
		if first < INF:
			battle.hit_target(target)
			return true
		position = end
		remaining -= step
		return remaining <= 0

	func _contact(feet: Vector3, end: Vector3) -> float:
		var center := Vector3(feet.x, position.y, feet.z)
		var closest := Geometry3D.get_closest_point_to_segment(center, position, end)
		return position.distance_squared_to(closest) if closest.distance_squared_to(center) <= 0.45 * 0.45 else INF

	func capture() -> Dictionary:
		return {"kind":"Archer", "at":position, "heading":heading, "remaining":remaining}
