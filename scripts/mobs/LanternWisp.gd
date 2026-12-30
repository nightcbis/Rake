extends "res://scripts/mobs/RiggedEnemy.gd"

const MODEL = preload("res://assets/models/lantern-wisp-game.glb")
const LIGHT := Color("52ffbd")
const AID_RANGE := 7.0

func _init(health: int):
	super("Lantern Wisp",health,1.42,MODEL)
	attack_interval = 2.6
	run_speed = 5.3

func animate(motion: Animation, clip: String) -> void:
	motion.length = 0.62 if clip=="Strike" else 1.45
	track(motion,"Rig:position:y",[altitude,altitude+0.19,altitude])
	track(motion,"Rig:rotation:x",[0.0,-0.65,0.0] if clip=="Strike" else [0.0,-0.09,0.0])
	for side in [-1,1]:
		var flap: float = side*(0.48 if clip=="Strike" else 0.21)
		track(motion,"Rig/Wing%d:rotation:z" % side,[-flap,flap,-flap])
	for i in 5:
		var angle := 0.77 if clip=="Stride" else 0.27
		track(motion,"Rig/Tail%d:rotation:x" % i,[-angle,0.16,-angle])

func bar_height() -> float:
	return rig.position.y + 1.26

func engage(battle, goal: Vector3, distance: float, victim, dt: float) -> void:
	# Aid the most injured nearby sentry. Guardians and other wisps are excluded.
	var patient = null
	var lowest := 1.0
	for other in battle.enemies:
		if other.seal>=0 or other.kind==kind or other.hp<=0 or other.hp/other.maximum>=lowest:
			continue
		var point: Vector3 = other.body.position
		if body.position.distance_to(point)<=AID_RANGE and battle.can_cross(body.position,point):
			patient = other
			lowest = other.hp/other.maximum
	if not patient:
		super.engage(battle,goal,distance,victim,dt)
		return
	strike(battle,patient.body.position)
	var healed := minf(patient.maximum-patient.hp,ceilf(patient.maximum*0.2))
	patient.hp += healed
	patient.bar.value = patient.hp
	battle.arena.show_floating_text(patient.body,"+%d" % (healed*battle.hp_scale),LIGHT)
	var ray := Parts.rod(battle,body.position+Vector3.UP*altitude,patient.body.position+Vector3.UP,0.09,LIGHT,"shaft",2)
	var tween := ray.create_tween()
	tween.tween_property(ray,"scale",Vector3(0.001,ray.scale.y,0.001),0.4)
	tween.tween_callback(ray.queue_free)
