extends RefCounted

# One metre cells in world X/Z.
const Cave = preload("res://scripts/CaveMesh.gd")
const Chest = preload("res://scripts/VillageMesh.gd")
const TUNNEL_RADIUS := 4
const SECRET_RADIUS := 3
const DIRECTIONS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var floor_cells := {}
var rooms: Array[Vector2i] = []
var passages: Array[Vector4i] = []
var residents: Array[Vector3] = []
var bounds: Rect2i
var rng := RandomNumberGenerator.new()

func _world(cell: Vector2i) -> Vector3:
	return Vector3(cell.x,0,cell.y)

func _room(center: Vector2i, rx: int, rz: int) -> void:
	rooms.append(center)
	var shape := rng.randf_range(1.0,1.48)
	for z in range(-rz,rz):
		for x in range(-rx,rx):
			if Vector2((x+0.5)/rx,(z+0.5)/rz).length_squared() <= shape:
				floor_cells[center+Vector2i(x,z)] = true

func _link(a: Vector2i, b: Vector2i, radius := TUNNEL_RADIUS) -> void:
	assert(a.x==b.x or a.y==b.y)
	passages.append(Vector4i(a.x,a.y,b.x,b.y))
	for z in range(mini(a.y,b.y)-radius,maxi(a.y,b.y)+radius):
		for x in range(mini(a.x,b.x)-radius,maxi(a.x,b.x)+radius):
			floor_cells[Vector2i(x,z)] = true

# The three independent routes share only the entrance and the boss chamber.
# Store their actual corridor corners for traversal checks and map diagnostics.
const REQUIRED := 3
var routes: Array = [[],[],[]]
var guardians: Array[Vector3] = []
var elites: Array[Vector3] = []
var treasures: Array[Vector3] = []
var chests: Array[Node3D] = []
var secrets: Array[Vector3] = []
var boss_site: Vector3
var boss_defeated := false
var dead_ends: Array[Vector2i] = []
var across: Vector2i
var forward: Vector2i

func _pick(pool: Array) -> Variant:
	return pool.pop_at(rng.randi_range(0,pool.size()-1))

func _join(a: Vector2i,b: Vector2i,axis: Vector2i,route: Array = [],radius := TUNNEL_RADIUS) -> void:
	var delta := b-a
	var run := delta.x*axis.x+delta.y*axis.y
	var turn := a+axis*roundi(run*rng.randf_range(0.35,0.65))
	var current := a
	for point: Vector2i in [turn,turn+delta-axis*run,b]:
		if current!=point:
			_link(current,point,radius)
			route.append(point)
			current = point

func generate(court) -> void:
	rng.seed = court.map_seed ^ (court.map_id*7919) ^ 0x6a2f
	forward = DIRECTIONS[rng.randi_range(0,3)]
	across = Vector2i(-forward.y,forward.x)
	var columns := rng.randi_range(7,12)
	var grid: Array = []
	var leaves: Array = []
	var depth := 0
	for col in columns:
		var row: Array[Vector2i] = []
		var bend := 0 if col==0 else rng.randi_range(-6,6)
		for lane in 3:
			var offset := bend+(lane-1)*rng.randi_range(19,24)
			var center := forward*(depth+rng.randi_range(-2,2))+across*offset
			if lane==1 and col==0:
				center = Vector2i.ZERO
			row.append(center)
			if lane==1 and col in [0,columns-1]:
				_room(center,9,9)
			else:
				_room(center,rng.randi_range(4,7),rng.randi_range(4,7))
			if lane!=1 and col>0:
				leaves.append([center,lane-1])
		grid.append(row)
		depth += rng.randi_range(20,25)
	boss_site = _world(grid.back()[1])
	court.exit_position = boss_site+_world(forward)*5
	court.spawn_points.assign([Vector3.ZERO,Vector3.FORWARD*6])
	guardians.append(court.spawn_points[1])
	for lane in 3:
		var route: Array = routes[lane]
		route.append(Vector2i.ZERO)
		if lane!=1:
			_join(Vector2i.ZERO,grid[0][lane],across,route)
		for col in range(1,columns):
			_join(grid[col-1][lane],grid[col][lane],forward,route,rng.randi_range(TUNNEL_RADIUS,TUNNEL_RADIUS+1))
		if lane!=1:
			_join(grid.back()[lane],grid.back()[1],across,route)
		# Each route has a guardian. The fourth roaming guardian is placed below.
		guardians.append(_world(grid[rng.randi_range(1,columns-2)][lane]))
	for lane in [0,2]:
		var crossing := rng.randi_range(1,columns-2)
		for col in range(1,columns-1):
			if col==crossing or rng.randf()<0.38:
				_join(grid[col][1],grid[col][lane],across)
	var candidates: Array = []
	for row in grid:
		for center: Vector2i in row:
			var site := _world(center)
			if center!=Vector2i.ZERO and site!=boss_site and site not in guardians:
				candidates.append(site)
	guardians.append(_pick(candidates))
	var ends := rng.randi_range(4,8)
	var caches := rng.randi_range(2,mini(4,ends-1))
	var hidden := rng.randi_range(1,mini(3,caches))
	for i in ends:
		var branch: Array = _pick(leaves)
		var parent: Vector2i = branch[0]
		var direction: Vector2i = across*int(branch[1])
		var end := parent+direction*rng.randi_range(17,21)
		dead_ends.append(end)
		_room(end,rng.randi_range(4,6),rng.randi_range(4,6))
		_link(parent,end,SECRET_RADIUS if i<hidden else TUNNEL_RADIUS)
		if i<hidden:
			secrets.append(_world(parent+direction*9))
		if i<caches:
			treasures.append(_world(end))
		else:
			residents.append(_world(end))
	var elite_count := rng.randi_range(2,5)
	for i in elite_count:
		elites.append(_pick(candidates))
	residents.append_array(elites)
	while residents.size()<15 and not candidates.is_empty():
		residents.append(_pick(candidates))
	court.patrol_sites.assign(residents)
	for cell: Vector2i in floor_cells:
		bounds = bounds.expand(cell)
	bounds.size += Vector2i.ONE

