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

const CaveMesh = preload("res://scripts/CaveMesh.gd")
const SURFACE = preload("res://scripts/CaveSurface.gdshader")
const Fields = preload("res://scripts/Fields.gd")
const Village = preload("res://scripts/Village.gd")
const OUTDOOR := 5
const CASTLE := 6
const Castle = preload("res://scripts/Castle.gd")
const NAMES = ["Mosslight Grotto", "Embermaw Tunnels", "Glassroot Caverns", "Frostvein Burrows", "Echoing Deep", "Amberwood Fields", "Ancient Castle", "Hearthvale Village"]
# Combat IDs stay in their original order for saved runs.
const COMBAT_COUNT := 7
const VILLAGE := COMBAT_COUNT
const PORTAL_RADIUS := 1.55
const MOB_SPAWN_CLEARANCE := 4.0
const ROAD_LINKS := [[0,1],[1,2],[2,3],[3,4],[1,5],[5,4],[2,6],[6,3],[4,7],[5,7]]
# These mirror the world-map node positions. X is east/west and Y is north/south.
const MAP_POINTS := [Vector2(216,465),Vector2(366,324),Vector2(564,214),Vector2(738,329),
	Vector2(990,459),Vector2(588,524),Vector2(858,174),Vector2(998,550)]
const LIGHT = ["a2e8a5", "ff994d", "55ebdb", "b6dcff", "d5a5ff", "ffda76", "d0c0a0", "66ffdc"]
const ROCK = ["635e50", "54443e", "465964", "718697", "514c61", "827d71", "706050"]
const SOIL = ["87785d", "80624c", "778081", "9eb2bc", "756778", "b69b61", "908070"]
const VEIN = ["69913c", "aa4721", "328e8e", "e7f6ff", "8060a5", "b0a090", "c0b0a0"]
const WATER = ["347071", "ce4a0b", "157c86", "5895b4", "473477", "504030", "403020"]
const MIST = ["374c46", "55352d", "254651", "586d87", "403453", "302010", "201000"]
# Centre-line offsets, half-width and interval between the five seal chambers.
const LAYOUTS = [
	[0, 4, 9, 3, -5, -8, 0],
	[0, -6, -8, -2, 6, 8, 2],
	[0, 5, 0, -8, -6, 2, 7],
	[0, -3, -8, -12, -6, 2, 4],
	[0, 8, 4, -4, 2, 9, 5],
	[0, 2, 6, 4, -2, -6, -4],
	[0, 0, 0, 0, 0, 0, 0] # Castle rooms share a central aisle.
]
const WIDTH = [5.7, 4.65, 6.1, 5.0, 5.45, 5.2, 5.8]
const STEP = [10, 9, 12, 11, 10, 9, 10]
const COLUMNS := 20
const SEALS := 5
const START_DEPTH := -10
const WALL_INSET := 0.51
# Cross sections of the carved floor, in increasing depth order.
var map_banks := PackedVector2Array()
var castle_floor: Array[Rect2] = []
var map_pillars: Array[Rect2] = []
var crop_plots: Array[Rect2] = []
var map_id := VILLAGE
var map_seed := 0
var layout_state := 0
var path: Array[Vector3] = []
var gates: Array[StaticBody3D] = []
var spawn_points: Array[Vector3] = []
var patrol_sites: Array[Vector3] = []
var patrol_leaders: Dictionary[Vector3,Vector3] = {}
var exit_position: Vector3
var waypoint_position: Vector3
var portal := Node3D.new()
signal waypoint_changed(active: bool)
var waypoint_active := false
var waypoint_glow := ShaderMaterial.new()
var waypoint_light: OmniLight3D

var travel_portals: Array[Dictionary] = []
var town_portal: Node3D
var known_roads: Array[int] = []
var rng := RandomNumberGenerator.new()
var walls := StaticBody3D.new()
var surface := ShaderMaterial.new()
var seal_bars := ShaderMaterial.new()
var stone: Color
var soil: Color
var accent: Color
var stride: int
var bends: Array[float] = []
var phase: float
var width_noise := FastNoiseLite.new()
const Dungeon = preload("res://scripts/DungeonGenerator.gd")
var dungeon: Dungeon
var river := Vector3.ZERO

func river_x(z: float) -> float:
	return river.x + river.y*sin(z*0.066+river.z) + 3.0*sin(z*0.15+river.z)
var galleries: Array[Vector2i] = []
var lanterns: Array[OmniLight3D] = []

