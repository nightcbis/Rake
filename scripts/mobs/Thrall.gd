extends "res://scripts/mobs/Enemy.gd"

func _init(health: int):
	super(REVENANT.instantiate(), "Thrall", health)
	attack_interval = 1.87
	body.scale = Vector3.ONE * 0.81
