extends Node3D

func piece(mesh: Mesh, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.76
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	obj.material_override = mat
	add_child(obj)
	obj.position = pos
	return obj

func block(pos: Vector3, size: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return piece(box, pos, color, glow)

func ring(radius: float, color: Color, glow: float) -> MeshInstance3D:
	var circle := TorusMesh.new()
	circle.inner_radius = radius - 0.028
	circle.outer_radius = radius + 0.028
	return piece(circle, Vector3(0, 0.015, 0), color, glow)

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	var stone := Color("394558")
	var gold := Color("d29451")
	var ice := Color("38e7d0")
	block(Vector3(0,-0.23,0), Vector3(30,0.3,30), Color("171e2b"))
	for x in range(-7,8):
		for z in range(-7,8):
			var tile := stone.lightened(rng.randf_range(0,0.09))
			if x == 0 or z == 0:
				tile = tile.darkened(0.25)
			block(Vector3(x*2,-0.08,z*2), Vector3(1.97,0.16,1.97), tile)
	for radius in [2.4, 5.2, 5.55, 11.6]:
		ring(radius, gold, 0.35)
	for i in 48:
		var angle := TAU*i/48
		var point := Vector3(sin(angle),0,cos(angle))
		var tick := block(point*5.38 + Vector3.UP*0.02, Vector3(0.065,0.04,0.21), ice if i%4==0 else gold, 0.9)
		tick.rotation.y = angle
	for i in 4:
		var axis := Vector3.FORWARD.rotated(Vector3.UP, PI*i/2)
		for j in [-1,1]:
			var p: Vector3 = axis*13.4 + axis.cross(Vector3.UP)*4.5*j
			block(p+Vector3.UP*0.3, Vector3(2,0.6,2), stone)
			block(p+Vector3.UP*1.6, Vector3(1.2,2,1.2), stone.darkened(0.28))
			block(p+Vector3.UP*2.6, Vector3(1.55,0.2,1.55), gold)
			var crystal := PrismMesh.new()
			crystal.size = Vector3(0.6,1.25,0.6)
			piece(crystal,p+Vector3.UP*3.3,ice,3.0)
			var lamp := OmniLight3D.new()
			lamp.light_color = ice
			lamp.light_energy = 5
			lamp.omni_range = 9
			add_child(lamp)
			lamp.position = p+Vector3.UP*3