func _ready() -> void:
	process_priority = 1 # Follow the gameplay camera after MouseLook updates.
	if map_id == VILLAGE:
		map_seed = 31415
		rng.seed = map_seed
		walls.name = "VillageCollision"
		add_child(walls)
		Village.new().build(self)
		waypoint_position = exit_position
		_build_portal()
		_build_travel_portals()
		portal.show()
		return
	if map_seed == 0:
		rng.randomize()
		map_seed = rng.randi()
	rng.seed = map_seed
	if map_id < 0:
		map_id = rng.randi_range(0, COMBAT_COUNT-1)
	# Picking a random biome consumes one draw. Resume from the exact layout draw.
	if layout_state != 0:
		rng.state = layout_state
	layout_state = rng.state
	stride = STEP[map_id]
	phase = rng.randf_range(0.0,TAU)
	width_noise.seed = rng.randi()
	width_noise.frequency = 0.125
	width_noise.fractal_octaves = 3
	stone = Color(ROCK[map_id]).srgb_to_linear()
	soil = Color(SOIL[map_id]).srgb_to_linear()
	accent = Color(LIGHT[map_id]).srgb_to_linear()
	walls.name = "FieldCollision" if map_id==OUTDOOR else "CaveCollision"
	add_child(walls)
	if map_id==CASTLE:
		walls.name = "CastleCollision"
		_look()
		Castle.new(rng).build(self)
		_seals()
	elif map_id==OUTDOOR:
		_layout()
		dungeon = Dungeon.new()
		Fields.new().build(self)
		waypoint_position = spawn_points[0]+Vector3(0,0,3.2)
		dungeon.build_landmarks(self)
		_build_portal()
	else:
		_look()
		dungeon = Dungeon.new()
		dungeon.generate(self)
		dungeon.build(self)
		waypoint_position = spawn_points[0]+Vector3(0,0,3.2)
		_build_portal()
		portal.rotation.y = atan2(-dungeon.forward.x,-dungeon.forward.y)
	_build_travel_portals()
	for i in patrol_sites.size():
		var site := mob_spawn_site(patrol_sites[i])
		if site.is_finite() and site!=patrol_sites[i]:
			_move_patrol_site(i,site)
	_form_patrols()

func _move_patrol_site(index: int, site: Vector3) -> void:
	if dungeon:
		var elite := dungeon.elites.find(patrol_sites[index])
		if elite>=0:
			dungeon.elites[elite] = site
		dungeon.residents[index] = site
	patrol_sites[index] = site

func _form_patrols() -> void:
	# Keep elite sites intact and leave a solo resident in each castle stage.
	# An independent seeded draw reconstructs group homes on reload.
	var draw := RandomNumberGenerator.new()
	draw.seed = map_seed ^ 0x7db35
	var pool: Array[int] = []
	for i in patrol_sites.size():
		if (dungeon and patrol_sites[i] in dungeon.elites) or (not dungeon and i%3==0):
			continue
		pool.insert(draw.randi_range(0,pool.size()),i)
	for group in 2:
		var count := draw.randi_range(4,5)
		for index in pool:
			var center := patrol_sites[index]
			var sites: Array[Vector3] = [center]
			var angle := draw.randf_range(0,TAU)
			for i in 8:
				var site := center+Vector3.RIGHT.rotated(Vector3.UP,angle+i*PI/4)*1.65
				if not walkable(site) or not mob_spawn_clear(site) or not walkable(center.lerp(site,0.5)):
					continue
				if patrol_sites.any(func(p): return p.distance_to(site)<1.0):
					continue
				sites.append(site)
				if sites.size()==count:
					break
			if sites.size()<count or pool.size()<count:
				continue
			pool.erase(index)
			var members := [index]
			while members.size()<count:
				members.append(pool.pop_back())
			# Spawn the leader before its followers, including on reload.
			members.sort()
			for i in members.size():
				_move_patrol_site(members[i],sites[i])
				if i>0:
					patrol_leaders[sites[i]] = center
			break

func _layout() -> void:
	# Keep the approach to each gate straight. Random mirroring and offsets
	# vary individual passages without moving a spawn behind a locked gate.
	for i in (0 if map_id in [OUTDOOR,CASTLE] else SEALS):
		var depth := (i*5+3)*stride+rng.randi_range(-2,2)
		galleries.append(Vector2i(depth,1 if rng.randf()<0.5 else -1))
	var mirror := -1.0 if rng.randf() < 0.5 else 1.0
	for i in SEALS*5+1:
		var offset: float = LAYOUTS[map_id][i%7]*mirror+rng.randf_range(-2.2,2.2)
		if i == 0 or map_id==CASTLE:
			offset = 0.0
		elif i%5 == 1 and i > 1:
			offset = bends.back()
		elif map_id==0:
			offset = clampf(bends.back()+rng.randf_range(-5,5),-7,7) if i>1 else 0.0
		bends.append(offset)
		path.append(Vector3(offset,0,-i*stride))
	exit_position = path.back() + Vector3.FORWARD*12
	spawn_points.append(Vector3(rng.randf_range(-0.65,0.65),0,0))
	spawn_points.append(_at(4.6,rng.randf_range(-1.9,1.9)))
	for leg in [2, 9, 17]:
		spawn_points.append(_at(leg*stride+rng.randf_range(-2,2),rng.randf_range(-1.8,1.8)))

