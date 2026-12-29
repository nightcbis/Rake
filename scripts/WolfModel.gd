extends RefCounted

const MODEL = preload("res://assets/models/wolf-game.glb")
static var _coat: ArrayMesh
static var _skin: Skin

static func instantiate() -> Node3D:
	var wolf := MODEL.instantiate() as Node3D
	var fur := wolf.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	if not _coat:
		_skin = fur.skin.duplicate()
		_coat = _rebind(fur.mesh,_skin)
	fur.mesh = _coat
	fur.skin = _skin
	return wolf

static func _rebind(source: ArrayMesh, skin: Skin) -> ArrayMesh:
	# This model is rigidly skinned. Some back tufts and the four knee caps
	# were exported with the entire weight on a paw, so they swung with it.
	var binds := {}
	for index in skin.get_bind_count():
		binds[skin.get_bind_name(index)] = index
	# Lift the tail at its root so the tip clears the floor at full swing.
	var lift := Transform3D(Basis(Vector3.RIGHT,deg_to_rad(-16)),Vector3.ZERO)
	skin.set_bind_pose(binds.Brush,lift*skin.get_bind_pose(binds.Brush))
	var shins := {}
	for leg in ["Fore-1","Fore1","Hind-1","Hind1"]:
		shins[binds[leg+"Paw"]] = binds[leg+"Shin"]
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	for i in vertices.size():
		var paw := bones[i*4]
		if not shins.has(paw):
			continue
		# Measure in the bind pose, before the character's scale and animation.
		# The foot ends 0.05 above the ankle. The joint cap surrounds the shin pivot.
		if (skin.get_bind_pose(paw)*vertices[i]).y < 0.10:
			continue
		var shin: int = shins[paw]
		var knee := skin.get_bind_pose(shin)*vertices[i]
		bones[i*4] = shin if knee.length()<0.10 else binds.Body
	arrays[Mesh.ARRAY_BONES] = bones
	var corrected := ArrayMesh.new()
	corrected.add_surface_from_arrays(source.surface_get_primitive_type(0),arrays,[],_lods(source))
	corrected.surface_set_material(0,source.surface_get_material(0))
	corrected.surface_set_name(0,source.surface_get_name(0))
	return corrected

static func _lods(source: ArrayMesh) -> Dictionary:
	# Reuse the imported index buffers at every camera distance.
	var surface := RenderingServer.mesh_get_surface(source.get_rid(),0)
	var stride := RenderingServer.mesh_surface_get_format_index_stride(surface.format,surface.vertex_count)
	var lods := {}
	for level in surface.get("lods",[]):
		var bytes: PackedByteArray = level.index_data
		var indices := PackedInt32Array()
		if stride==2:
			indices.resize(bytes.size()/2)
			for i in indices.size():
				indices[i] = bytes.decode_u16(i*2)
		else:
			indices = bytes.to_int32_array()
		lods[level.edge_length] = indices
	return lods
