extends "res://scripts/mobs/Windup.gd"

const MODEL = preload("res://assets/models/bone-reaver-game.glb")

func _init(health: int):
	super("Bone Reaver",health,0.84,MODEL)
	attack_interval = 2.3
	reach = 1.8
	run_speed = 6.2

func bar_height() -> float:
	return 2.34

func animate(motion: Animation, clip: String) -> void:
	motion.length = 1.1 if clip=="Strike" else 0.8
	for side in [-1,1]:
		var angle: float = side*(0.6 if clip=="Stride" else 0.04)
		track(motion,"Rig/Leg%d:rotation:x" % side,[angle,-angle,angle])
		var arm := [-angle,angle,-angle]
		if clip=="Strike":
			arm = [1.35,-0.35,0.0,0.0,0.0] if side<0 else [0.0,0.0,1.35,-0.35,0.0]
		track(motion,"Rig/Arm%d:rotation:x" % side,arm)

func step_attack(battle, previous: float) -> bool:
	for impact in [0.24,0.82]:
		if previous<impact and elapsed_attack>=impact:
			hit_nearest(battle,reach+0.25,true)
	return elapsed_attack>=1.1