func _patrol_sites() -> void:
	# Spread the 15 sentries over the five stretches between seals. Preserve
	# the three original spawn draws so existing saves keep their exact layout.
	var scatter := RandomNumberGenerator.new()
	scatter.seed = map_seed ^ 0x7db35
	for section in SEALS:
		# The first slot in each stretch is reserved for its original resident.
		# On legacy loads the other two slots replace the old gate reinforcements.
		var anchor: int = {0:2,1:3,3:4}.get(section,-1)
		for lane in 3:
			if lane==0 and anchor>=0:
				patrol_sites.append(spawn_points[anchor])
				continue
			var local_leg := lane-1 if section==1 else lane
			var leg := section*5.0+1.65+local_leg*1.12+scatter.randf_range(-0.15,0.15)
			var d := leg*stride
			var spread := 17.0 if map_id==OUTDOOR else 3.2
			var site := _at(d)
			for attempt in 8:
				var candidate := _at(d,scatter.randf_range(-spread,spread))
				if walkable(candidate):
					site = candidate
					break
			patrol_sites.append(site)

func walkable(p: Vector3) -> bool:
	if map_id==CASTLE:
		var pos := Vector2(p.x,p.z)
		if not castle_floor.any(func(rect: Rect2): return rect.has_point(pos)):
			return false
	elif dungeon:
		if not dungeon.walkable(p):
			return false
	else:
		var index := -p.z-START_DEPTH
		var row := floori(index)
		if row<1 or row>=map_banks.size()-2:
			return false
		var banks := map_banks[row].lerp(map_banks[row+1],index-row)
		if p.x<banks.x+0.9 or p.x>banks.y-0.9:
			return false
	var point := Vector2(p.x,p.z)
	for pillar in map_pillars:
		if pillar.grow(0.65).has_point(point):
			return false
	return true

func _at(d: float, across := 0.0) -> Vector3:
	var t := clampf(d/stride,0,bends.size()-1)
	var i := mini(floori(t),bends.size()-2)
	var x := lerpf(bends[i],bends[i+1],smoothstep(0.0,1.0,t-i))
	return Vector3(x+across,0,-d)

func _look() -> void:
	var env: Environment = get_parent().get_node("WorldEnvironment").environment.duplicate()
	get_parent().get_node("WorldEnvironment").environment = env
	env.background_color = Color(MIST[map_id]).darkened(0.8)
	env.ambient_light_color = Color(MIST[map_id]).lightened(0.32)
	env.ambient_light_energy = 0.27
	env.fog_enabled = true
	env.fog_light_color = Color(MIST[map_id])
	env.fog_light_energy = 0.82
	env.fog_density = 0.009
	env.fog_sky_affect = 0.0
	if RenderingServer.get_current_rendering_method() != "mobile":
		env.ssao_enabled = true
		env.ssao_radius = 1.5
		env.ssao_intensity = 3.5
		env.ssao_detail = 0.82
	env.glow_intensity = 0.63
	env.glow_bloom = 0.045
	var sun: DirectionalLight3D = get_parent().get_node("Moon")
	sun.rotation_degrees = Vector3(-58, -37, 0)
	sun.light_energy = 0.51
	sun.light_color = Color("c4d9ed") if map_id != 1 else Color("f6c195")
	sun.directional_shadow_max_distance = 36
	sun.shadow_blur = 2.4
	sun.shadow_normal_bias = 1.6
	seal_bars.shader = preload("res://scripts/SealBar.gdshader")
	seal_bars.set_shader_parameter("tint",Color(LIGHT[map_id]).darkened(0.32))
	surface.shader = SURFACE
	surface.set_shader_parameter("biome",map_id)
	surface.set_shader_parameter("mineral",Color(VEIN[map_id]))
	surface.set_shader_parameter("water",Color(WATER[map_id]))
	surface.set_shader_parameter("grain",_weathering())

static var grain_texture: ImageTexture

# Pack erosion, fracture distance and mineral mottling into a single repeating texture.
static func _weathering() -> ImageTexture:
	if grain_texture:
		return grain_texture
	var layers: Array[PackedByteArray] = []
	for channel in 3:
		var noise := FastNoiseLite.new()
		noise.seed = 1924 + channel*37
		noise.frequency = [0.026,0.035,0.051][channel]
		noise.fractal_octaves = 6
		if channel == 1:
			noise.noise_type = FastNoiseLite.TYPE_CELLULAR
			noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
			noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		var image := noise.get_seamless_image(512,512,false,false,0.18)
		image.convert(Image.FORMAT_L8)
		layers.append(image.get_data())
	var pixels := PackedByteArray()
	pixels.resize(512*512*3)
	for i in 512*512:
		pixels[3*i] = layers[0][i]
		pixels[3*i+1] = layers[1][i]
		pixels[3*i+2] = layers[2][i]
	var packed := Image.create_from_data(512,512,false,Image.FORMAT_RGB8,pixels)
	packed.generate_mipmaps()
	grain_texture = ImageTexture.create_from_image(packed)
	return grain_texture

