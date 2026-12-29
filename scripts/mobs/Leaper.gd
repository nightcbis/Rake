extends "res://scripts/mobs/Enemy.gd"

const Parts = preload("res://scripts/Undead.gd")
# Keep the combat footprint on the ground for aiming and collision. The
# articulated model moves above it, including on the way back from a dive.
var rig: Node3D
var altitude: float
var duration := 0.55
var recovery := 0.0
var launch_point: Vector3
var landing: Vector3
var age := -1.0

func _init(role: String, health: int, height: float):
	super(Node3D.new(), role, health)
	body.name = role
	altitude = height
	rig = Parts.joint(body, Vector3.UP * altitude)
	rig.name = "Rig"

func place(at: Vector3, rng: RandomNumberGenerator) -> void:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	body.add_child(player)
	var library := AnimationLibrary.new()
	for clip in ["Idle", "Stride", "Strike", "Stagger", "Fall"]:
		var motion := Animation.new()
		motion.length = 0.46
		if clip == "Fall":
			track(motion, "Rig:rotation:x", [0.0, -PI * 0.5])
			track(motion, "Rig:position:y", [altitude, 0.16])
		elif clip == "Stagger":
			track(motion, "Rig:rotation:x", [0.0, 0.45, 0.0])
		else:
			animate(motion, clip)
		library.add_animation(clip, motion)
	player.add_animation_library("", library)
	super.place(at, rng)

func track(motion: Animation, path: NodePath, keys: Array) -> void:
	var index := motion.add_track(Animation.TYPE_VALUE)
	motion.track_set_path(index, path)
	for i in keys.size():
		motion.track_insert_key(index, motion.length * i / (keys.size() - 1), keys[i])

func animate(_motion: Animation, _clip: String) -> void:
	pass

func bar_height() -> float:
	return rig.position.y + 0.8

func attack(battle, goal: Vector3, _victim) -> void:
	launch_point = body.position
	landing = battle.flat(goal).move_toward(launch_point, 0.48)
	age = 0.0

func advance_attack(battle, dt: float) -> bool:
	if age < 0:
		return false
	var previous := age
	age += dt
	var progress := minf(1, age / duration)
	var next := launch_point.lerp(landing, progress)
	if recovery > 0 and age > duration:
		next = landing.move_toward(launch_point, 2.0 * (age - duration) / recovery)
	if not battle.can_cross(body.position, next):
		_finish()
		return true
	body.position = next
	pose()
	if previous < duration and age >= duration:
		hit_nearest(battle, 1.12)
	if age >= duration + recovery:
		_finish()
	return true

func pose() -> void:
	rig.position.y = altitude + 1.25 * sin(PI * age / duration)

func _finish() -> void:
	age = -1
	rig.position.y = altitude
	rig.rotation.x = 0
	anim.play("Idle", 0.12)

func react_to_hit() -> void:
	if age >= 0:
		_finish()
	super.react_to_hit()

func capture_action(state: Dictionary) -> void:
	if age >= 0:
		state.leap = {"start":launch_point, "end":landing, "age":age}

func restore_action(data: Dictionary) -> void:
	if not data.has("leap"):
		return
	var state: Dictionary = data.leap
	launch_point = state.start
	landing = state.end
	age = state.age
	anim.play("Strike")
	anim.seek(age, true)
	pose()