func walkable(p: Vector3) -> bool:
	for x in [-0.65,0.65]:
		for z in [-0.65,0.65]:
			if not floor_cells.has(Vector2i(floori(p.x+x),floori(p.z+z))):
				return false
	return true

func _terrain(court, p: Vector3) -> Color:
	var field: float = court.width_noise.get_noise_2d(p.x,p.z)
	var color: Color = court.soil.lerp(court.stone,0.4+field*0.5)*(0.86+field*0.32)
	color.a = 0.14+maxf(0,field)*1.6
	return color

func build(court) -> void:
	var chunk := Cave.new(rng)
	var border := {}
	var middle := bounds.get_center()
	court._solid(court.walls,_world(middle)+Vector3.DOWN*0.5,Vector3(bounds.size.x+4,1,bounds.size.y+4))
	var count := 0
	for cell: Vector2i in floor_cells:
		var p := _world(cell)
		var a := p+Vector3.BACK
		var b := p+Vector3.RIGHT
		var c := b+Vector3.BACK
		var ca := _terrain(court,a)
		var cp := _terrain(court,p)
		var cb := _terrain(court,b)
		var cc := _terrain(court,c)
		chunk.ground(a,p,b,ca,cp,cb,Vector3(ca.a,cp.a,cb.a))
		chunk.ground(a,b,c,ca,cb,cc,Vector3(ca.a,cb.a,cc.a))
		for dir: Vector2i in DIRECTIONS:
			if not floor_cells.has(cell+dir):
				border[cell+dir] = cell
		count += 1
		if count%600==0:
			chunk.finish(court,court.surface)
			chunk = Cave.new(rng)
	chunk.finish(court,court.surface)
	count = 0
	chunk = Cave.new(rng)
	for cell: Vector2i in border:
		var at := _world(cell)+Vector3(0.5,0,0.5)
		var inward := _world(border[cell]-cell)
		court._solid(court.walls,at+Vector3.UP*2,Vector3(1,6,1))
		var color: Color = court.stone*rng.randf_range(0.65,1.1)
		chunk.formation(at-Vector3.UP*0.6,Vector3(1.02,rng.randf_range(4.5,7),1.02),color,1)
		chunk.formation(at+inward*0.43-Vector3.UP*0.3,Vector3(0.61,rng.randf_range(0.6,2.1),0.63),color*0.8,1)
		if rng.randf()<0.45:
			chunk.fern(at+inward*0.9,rng.randf_range(0.35,0.95),Color("7d9842").srgb_to_linear())
		if rng.randf()<0.18:
			chunk.mushroom(at+inward,rng.randf_range(0.25,0.6),Color("efae5d").srgb_to_linear())
		count += 1
		if count%70==0:
			chunk.finish(court,court.surface)
			chunk = Cave.new(rng)
	# Fill the space beyond the cliff edge without blocking nearby passages.
	for x in range(bounds.position.x-6,bounds.end.x+6,3):
		for z in range(bounds.position.y-6,bounds.end.y+6,3):
			var cell := Vector2i(x,z)
			if floor_cells.has(cell) or border.has(cell):
				continue
			var clear := true
			for dx in range(-2,3):
				for dz in range(-2,3):
					if floor_cells.has(cell+Vector2i(dx,dz)):
						clear = false
						break
				if not clear:
					break
			if clear:
				chunk.formation(_world(cell)-Vector3.UP,Vector3(2.6,rng.randf_range(5,9),2.6),court.stone*0.46,1)
		if x%4==0:
			chunk.finish(court,court.surface)
			chunk = Cave.new(rng)
	# Mark the three paths with amber lights. Leave the narrow secrets unlit.
	for route in routes:
		for i in range(1,route.size()):
			var a := _world(route[i-1])
			var b := _world(route[i])
			if a.distance_to(b)>=8:
				court._cairn(chunk,a.lerp(b,0.5)+a.direction_to(b).cross(Vector3.UP)*(TUNNEL_RADIUS-0.8))
	for door in secrets:
		for i in 22*SECRET_RADIUS:
			var root := door+_world(forward)*rng.randf_range(-SECRET_RADIUS,SECRET_RADIUS)+Vector3.UP*3.7
			chunk.vine(root,rng.randf_range(2.6,3.8),Color("7d9138").srgb_to_linear())
	for center in rooms:
		court._lamp(_world(center)+Vector3.UP*3,court.accent,3.6,10)
	chunk.finish(court,court.surface)
	build_landmarks(court)

func build_landmarks(court) -> void:
	for site in guardians:
		var circle = court.ring(2.55,court.accent,1.2)
		circle.position = site+Vector3.UP*0.06
	var altar = court.ring(3.7,Color("ff9861"),1.8)
	altar.position = boss_site+Vector3.UP*0.06
	for site in treasures:
		var chest := Node3D.new()
		court.add_child(chest)
		chests.append(chest)
		chest.position = site
		var mesh := Chest.new(rng)
		mesh.chest(Vector3.ZERO)
		mesh.finish(chest,court.surface)
		court._lamp(site+Vector3.UP*2,Color("ffc26b"),4,5)