func _width(d: float, side: int) -> float:
	var zone_len := 5.0*stride
	var distance := absf(wrapf(d+zone_len*0.5,0.0,zone_len)-zone_len*0.5)
	var room := 1.0-smoothstep(0.0,8.0,distance)
	var shelf := maxf(0.0,sin(d*0.16+phase+side*1.6))
	var bulge: float = pow(shelf,4.0)*[3.1,1.8,5.3,2.5,4.2, 3.1, 3.1][map_id] # Extended to 7 elements
	var width := float(WIDTH[map_id])+room*2.7+bulge+width_noise.get_noise_2d(d,side*27)*2.1
	if map_id==0:
		width = 3.2+room*4.5+width_noise.get_noise_2d(d,side*27)*0.8
	var throat := absf(wrapf(d-7.5+zone_len*0.5,0.0,zone_len)-zone_len*0.5)
	if d > 11.0:
		width = lerpf(3.65,width,smoothstep(0.0,3.8,throat))
	# Widen the outer bank around a freestanding rock buttress. Both sides
	# lead back to the same chamber without providing a way around a seal.
	for gallery in galleries:
		if gallery.y == side:
			var opening := 1.0-smoothstep(3.5,10.5,absf(d-gallery.x))
			var turn := (_at(gallery.x).x-_at(d).x)*side
			width = maxf(width,lerpf(width,13.3+turn+sin(d*0.59+phase)*0.45,opening))
	return maxf(3.65,width)

func _solid(body: StaticBody3D, p: Vector3, size: Vector3, yaw := 0.0) -> void:
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	hit.position = p
	hit.rotation.y = yaw

func _carve() -> void:
	var end := stride*SEALS*5+18
	_solid(walls,Vector3(0,-0.5,-end*0.5),Vector3(96,1,end+24))
	var chunk := CaveMesh.new(rng)
	_gallery_rocks(chunk)
	var prev: Array[Vector3] = []
	var prev_colors: Array[Color] = []
	var prev_wet: Array[float] = []
	for d in range(START_DEPTH,end+1):
		var mid := _at(d)
		var left := _width(d,-1)
		var right := _width(d,1)
		var row: Array[Vector3] = []
		var tints: Array[Color] = []
		var moisture: Array[float] = []
		for i in COLUMNS+1:
			var u := 2.0*i/COLUMNS-1.0
			var edge := absf(u)
			var p := mid+Vector3.RIGHT*u*(left if u<0 else right)
			var field := width_noise.get_noise_2d(p.x,d)
			p.y = -0.015+field*0.065+rng.randf_range(-0.024,0.024)+pow(edge,5.0)*0.25
			var shade := (1.0-0.8*pow(edge,2.8))*(1.0+field*0.32)
			var col := soil.lerp(stone,smoothstep(0.1,0.83,edge+field*0.26))*shade
			col.a = shade
			var channel := 0.58+0.12*sin(d*0.36+phase)+field*0.17
			var waterline := 1.0-smoothstep(0.025,0.22,absf(edge-channel))
			var saturation := waterline*(0.62+0.32*sin(d*0.19+u*2.6+phase)) + field*0.23
			row.append(p)
			tints.append(col)
			moisture.append(saturation+0.11)
			if i > 0 and not prev.is_empty():
				chunk.ground(prev[i-1],row[i-1],row[i],prev_colors[i-1],tints[i-1],col,Vector3(prev_wet[i-1],moisture[i-1],moisture[i]))
				chunk.ground(prev[i-1],row[i],prev[i],prev_colors[i-1],col,prev_colors[i],Vector3(prev_wet[i-1],moisture[i],prev_wet[i]))
		map_banks.append(Vector2(mid.x-left+WALL_INSET,mid.x+right-WALL_INSET))
		for side in [-1,1]:
			var edge := row[0] if side < 0 else row.back() as Vector3
			if not prev.is_empty():
				var last: Vector3 = prev[0] if side < 0 else prev.back()
				var span := edge-last
				_solid(walls,(last+edge)*0.5+Vector3(-side*WALL_INSET,1.65,0),Vector3(0.48,4.8,span.length()+0.38),atan2(span.x,span.z))
			_bank(chunk,edge,side,d)
		if d%12 == 0:
			_beacon(chunk,d)
		if d%18 == 0:
			chunk.finish(self,surface)
			chunk = CaveMesh.new(rng)
		prev = row
		prev_colors = tints
		prev_wet = moisture
	for d in [START_DEPTH,end]:
		var center := _at(d)
		_solid(walls,center+Vector3.UP*2,Vector3(32,5,1))
		for i in range(-12,13):
			chunk.formation(center+Vector3(i,-0.55,0),Vector3(1.7,rng.randf_range(3,6),1.2),stone,1)
	chunk.finish(self,surface)

