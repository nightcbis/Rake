extends "res://scripts/mobs/Windup.gd"

const MODEL = preload("res://assets/models/ironback-game.glb")
const BRACE := 0.55
const FINISH := BRACE+0.55

func _init(health: int):
	super("Ironback",health,0.68,MODEL)
	run_speed = 4.7
	reach = 7.0
	attack_interval = 2.45

func bar_height() -> float:
	return 1.87

func animate(motion: Animation, clip: String) -> void:
	var swing := 0.035 if clip=="Idle" else 0.55
	motion.length = FINISH if clip=="Strike" else 0.55
	# Lower the tusks at the neck so the forelegs stay planted during the brace.
	track(motion,"Rig:rotation:x",[0.0,0.015,0.0])
	track(motion,"Rig/Head:rotation:x",[0.0,-0.28,-0.32,-0.12,0.0] if clip=="Strike" else [-0.04,0.04,-0.04])
	var bounce := 0.008 if clip=="Idle" else 0.035
	track(motion,"Rig:position:y",[altitude,altitude+bounce,altitude,altitude+bounce,altitude])
	for i in 4:
		var angle := swing if i in [0,3] else -swing
		track(motion,"Rig/Leg%d:rotation:x" % i,[angle,-angle,angle,-angle,angle])

func step_attack(battle, previous: float) -> bool:
	if elapsed_attack<=BRACE:
		return false
	var travel := minf(elapsed_attack,FINISH)-maxf(previous,BRACE)
	var next := body.position-body.basis.z.normalized()*travel*15.0
	if not battle.can_cross(body.position,next):
		return true
	body.position = next
	return hit_nearest(battle,1.18,true) or elapsed_attack>=FINISH
