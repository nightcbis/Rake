extends "res://scripts/mobs/RiggedEnemy.gd"

const MODEL = preload("res://assets/models/thornling-game.glb")
const Arrow = preload("res://scripts/mobs/Archer.gd").Arrow

func _init(health: int):
	super("Thornling",health,0.59,MODEL)
	reach = 8.0
	run_speed = 4.1
	attack_interval = 3.1

func bar_height() -> float:
	return rig.position.y + 1.61

func animate(motion: Animation, clip: String) -> void:
	motion.length = 0.45 if clip!="Idle" else 1.5
	var lift := 0.17 if clip=="Stride" else 0.06
	track(motion,"Rig:position:y",[altitude,altitude+lift,altitude])
	track(motion,"Rig/Bud:rotation:x",[0.0,0.5,0.0] if clip=="Strike" else [0.0,0.09,0.0])
	track(motion,"Rig:rotation:z",[-0.09,0.09,-0.09])

func attack(battle, _goal: Vector3, _victim) -> void:
	for angle in [-0.29,0.0,0.29]:
		var heading := -body.basis.z.normalized().rotated(Vector3.UP,angle)
		battle.launch(Arrow.new(body.position+Vector3.UP,heading))