func _bank(chunk: CaveMesh, p: Vector3, side: int, d: int) -> void:
	var inward := Vector3.LEFT*side
	var h := rng.randf_range(3.7,6.6)+sin(d*0.42)*0.8
	var basalt := map_id == 1
	var body := 3 if basalt else 1
	# The high outer talus closes gaps above the near wall on tight bends.
	if d%2 == 0:
		chunk.formation(p-inward*4.8-Vector3.UP,Vector3(3.6,8.5,4.2),stone*0.36,1,-inward*1.6)
	var tilt := inward*rng.randf_range(-1.4,0.46)
	var shade := stone*rng.randf_range(0.62,1.19)
	chunk.formation(p-inward*1.65-Vector3.UP*0.9,Vector3(2.3,h+1.3,2.45),shade*0.68,1,tilt)
	chunk.formation(p-inward*0.62-Vector3.UP*0.8,Vector3(1.24,h*0.75,1.38),shade,body,tilt*0.4)
	if basalt:
		for i in 3:
			chunk.formation(p+inward*rng.randf_range(0.0,0.72)+Vector3(0,-0.48,i*0.33),Vector3(0.44,h*rng.randf_range(0.18,0.61),0.56),shade*0.82,3)
	if rng.randf() < 0.25:
		var mass := rng.randf_range(0.65,1.44)
		chunk.formation(p+inward*0.31-Vector3.UP*0.62,Vector3(mass,1.8*mass,1.62*mass),shade,1,inward*0.5)
	for i in rng.randi_range(3,6):
		var r := rng.randf_range(0.17,0.77)
		var pos := p+inward*rng.randf_range(0.24,1.3)+Vector3(0,-0.29,rng.randf_range(-0.58,0.58))
		chunk.formation(pos,Vector3(r,r*rng.randf_range(0.7,1.5),r*1.13),shade,0)
	for i in 8:
		var r := rng.randf_range(0.045,0.25)
		var pos := p+inward*rng.randf_range(1.1,3.85)+Vector3(0,-p.y+r*0.04,rng.randf_range(-0.6,0.6))
		chunk.formation(pos,Vector3(r,r*0.64,r*1.35),shade*rng.randf_range(0.47,1.3))
	var base := p+inward*1.1-Vector3.UP*0.22
	if d%4 == 0:
		var center := _at(d,inward.x*rng.randf_range(-2.2,2.2))
		for j in 11:
			var pebble := rng.randf_range(0.026,0.118)
			var pos := center+Vector3(rng.randf_range(-0.74,0.74),-0.015,rng.randf_range(-0.64,0.64))
			chunk.formation(pos,Vector3(pebble,pebble*0.48,pebble*1.24),shade*0.88)
	match map_id:
		0:
			for i in rng.randi_range(1,3):
				chunk.fern(base+inward*rng.randf_range(0,0.64),rng.randf_range(0.36,1.19),Color("7d9842").srgb_to_linear())
			if d%5 == 0:
				var ledge := base+Vector3.UP*3.05-inward*0.68
				chunk.formation(ledge,Vector3(0.93,0.86,1.92),shade,1)
				for i in 9:
					var root := ledge+inward*rng.randf_range(0.42,0.79)+Vector3(0,0.24,rng.randf_range(-1.28,1.28))
					chunk.vine(root,rng.randf_range(0.65,2.63),Color("7d9138").srgb_to_linear())
				for i in 4:
					chunk.mushroom(base+Vector3(rng.randf_range(-0.46,0.46),0,rng.randf_range(-0.55,0.55)),rng.randf_range(0.22,0.62),Color("efae5d").srgb_to_linear())
		1:
			if d%4 == 0:
				for i in 4:
					chunk.formation(base+inward*rng.randf_range(0,0.7),Vector3(0.065,rng.randf_range(0.21,0.78),0.09),Color("fa571b").srgb_to_linear(),2,inward*0.19,2.5)
		2,3:
			if d%3 == 0 or rng.randf()<0.18:
				var count := 7 if map_id == 2 else 4
				for i in count:
					var height := rng.randf_range(0.54,2.4) if map_id == 2 else rng.randf_range(0.7,3.35)
					var spread := Vector3(rng.randf_range(-0.6,0.6),0,rng.randf_range(-0.75,0.75))
					var width := height*rng.randf_range(0.084,0.21)
					var color := accent.lerp(Color.WHITE,rng.randf_range(0.02,0.29))
					if map_id == 2:
						color = Color("27c6bf").srgb_to_linear().lerp(Color("72edff").srgb_to_linear(),rng.randf())
					chunk.formation(base+spread*0.64,Vector3(width,height,width),color,2,spread*height*0.54,0.37 if map_id == 2 else 0.06)
			if map_id == 3:
				# Slender hanging icicles beneath overhanging ice shelves.
				if d%4 == 0 and rng.randf()<0.79:
					var shelf := base+Vector3.UP*3.35-inward*0.46
					chunk.formation(shelf,Vector3(1.21,0.44,2.15),Color("cbe4f3").srgb_to_linear())
					for i in 12:
						chunk.formation(shelf+inward*0.54+Vector3(0,0.18,rng.randf_range(-1.28,1.28)),Vector3(0.13,-rng.randf_range(0.6,1.98),0.12),accent,2,Vector3.ZERO,0.14)
				chunk.formation(base-Vector3.UP*0.35,Vector3(1.1,0.68,1.5),Color("d4e6f4").srgb_to_linear())
		4:
			if rng.randf()<0.51:
				for i in 5:
					var h1 := rng.randf_range(0.22,1.52)
					chunk.mushroom(base+Vector3(rng.randf_range(-0.61,0.61),0,rng.randf_range(-0.7,0.7)),h1,accent.lerp(Color("544dc5").srgb_to_linear(),rng.randf()))
			else:
				chunk.formation(base,Vector3(0.61,h*0.59,0.72),shade,4)

