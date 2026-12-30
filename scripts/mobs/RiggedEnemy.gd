extends "res://scripts/mobs/Enemy.gd"

const Parts = preload("res://scripts/Undead.gd")
var rig: Node3D
var altitude: float

func _init(role: String, health: int, height: float, model: PackedScene = null):
	super(Node3D.new(), role, health)
	body.name = role
	altitude = height
	rig = model.instantiate() if model else Node3D.new()
	rig.name = "Rig"
	rig.position = Vector3.UP * altitude
	body.add_child(rig)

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

