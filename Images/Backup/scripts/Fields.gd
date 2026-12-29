extends RefCounted

const Geometry = preload("res://scripts/FieldMesh.gd")
const HALF_WIDTH := 26.0
const UP := Vector3.UP
const LEAVES := ["58802d","799437","477239","a39433","8aa740"]
const BLOOMS := ["ffe7a4","fff4d9","a8a2ec","d95635"]

var court: Node3D
var rng: RandomNumberGenerator
var end: int
var grass: Mesh
var grain: Mesh
var flowers: Mesh
var oaks: Array[Mesh] = []

func build(area: Node3D) -> void:
	court = area
	rng = court.rng
	end = court.stride*court.SEALS*5+18
	_sunlight()
	_boundaries()
	_templates()
	# Keep batches local so the renderer can cull distant fields.
	for start in range(court.START_DEPTH,end,16):
		var stop := mini(start+16,end)
		_ground(start,stop)
		_trees(start,stop)
		_meadow(start,stop)
	_crops()

func _sunlight() -> void:
	var world := court.get_parent()
	var sky := world.get_node("WorldEnvironment") as WorldEnvironment
	var env: Environment = sky.environment.duplicate()
	sky.environment = env
	env.background_color = Color("bed9de")
	env.ambient_light_color = Color("c4d6eb")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_light_color = Color("eadfba")
	env.fog_density = 0.0016
	env.glow_intensity = 0.35
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.4
	var sun := world.get_node("Moon") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-47,-38,0)
	sun.light_energy = 1.16
	sun.light_color = Color("fff0d6")
	sun.directional_shadow_max_distance = 42
	sun.shadow_blur = 1.6
	court.surface.shader = preload("res://scripts/FieldSurface.gdshader")
	court.surface.set_shader_parameter("grain",court._weathering())
	court.seal_bars.shader = preload("res://scripts/SealBar.gdshader")
	court.seal_bars.set_shader_parameter("tint",Color(court.LIGHT[court.map_id]).darkened(0.28))

func _rail(mesh: Geometry, a: Vector3, b: Vector3, internal := false) -> void:
	mesh.fence(a,b)
	var span := (a-b).abs()+Vector3(0.38,1.65,0.38)
	court._solid(court.walls,(a+b)*0.5+UP*0.78,span)
	if internal:
		court.map_pillars.append(Rect2(Vector2(minf(a.x,b.x),a.z-0.25),Vector2(span.x,0.5)))

func _boundaries() -> void:
	var first: int = court.START_DEPTH
	var mesh := Geometry.new(rng)
	court._solid(court.walls,Vector3(0,-0.5,-(end+first)*0.5),Vector3(HALF_WIDTH*2+2,1,end-first+2))
	for depth in range(first,end+1):
		court.map_banks.append(Vector2(-HALF_WIDTH,HALF_WIDTH))
	for x in [-HALF_WIDTH,HALF_WIDTH]:
		_rail(mesh,Vector3(x,0,-first),Vector3(x,0,-end))
	for d in [first,end]:
		_rail(mesh,Vector3(-HALF_WIDTH,0,-d),Vector3(HALF_WIDTH,0,-d))
	# Fence openings meet the two stone piers and the removable seal bars.
	for i in court.SEALS:
		var gate: Vector3 = court.path[(i+1)*5]+Vector3.FORWARD*7.5
		for side in [-1,1]:
			_rail(mesh,Vector3(side*HALF_WIDTH,0,gate.z),gate+Vector3(side*2.7,0,0),true)
	mesh.finish(court,court.surface)
	for i in court.SEALS:
		var base: int = i*5*court.stride
		var side := 1 if i%2==0 else -1
		if i==0:
			side = 1 if court._at(8).x<0 else -1
		var width := rng.randf_range(9,12)
		var inner := 6.8 if i==0 else rng.randf_range(8.7,11.0)
		var x := inner if side>0 else -inner-width
		court.crop_plots.append(Rect2(x,-base-18,width,18 if i==0 else 13))
		x = -19.0 if side>0 else 9.5
		court.crop_plots.append(Rect2(x,-base-39,9.5,17))

func _ground(start: int, stop: int) -> void:
	var mesh := Geometry.new(rng)
	var first := start-18 if start==court.START_DEPTH else start
	var last := stop+32 if stop==end else stop
	for d in range(first,last):
		var x0: float = court._at(d).x
		var x1: float = court._at(d+1).x
		# Interpolate signed distance from the road down each length of meadow.
		var a := Vector3(-54,-0.012,-d)
		var b := Vector3(54,-0.012,-d)
		var c := a+Vector3.FORWARD
		var e := b+Vector3.FORWARD
		mesh.ground(a,c,e,Color.WHITE,Color.WHITE,Color.WHITE,Vector3(a.x-x0,c.x-x1,e.x-x1))
		mesh.ground(a,e,b,Color.WHITE,Color.WHITE,Color.WHITE,Vector3(a.x-x0,e.x-x1,b.x-x0))
		if d>=0 and d<end and d%2==0:
			for i in 6:
				var p: Vector3 = court._at(d+rng.randf(),rng.randf_range(-1.72,1.72))
				var r := rng.randf_range(0.028,0.107)
				mesh.formation(p,Vector3(r,r*0.45,r*1.25),court.stone*rng.randf_range(0.65,1.6))
	mesh.finish(court,court.surface)