func _lamp(pos: Vector3, tint: Color, power: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = tint
	lamp.light_energy = power
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.5
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 20
	lamp.distance_fade_length = 9
	add_child(lamp)
	return lamp

func _beacon(chunk: CaveMesh, d: int) -> void:
	var side := 1 if d%24 == 0 else -1
	var p := _at(d,side*(_width(d,side)-1.95))
	_cairn(chunk,p)
	_lamp(_at(d+4,-side*(_width(d+4,-side)-2.0))+Vector3.UP*1.9,Color(LIGHT[map_id]),4.1,7.8)

func _cairn(chunk: CaveMesh, p: Vector3) -> void:
	for i in 4:
		var r := 0.56-i*0.086
		chunk.formation(p+Vector3.UP*(i*0.23-0.09),Vector3(r,0.4,r),stone*0.68)
	var flame := p+Vector3.UP*0.95
	chunk.lantern(flame)
	lanterns.append(_lamp(flame+Vector3.UP*0.36,Color("ffb365"),4.5,6.6))

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_discover_visible_roads(camera)
		var feet := (get_parent().get_node("Player") as Node3D).global_position
		for mat in [surface,seal_bars]:
			mat.set_shader_parameter("hero_feet",feet)
			mat.set_shader_parameter("camera_eye",camera.global_position)
	var t := Time.get_ticks_msec()*0.001
	for lamp in lanterns:
		var x := t+lamp.position.z
		lamp.light_energy = 4.5+0.22*sin(7*x)+0.12*cos(15*x)

func _seals() -> void:
	for i in SEALS:
		var chamber := path[(i+1)*5]
		var dir := Castle.gate_direction(i) if map_id==CASTLE else Vector3.FORWARD
		var frame := CaveMesh.new(rng)
		# Frame the final vortex from behind so the arch never hides the entrance.
		var frame_at := exit_position+Vector3.FORWARD*0.62 if i==SEALS-1 else chamber+Vector3.FORWARD*7.5
		if map_id!=CASTLE or i==SEALS-1:
			frame.arch(frame_at,stone.lightened(0.04))
		if i==SEALS-1:
			for side in [-1,1]:
				var foot := chamber+Vector3(side*3.2,-0.1,-7.5)
				frame.formation(foot,Vector3(0.58,2.52,0.64),stone,3)
		frame.finish(self,surface)
		var gate := StaticBody3D.new()
		gate.name = "Seal%d" % (i+1)
		add_child(gate)
		gates.append(gate)
		gate.position = chamber+dir*7.5
		_solid(gate,Vector3.UP*2,Vector3(6.6 if map_id in [OUTDOOR,CASTLE] else 13.0,5,0.68))
		for j in range(-5,6):
			var bar := block(gate.position+Vector3(j*0.54,1.08+0.19*sqrt(22.0-j*j*0.84),0),Vector3(0.09,2.16+0.38*sqrt(22.0-j*j*0.84),0.09),Color(LIGHT[map_id]).darkened(0.32),0.68)
			bar.material_override = seal_bars
			bar.reparent(gate)
		if dir==Vector3.RIGHT:
			gate.rotation.y = -PI/2
		_lamp(chamber+Vector3.UP*2.7+dir*5.7,Color("ffba78"),4.8,6.0)
		_lamp(chamber+Vector3.UP*3.1,Color(LIGHT[map_id]),4.0,9.0)
	waypoint_position = spawn_points[0]+Vector3(0,0,3.2)
	_build_portal()

func waypoint_at(pointer: Vector2, at: Vector3, require_near := true) -> bool:
	if not portal.is_visible_in_tree():
		return false
	if require_near and not portal_in_reach(waypoint_position,at):
		return false
	return _portal_pointer_at(pointer)

func discover_road(id: int) -> void:
	if id in known_roads:
		return
	known_roads.append(id)
	get_parent().get_node("GameUI").request_autosave()

func _discover_visible_roads(camera: Camera3D) -> void:
	if known_roads.size()==travel_portals.size():
		return
	var space := get_world_3d().direct_space_state
	for road in travel_portals:
		var node: Node3D = road.node
		if road.id in known_roads or not node.is_visible_in_tree():
			continue
		# Test the face and rim so the first visible part counts, even at screen edges.
		for i in range(-1,8):
			var point := node.global_position
			if i>=0:
				point += node.global_basis.x*cos(i*PI/4)*1.18+Vector3.UP*sin(i*PI/4)*1.18
			if not camera.is_position_in_frustum(point):
				continue
			var ray := PhysicsRayQueryParameters3D.create(camera.global_position,point)
			ray.exclude = [get_parent().player.get_rid()]
			if space.intersect_ray(ray).is_empty():
				discover_road(road.id)
				break

func portal_in_reach(base: Vector3, at: Vector3) -> bool:
	return at.distance_squared_to(base) <= 3.25*3.25

func mob_spawn_clear(at: Vector3) -> bool:
	var point := at.slide(Vector3.UP)
	if point.distance_to(waypoint_position) < MOB_SPAWN_CLEARANCE:
		return false
	for road in travel_portals:
		if point.distance_to(road.position) < MOB_SPAWN_CLEARANCE:
			return false
	return not town_portal or point.distance_to(town_portal.position) >= MOB_SPAWN_CLEARANCE

func mob_spawn_site(at: Vector3) -> Vector3:
	if mob_spawn_clear(at):
		return at
	# Search outward on continuous floor, including when a town portal
	# opens on a dormant boss altar. Keep the road and arrival point fixed.
	var directions: Array[Vector3] = []
	for i in 16:
		directions.append(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16))
	for radius in range(1,13):
		for i in range(directions.size()-1,-1,-1):
			var site := at.slide(Vector3.UP)+directions[i]*radius
			if not walkable(site):
				directions.remove_at(i)
			elif mob_spawn_clear(site):
				return site
	return Vector3.INF

