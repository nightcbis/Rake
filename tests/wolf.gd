extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Original = preload("res://assets/models/wolf-game.glb")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func coat(model: Node3D) -> MeshInstance3D:
	return model.find_children("*","MeshInstance3D",true,false)[0]

func run() -> void:
	var world = Main.instantiate()
	world.get_node("Court").map_id = 0
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	world.get_node("GameUI").choose("Druid")
	world.druid.set_form(true,false)
	var wolf: Node3D = world.druid.wolf
	var fur := coat(wolf)
	var enemy = world.population.enemies.filter(func(e): return e.kind=="Wolf").front()
	var other := coat(enemy.body)
	check(fur.mesh==other.mesh and fur.skin==other.skin,"Enemy and Druid should use the same corrected rig")
	check(fur.get_active_material(0)!=other.get_active_material(0),"Enemy tint leaked to the Druid")
	var original := Original.instantiate()
	var source := coat(original)
	check(fur.mesh!=source.mesh and fur.skin!=source.skin,"Changed imported resources")
	var lods = RenderingServer.mesh_get_surface(fur.mesh.get_rid(),0).lods
	check(lods==RenderingServer.mesh_get_surface(source.mesh.get_rid(),0).lods,"Changed distant wolf geometry")
	var arrays := fur.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var paws := {}
	var tail := PackedVector3Array()
	var misplaced := 0
	for i in positions.size():
		var bone := bones[i*4]
		var part := fur.skin.get_bind_name(bone)
		if part.ends_with("Paw"):
			paws[part] = true
			if positions[i].y>0.21:
				misplaced += 1
		elif part=="Brush":
			tail.append(fur.skin.get_bind_pose(bone)*positions[i])
	check(paws.size()==4 and misplaced==0,"Back fur or knee caps still moving with paws")
	var skeleton := wolf.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var brush := skeleton.find_bone("Brush")
	var animator: AnimationPlayer = world.player.animator
	animator.play("Stride")
	var floor_clearance := INF
	for frame in 72:
		animator.seek(animator.current_animation_length*frame/72.0,true)
		skeleton.force_update_all_bone_transforms()
		var pose := skeleton.get_bone_global_pose(brush)
		for point in tail:
			floor_clearance = minf(floor_clearance,(pose*point).y)
	check(not tail.is_empty() and floor_clearance>0,"Tail passes through the ground during Stride")
	original.free()
	if not failed:
		print("PASS: Druid and enemy wolf skin, paw bindings, separate materials, detail levels and tail clearance")
	quit(1 if failed else 0)
