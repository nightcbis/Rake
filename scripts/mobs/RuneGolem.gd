extends "res://scripts/mobs/Windup.gd"

const MODEL = preload("res://assets/models/rune-golem-game.glb")
const RUNE := Color("70dfff")
const RADIUS := 3.15
var ring: Node3D

func _init(health: int):
	super("Rune Golem",health+ceili(health*0.5),0.94,MODEL)
	reach = 2.85
	attack_interval = 3.2
	run_speed = 3.6
	ring = Parts.joint(body,Vector3.UP*0.08)
	for i in 28:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/28)*RADIUS
		Parts.rod(ring,a,a.rotated(Vector3.UP,TAU/28),0.066,RUNE,"shaft",2)
	ring.hide()

func bar_height() -> float:
	return 2.58

func animate(motion: Animation, clip: String) -> void:
	motion.length = 1.25
	# Rise onto the trailing boot's toe at each end of the stride.
	var lift := 0.07 if clip=="Stride" else 0.0
	track(motion,"Rig:position:y",[altitude+lift,altitude,altitude+lift,altitude,altitude+lift])
	for side in [-1,1]:
		var angle: float = side*(0.43 if clip=="Stride" else 0.035)
		track(motion,"Rig/Leg%d:rotation:x" % side,[angle,-angle,angle])
		var arm := [-angle,angle,-angle]
		if clip=="Strike":
			arm = [0.0,1.3,2.77,2.77,0.14,0.0]
		track(motion,"Rig/Arm%d:rotation:x" % side,arm)

func set_warning(active: bool) -> void:
	ring.visible = active and elapsed_attack<1.0

func step_attack(battle, previous: float) -> bool:
	if previous<1.0 and elapsed_attack>=1.0:
		ring.hide()
		for victim in battle.allies.duplicate()+[null]:
			var point: Vector3 = victim.body.position if victim else battle.flat(battle.hero.position)
			if body.position.distance_to(point)<=RADIUS and battle.can_cross(body.position,point):
				battle.hit_target(victim)
	return elapsed_attack>=1.25
