extends RefCounted

const Geometry = preload("res://scripts/FieldMesh.gd")
const HALF_WIDTH := 64.0
const UP := Vector3.UP
const LEAVES := ["58802d","799437","477239","a39433","8aa740"]
const BLOOMS := ["ffe7a4","fff4d9","a8a2ec","d95635"]

var court: Node3D
var rng: RandomNumberGenerator
var end := 124
var reserved: Array[Vector3] = []
var forest_threshold: float
var crop_count: int
var grass: Mesh
var grain: Mesh
var flowers: Mesh
var oaks: Array[Mesh] = []

func build(area: Node3D) -> void:
	court = area
	rng = court.rng
	forest_threshold = rng.randf_range(-0.15,0.32)
	crop_count = rng.randi_range(5,10)
	_sunlight()
	_boundaries()
	_populate()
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
	if RenderingServer.get_current_rendering_method() != "mobile":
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
	for x in [-HALF_WIDTH,HALF_WIDTH]:
		_rail(mesh,Vector3(x,0,-first),Vector3(x,0,-end))
	for d in [first,end]:
		_rail(mesh,Vector3(-HALF_WIDTH,0,-d),Vector3(HALF_WIDTH,0,-d))
	mesh.finish(court,court.surface)

func _obstacle(p: Vector3, size: Vector3) -> void:
	court._solid(court.walls,p+UP*size.y*0.5,size)
	var footprint := Vector2(size.x,size.z)
	court.map_pillars.append(Rect2(Vector2(p.x,p.z)-footprint*0.5,footprint))

func _populate() -> void:
	var plan = court.dungeon
	plan.rng.seed = court.map_seed
	plan.bounds = Rect2i(-64,-end,128,end-court.START_DEPTH)
	for x in range(-64,64):
		for z in range(-end,-court.START_DEPTH):
			plan.floor_cells[Vector2i(x,z)] = true
	court.river = Vector3(rng.randf_range(14,24)*(-1 if rng.randf()<0.5 else 1),rng.randf_range(9,17),court.phase)
	court.surface.set_shader_parameter("river",court.river)
	# Shuffle separated clearings so a farm, encounter or cache can occupy any region.
	var sites: Array[Vector3] = []
	for row in 6:
		for col in 6:
			var p := Vector3(-50+20*col+rng.randi_range(-2,2),0,-9-20*row+rng.randi_range(-2,2))
			if p.length()<19 or absf(p.x-court.river_x(p.z))<5:
				continue
			sites.insert(rng.randi_range(0,sites.size()),p)
	for i in 5:
		plan.guardians.append(sites.pop_back())
	plan.boss_site = sites.pop_back()
	court.exit_position = plan.boss_site+Vector3.FORWARD*5
	court.spawn_points.assign([Vector3.ZERO,plan.guardians[0]])
	var props := preload("res://scripts/VillageMesh.gd").new(rng)
	for i in 5:
		var camp: Vector3 = sites.pop_back()
		for offset in [Vector3.LEFT*3,Vector3.RIGHT*3,Vector3.FORWARD*3]:
			plan.residents.append(camp+offset)
		if i<3:
			plan.elites.append(plan.residents.back())
		props.crate(camp)
		props.crate(camp+Vector3(1,0,0.5))
		court._lamp(camp+UP*1.5,Color("ffab48"),3,4)
	court.patrol_sites.assign(plan.residents)
	for i in 3:
		plan.treasures.append(sites.pop_back())
	reserved.assign(plan.guardians+plan.residents+plan.treasures+[Vector3.ZERO,plan.boss_site,court.exit_position])
	var farms := 0
	for p in sites:
		if absf(p.x-court.river_x(p.z))<13 or absf(p.x-court._at(-p.z).x)<7:
			continue
		if farms<2:
			props.cottage(p,Color("77391f").srgb_to_linear(),Color("d4b68a").srgb_to_linear())
			_obstacle(p,Vector3(5.3,4,4.7))
			props.crate(p+Vector3(2,0,3))
			farms += 1
			p.z += 7
		var size := Vector2(rng.randf_range(10,16),rng.randf_range(7,12))
		court.crop_plots.append(Rect2(Vector2(p.x,p.z)-size*0.5,size))
		if court.crop_plots.size()>=crop_count:
			break
	props.finish(court,court.surface)

func _ground(start: int, stop: int) -> void:
	var mesh := Geometry.new(rng)
	var first := start-18 if start==court.START_DEPTH else start
	var last := stop+32 if stop==end else stop
	for d in range(first,last):
		var x0: float = court._at(d).x
		var x1: float = court._at(d+1).x
		# Interpolate signed distance from the road down each length of meadow.
		var a := Vector3(-88,-0.012,-d)
		var b := Vector3(88,-0.012,-d)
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
	for i in oaks.size():
		var sites: Array[Vector3] = []
		for attempt in 42:
			var p := Vector3(rng.randf_range(-62,62),0,-rng.randf_range(start,stop))
			if court.width_noise.get_noise_2d(p.x*0.35,p.z*0.35)<forest_threshold:
				continue
			if absf(p.x-court.river_x(p.z))<4 or absf(p.x-court._at(-p.z).x)<3 or _in_crop(p):
				continue
			if reserved.any(func(site: Vector3): return site.distance_squared_to(p)<25):
				continue
			var foot := Vector2(p.x,p.z)
			if court.map_pillars.any(func(rect: Rect2): return rect.grow(4).has_point(foot)):
				continue
			sites.append(p)
			_obstacle(p,Vector3(0.8,2.7,0.8))
		for edge in [-1,1]:
			sites.append(Vector3(edge*rng.randf_range(67,75),0,-rng.randf_range(start,stop)))
		_batch(oaks[i],sites,0.77,1.28)

func _meadow(start: int, stop: int) -> void:
	var tufts: Array[Vector3] = []
	var blooms: Array[Vector3] = []
	for i in (stop-start)*290:
		var d := rng.randf_range(start,stop)
		var p := Vector3(rng.randf_range(-68,68),0,-d)
		var space: float = absf(p.x-court._at(d).x)
		if absf(p.x-court.river_x(p.z))<3.3 or space<rng.randf_range(1.0,1.9) or _in_crop(p):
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
				if absf(x-court.river_x(z))>3.5:
					sites.append(Vector3(x,0,z))
		_batch(grain,sites,0.8,1.12)