func connected_portal_at(pointer: Vector2, at: Vector3, require_near := true) -> int:
	for entry in travel_portals:
		var base: Vector3 = entry.position
		if require_near and not portal_in_reach(base,at):
			continue
		var node: Node3D = entry.node
		var face := Plane(node.global_basis.z,node.global_position)
		var camera := get_viewport().get_camera_3d()
		var hit = face.intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
		if hit != null and hit.y >= 0 and node.global_position.distance_squared_to(hit) <= 1.26*1.26:
			return entry.id
	return -1

func connected_portal_hover(pointer: Vector2, at: Vector3) -> String:
	var id := connected_portal_at(pointer,at,false)
	return NAMES[id] if id>=0 else ""

func connected_maps() -> Array:
	var destinations: Array[int] = []
	for link in ROAD_LINKS:
		if map_id in link:
			destinations.append(link[1] if link[0]==map_id else link[0])
	return destinations

func _travel_direction(destination: int) -> Vector3:
	var delta: Vector2 = MAP_POINTS[destination]-MAP_POINTS[map_id]
	if absf(delta.x) >= absf(delta.y):
		return Vector3.RIGHT*signf(delta.x)
	return Vector3.BACK*signf(delta.y)

func _travel_bounds() -> Rect2:
	if dungeon:
		return Rect2(dungeon.bounds)
	if map_id == VILLAGE:
		return Rect2(-Village.EDGE,-Village.NORTH,2*Village.EDGE,Village.NORTH-START_DEPTH)
	var bounds := castle_floor.front() as Rect2
	for room in castle_floor:
		bounds = bounds.merge(room)
	return bounds

func _travel_position(destination: int) -> Vector3:
	var outward := _travel_direction(destination)
	var across := Vector3(-outward.z,0,outward.x)
	var bounds := _travel_bounds()
	var center := Vector3(bounds.get_center().x,0,bounds.get_center().y)
	var size := Vector3(bounds.size.x,0,bounds.size.y)
	var depth := absf(size.dot(outward))
	var width := absf(size.dot(across))
	# Sweep inward one row at a time. Prefer the middle of equally distant sites.
	for row in ceili(depth):
		var middle := center+outward*(depth*0.5-row-0.5)
		for index in ceili(width):
			var offset := ceili(index*0.5)*(1 if index%2 else -1)
			var spot := middle+across*offset
			# Arriving behind a locked castle gate would strand a new character.
			if map_id == CASTLE and Castle.STAGE[Castle.room_at(spot)] != 0:
				continue
			if not walkable(spot) or not walkable(spot+outward*0.75):
				continue
			if not walkable(spot+across) or not walkable(spot-across):
				continue
			var arrival := spot-outward*1.5
			if not walkable(arrival) or arrival.distance_to(waypoint_position)<3.0:
				continue
			if spot.distance_to(waypoint_position)<3.1 or travel_portals.any(func(p): return spot.distance_to(p.position)<3.5):
				continue
			return spot
	push_error("No clear road to "+NAMES[destination])
	return spawn_points[0]

