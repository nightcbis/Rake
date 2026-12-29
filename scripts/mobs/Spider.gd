extends "res://scripts/mobs/Leaper.gd"

const SHELL := Color("252137")
const JOINT := Color("70516c")
const MARK := Color("ff481e")

func _init(health: int):
	super("Spider", health, 0.45)
	run_speed = 7.5
	reach = 3.8
	duration = 0.46
	attack_interval = 2.0
	Parts.piece(rig, Vector3(0, 0.08, 0.32), Vector3(0.85, 0.76, 0.94), SHELL)
	Parts.piece(rig, Vector3(0, 0, -0.26), Vector3(0.68, 0.51, 0.66), SHELL)
	for side in [-1, 1]:
		# Orange chevrons along the back, fangs and two pairs of eyes.
		Parts.rod(rig, Vector3(0, 0.47, 0.33), Vector3(side * 0.21, 0.38, 0.1), 0.105, MARK, "point", 1.7)
		Parts.rod(rig, Vector3(0, 0.47, 0.33), Vector3(side * 0.21, 0.38, 0.56), 0.105, MARK, "point", 1.7)
		Parts.rod(rig, Vector3(side * 0.16, -0.035, -0.51), Vector3(side * 0.1, -0.28, -0.67), 0.125, Parts.IVORY, "point")
		Parts.piece(rig, Vector3(side * 0.085, 0.08, -0.56), Vector3.ONE * 0.13, MARK, "round", 3.0)
		Parts.piece(rig, Vector3(side * 0.21, 0.08, -0.5), Vector3.ONE * 0.085, MARK, "round", 3.0)
		for index in 4:
			_leg(side, index)

func _leg(side: int, index: int) -> void:
	var spread := index - 1.5
	var leg := Parts.joint(rig, Vector3(side * 0.19, 0, spread * 0.16))
	leg.name = "Leg%d" % (index if side < 0 else index + 4)
	var knee := Vector3(side * (0.62 - absf(spread) * 0.13), 0.31, spread * 0.34)
	var tip := Vector3(knee.x * 1.45, -altitude, spread * 0.51)
	Parts.rod(leg, Vector3.ZERO, knee, 0.105, JOINT)
	Parts.piece(leg, knee, Vector3.ONE * 0.15, SHELL)
	Parts.rod(leg, knee, tip, 0.13, SHELL, "point")

func animate(motion: Animation, clip: String) -> void:
	var walking := clip == "Stride"
	motion.length = 0.45 if walking else 0.95
	for i in 8:
		var side := -1 if i < 4 else 1
		var alternate := (i % 2 == 0) == (side < 0)
		var swing := (0.25 if walking else 0.035) * (-1 if alternate else 1)
		var lift := (0.22 if walking else 0.03) * side
		var leg := "Rig/Leg%d:rotation:" % i
		track(motion, leg + "y", [swing, -swing, swing])
		track(motion, leg + "z", [0.0, lift if alternate else 0.0, 0.0, 0.0 if alternate else lift, 0.0])
