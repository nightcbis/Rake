extends "res://scripts/mobs/Leaper.gd"

const FUR := Color("352138")
const BONE := Color("ac7c97")
const EYES := Color("ff5348")

func _init(health: int):
	super("Bat", health, 1.85)
	reach = 5.6
	run_speed = 5.1
	attack_interval = 2.5
	recovery = 0.48
	Parts.piece(rig, Vector3.ZERO, Vector3(0.52, 0.52, 0.78), FUR)
	Parts.piece(rig, Vector3(0, 0.1, -0.33), Vector3(0.51, 0.42, 0.38), FUR)
	for side in [-1, 1]:
		Parts.rod(rig, Vector3(side * 0.14, 0.22, -0.3), Vector3(side * 0.27, 0.59, -0.2), 0.21, BONE, "point")
		Parts.piece(rig, Vector3(side * 0.1, 0.15, -0.5), Vector3(0.09, 0.075, 0.05), EYES, "round", 4.0)
		Parts.rod(rig, Vector3(side * 0.09, 0.02, -0.45), Vector3(side * 0.09, -0.12, -0.46), 0.07, Parts.IVORY, "point")
		_wing(side)
		var foot := Vector3(side * 0.13, -0.17, 0.21)
		Parts.rod(rig, foot, foot + Vector3(0, -0.12, 0.24), 0.08, BONE, "point")
	Parts.piece(rig, Vector3(0, -0.08, -0.25), Vector3(0.35, 0.34, 0.4), Color("85435d"))

func _wing(side: int) -> void:
	var wing := Parts.joint(rig, Vector3(side * 0.15, 0, 0))
	wing.name = "Left" if side < 0 else "Right"
	var wrist := Vector3(0.56 * side, 0.15, -0.37)
	Parts.rod(wing, Vector3.ZERO, wrist, 0.095, BONE)
	var points := [
		Vector3(1.27 * side, 0, -0.25), Vector3(0.86 * side, -0.07, 0.06),
		Vector3(0.83 * side, 0, 0.52), Vector3(0.49 * side, -0.07, 0.24),
		Vector3(0.33 * side, 0, 0.69), Vector3(0, 0, 0.3), Vector3.ZERO,
	]
	var web := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("96375e")
	material.roughness = 0.78
	web.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in points.size() - 1:
		if i % 2 == 0:
			Parts.rod(wing, wrist, points[i], 0.055, FUR)
		var a: Vector3 = points[i] - wrist
		var b: Vector3 = points[i + 1] - wrist
		web.surface_set_normal(a.cross(b).normalized() * -side)
		web.surface_add_vertex(wrist)
		web.surface_add_vertex(points[i])
		web.surface_add_vertex(points[i + 1])
	web.surface_end()
	var membrane := MeshInstance3D.new()
	membrane.mesh = web
	wing.add_child(membrane)

func animate(motion: Animation, clip: String) -> void:
	motion.length = 0.33 if clip == "Idle" else 0.42
	motion.loop_mode = Animation.LOOP_LINEAR
	track(motion, "Rig/Left:rotation:z", [-0.72, 0.52, -0.72])
	track(motion, "Rig/Right:rotation:z", [0.72, -0.52, 0.72])

func pose() -> void:
	var dive := minf(1, age / duration)
	var climb := maxf(0, (age - duration) / recovery)
	rig.position.y = lerpf(altitude, 0.68, dive * dive) + sin(PI * dive) * 0.38
	rig.position.y += (altitude - 0.68) * sin(climb * PI * 0.5)
	rig.rotation.x = -0.45 * dive if climb == 0 else 0.45 * (1 - climb)