func arrival_position(source: int) -> Vector3:
	for road in travel_portals:
		if road.id == source:
			return road.position-_travel_direction(source)*1.5
	return spawn_points[0]

func _build_travel_portals() -> void:
	travel_portals.clear()
	for destination in connected_maps():
		var base := _travel_position(destination)
		var node := Node3D.new()
		node.name = "PortalTo"+NAMES[destination].replace(" ","")
		node.position = base+Vector3.UP*1.55
		node.rotation.y = -_travel_direction(destination).x*PI/2
		add_child(node)
		var rim := ring(1.18,Color(LIGHT[destination]),2.0)
		rim.rotation.x = PI/2
		rim.reparent(node,false)
		rim.position = Vector3.ZERO
		var vortex := portal_surface(Vector2(2.35,2.35),Color(LIGHT[destination]))
		vortex.position.z = 0.02
		node.add_child(vortex)
		var lamp := _lamp(node.position,Color(LIGHT[destination]),3.0,4.0)
		lamp.reparent(node)
		lamp.position = Vector3(0,0,0)
		travel_portals.append({"id":destination,"node":node,"position":base})

func village_waypoint_at(pointer: Vector2, at: Vector3) -> bool:
	return waypoint_at(pointer,at)

func village_portal_at(pointer: Vector2) -> bool:
	return map_id == VILLAGE and portal.is_visible_in_tree() and _portal_pointer_at(pointer)

func _portal_pointer_at(pointer: Vector2) -> bool:
	# Test the circular opening in world space as the camera follows the player.
	var camera := get_viewport().get_camera_3d()
	var center := portal.global_position
	var face := Plane(Vector3.UP,center)
	var hit = face.intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
	return hit != null and hit.y >= 0 and center.distance_squared_to(hit) <= PORTAL_RADIUS*PORTAL_RADIUS

func _build_portal() -> void:
	portal.name = "Waypoint"
	add_child(portal)
	portal.position = waypoint_position+Vector3.UP*0.08
	portal.hide()
	_build_waypoint()

func _build_waypoint() -> void:
	# Leave the floor collider uninterrupted across the shallow bevel.
	var base := CylinderMesh.new()
	base.top_radius = 1.42
	base.bottom_radius = PORTAL_RADIUS
	base.height = 0.1
	base.radial_segments = 24
	var stone := piece(base,portal.position-Vector3.UP*0.06,Color("282337"))
	stone.reparent(portal)
	var seal := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6,6)
	seal.mesh = plane
	waypoint_glow.shader = preload("res://scripts/Waypoint.gdshader")
	seal.material_override = waypoint_glow
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	portal.add_child(seal)
	waypoint_light = _lamp(portal.position+Vector3.UP*0.72,Color("ff1226"),2.6,3.8)
	waypoint_light.reparent(portal)

func set_waypoint_active(active: bool, burst := false) -> void:
	if waypoint_active == active:
		return
	waypoint_active = active
	waypoint_changed.emit(active)
	var tint := Color("ffcd69") if active else Color("ff1226")
	if not burst or not active:
		waypoint_glow.set_shader_parameter("charge",1.0 if active else 0.0)
		waypoint_light.light_color = tint
		return
	var flash := portal.create_tween().set_parallel()
	flash.tween_method(func(value: float): waypoint_glow.set_shader_parameter("charge",value),0.0,1.0,0.75)
	flash.tween_property(waypoint_light,"light_energy",9.0,0.08)
	flash.tween_property(waypoint_light,"light_energy",2.6,0.55).set_delay(0.08)
	flash.tween_property(waypoint_light,"light_color",tint,0.35).set_delay(0.12)

func portal_surface(dimensions: Vector2, tint: Color) -> MeshInstance3D:
	var vortex := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = dimensions
	vortex.mesh = face
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://scripts/MenuPortal.gdshader")
	glow.set_shader_parameter("grain",surface.get_shader_parameter("grain"))
	glow.set_shader_parameter("tint",tint)
	vortex.material_override = glow
	return vortex

func _gallery_rocks(chunk: CaveMesh) -> void:
	for gallery in galleries:
		var p := _at(gallery.x,5.9*gallery.y)
		var footprint := Vector2(3.1,3.8)
		map_pillars.append(Rect2(Vector2(p.x,p.z)-footprint/2.0,footprint))
		_solid(walls,p+Vector3.UP*2,Vector3(footprint.x,5,footprint.y))
		for j in 8:
			var foot := p+Vector3(rng.randf_range(-1,1),-0.42,rng.randf_range(-1.5,1.5))
			chunk.formation(foot,Vector3(1.43,rng.randf_range(3.5,6.4),1.58),stone,1)
		for j in 16:
			var offset := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/16)*2.1
			chunk.formation(p+offset,Vector3(0.52,0.64,0.47),stone)
		_lamp(p+Vector3(gallery.y*3.6,2.4,0),Color(LIGHT[map_id]),5,8)
