extends "res://scripts/mobs/Enemy.gd"

func _init(gate: int, health: int, model: Node3D = null):
	super(model if model else REVENANT.instantiate(), "Guardian", health)
	seal = gate
	attack_interval = 1.39
	patrol_radius = 2.4
