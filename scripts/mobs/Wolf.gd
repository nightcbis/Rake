extends "res://scripts/mobs/Enemy.gd"

const MODEL = preload("res://scripts/WolfModel.gd")
const Parts = preload("res://scripts/Undead.gd")
const BITE_TIME := 0.25
var bite_in := 0.0

func _init(health: int):
	super(MODEL.instantiate(), "Wolf", health)
	notice = 12.5
	run_speed = 8.6
	reach = 1.4
	attack_interval = 1.15
	# Keep the red, studded collar on the moving neck throughout the bite.
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var fur := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var coat := fur.get_active_material(0).duplicate() as StandardMaterial3D
	coat.albedo_color = Color("ea946a")
	fur.material_override = coat
	var collar := BoneAttachment3D.new()
	skeleton.add_child(collar)
	collar.bone_name = "Neck"
	Parts.piece(collar, Vector3.ZERO, Vector3(0.72, 0.18, 0.83), Color("c62421"), "shaft", 0.6).rotation.x = PI / 2
	for i in 8:
		var point := Vector3(0.36 * cos(i * PI / 4), 0.41 * sin(i * PI / 4), 0)
		Parts.rod(collar, point * 0.95, point * 1.4, 0.13, Parts.BRASS, "point", 0.5)

func bar_height() -> float:
	return 1.5

func attack(_battle, _goal: Vector3, _victim) -> void:
	bite_in = BITE_TIME

func advance_attack(battle, dt: float) -> bool:
	if bite_in <= 0:
		return false
	bite_in -= dt
	if bite_in <= 0:
		hit_nearest(battle, reach + 0.2, true)
	return true

func react_to_hit() -> void:
	bite_in = 0
	super.react_to_hit()

func capture_action(state: Dictionary) -> void:
	if bite_in > 0:
		state.bite_in = bite_in

func restore_action(state: Dictionary) -> void:
	bite_in = state.get("bite_in", 0.0)
	if bite_in > 0:
		anim.play("Strike")
		anim.seek(BITE_TIME - bite_in, true)