func _templates() -> void:
	var tuft := Geometry.new(rng)
	tuft.tuft()
	grass = tuft.build_mesh()
	var stalk := Geometry.new(rng)
	stalk.wheat()
	grain = stalk.build_mesh()
	var bloom := Geometry.new(rng)
	bloom.flowers()
	flowers = bloom.build_mesh()
	for color in LEAVES:
		var tree := Geometry.new(rng)
		tree.oak(Vector3.ZERO,1.0,Color(color).srgb_to_linear())
		oaks.append(tree.build_mesh())

func _batch(mesh: Mesh, sites: Array[Vector3], low: float, high: float, palette := []) -> void:
	if sites.is_empty():
		return
	var plants := MultiMesh.new()
	plants.transform_format = MultiMesh.TRANSFORM_3D
	plants.use_colors = true
	plants.mesh = mesh
	plants.instance_count = sites.size()
	for i in sites.size():
		var scale := rng.randf_range(low,high)
		var basis := Basis(UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*scale)
		plants.set_instance_transform(i,Transform3D(basis,sites[i]))
		var tint := Color.WHITE if palette.is_empty() else Color(palette[rng.randi_range(0,palette.size()-1)]).srgb_to_linear()
		plants.set_instance_color(i,tint*rng.randf_range(0.72,1.18))
	var patch := MultiMeshInstance3D.new()
	patch.multimesh = plants
	patch.material_override = court.surface
	if mesh==grass or mesh==flowers:
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.add_child(patch)

func _in_crop(p: Vector3) -> bool:
	for plot: Rect2 in court.crop_plots:
		if plot.has_point(Vector2(p.x,p.z)):
			return true
	return false

func _trees(start: int, stop: int) -> void:
	var interval: float = court.stride*5
	for i in oaks.size():
		var sites: Array[Vector3] = []
		for side in [-1,1]:
			var d := rng.randf_range(start,stop)
			var p := Vector3(side*rng.randf_range(5.2,25.0),0,-d)
			if i==0:
				# Frame the view from the trail, including the first encounter.
				d = start+minf(13.0,stop-start-0.25)
				p = court._at(d,side*rng.randf_range(6.6,8.35))
			var gate_distance := absf(wrapf(d-7.5,-interval*0.5,interval*0.5))
			if gate_distance<1.6 or absf(p.x-court._at(d).x)<5.2 or _in_crop(p):
				continue
			var foot := Vector2(p.x,p.z)
			var crowded := false
			for obstacle: Rect2 in court.map_pillars:
				if obstacle.grow(3.0).has_point(foot):
					crowded = true
					break
			if crowded:
				continue
			sites.append(p)
			court._solid(court.walls,p+UP*1.3,Vector3(0.8,2.7,0.8))
			court.map_pillars.append(Rect2(foot-Vector2.ONE*0.4,Vector2.ONE*0.8))
		for edge in [-1,1]:
			sites.append(Vector3(edge*rng.randf_range(28,38),0,-rng.randf_range(start,stop)))
		_batch(oaks[i],sites,0.77,1.28)

func _meadow(start: int, stop: int) -> void:
	var tufts: Array[Vector3] = []
	var blooms: Array[Vector3] = []
	for i in (stop-start)*160:
		var d := rng.randf_range(start,stop)
		var p := Vector3(rng.randf_range(-30,30),0,-d)
		var space: float = absf(p.x-court._at(d).x)
		if space<rng.randf_range(1.0,1.9) or _in_crop(p):
			continue
		var noise: float = court.width_noise.get_noise_2d(p.x,d)
		if noise>0.21 and rng.randf()<0.29:
			blooms.append(p)
		elif noise>-0.28 or rng.randf()<0.3:
			tufts.append(p)
	_batch(grass,tufts,0.58,1.37)
	_batch(flowers,blooms,0.77,1.25,BLOOMS)

func _crops() -> void:
	for plot: Rect2 in court.crop_plots:
		var sites: Array[Vector3] = []
		for i in floori(plot.size.x/0.49):
			for j in floori(plot.size.y/0.27):
				var x := plot.position.x+i*0.49+rng.randf_range(0.0,0.13)
				var z := plot.position.y+j*0.27+rng.randf_range(0.0,0.19)
				sites.append(Vector3(x,0,z))
		_batch(grain,sites,0.8,1.12)
