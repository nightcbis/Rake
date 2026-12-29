extends RefCounted

# One metre cells in world X/Z. A section owns only the space between its
# gates, so optional paths cannot connect across a locked seal.
const Cave = preload("res://scripts/CaveMesh.gd")
const Chest = preload("res://scripts/VillageMesh.gd")
const DIRECTIONS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var floor_cells := {}
var rooms: Array[Vector2i] = []
var passages: Array[Vector4i] = []
var secret_door: Vector3
var residents: Array[Vector3] = []
var elite_home: Vector3
var treasure: Vector3
var chest: Node3D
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

func _link(a: Vector2i, b: Vector2i, radius := 2) -> void:
	assert(a.x==b.x or a.y==b.y)
	passages.append(Vector4i(a.x,a.y,b.x,b.y))
	for z in range(mini(a.y,b.y)-radius,maxi(a.y,b.y)+radius):
		for x in range(mini(a.x,b.x)-radius,maxi(a.x,b.x)+radius):
			floor_cells[Vector2i(x,z)] = true

func generate(court) -> void:
	rng.seed = court.map_seed ^ 0x6a2f
	var length: int = court.stride*5
	var last: int = length*court.SEALS
	for d in range(court.START_DEPTH,last+18):
		var mid: float = court._at(d+0.5).x
		var left := roundi(mid-court._width(d+0.5,-1))
		var right := roundi(mid+court._width(d+0.5,1))
		for x in range(left,right):
			floor_cells[Vector2i(x,-d-1)] = true
	var cache_section := rng.randi_range(0,court.SEALS-1)
	for section in court.SEALS:
		var base: int = section*length
		var gallery: Vector2i = court.galleries[section]
		var side := -gallery.y
		var z := -base-rng.randi_range(26,30)
		var entry := Vector2i(roundi(court._at(-z).x),z)
		var hub := Vector2i(side*rng.randi_range(23,26),z)
		var arm := Vector2i(hub.x,z+(13 if rng.randf()<0.5 else -13))
		var far := Vector2i(hub.x+side*rng.randi_range(15,18),z)
		_room(entry,6,6)
		_link(entry,hub,rng.randi_range(2,3))
		_room(hub,6,5)
		_link(hub,arm)
		_room(arm,rng.randi_range(4,6),4)
		_link(hub,far)
		_room(far,rng.randi_range(5,7),rng.randi_range(4,6))
		# A bent passage or a circuit sometimes extends the outer room.
		if rng.randf()<0.6:
			var corner := Vector2i(far.x,arm.y)
			_link(far,corner)
			_room(corner,5,4)
			if rng.randf()<0.4:
				_link(corner,arm)
				arm = Vector2i(hub.x,2*z-arm.y)
				_link(hub,arm)
				_room(arm,5,4)
			far = corner
		if section==cache_section:
			var secret := far+Vector2i(side*15,0)
			_link(far,secret,1)
			_room(secret,5,4)
			secret_door = _world(far+Vector2i(side*8,0))
			treasure = _world(secret)
		residents.append(_world(arm))
		residents.append(_world(far))
		rooms.append(Vector2i(roundi(court.path[5*(section+1)].x),-base-length))
	elite_home = residents[rng.randi_range(4,9)]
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
	# Match the half-metre lip of the entrance rocks for swept movement.
	court._solid(court.walls,court._at(court.START_DEPTH)+Vector3.UP*2,Vector3(20,6,1))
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
	for i in 18:
		var root := secret_door+Vector3(rng.randf_range(-0.4,0.4),3.7,rng.randf_range(-1,1))
		chunk.vine(root,rng.randf_range(2.2,3.8),Color("7d9138").srgb_to_linear())
	for d in range(0,court.stride*court.SEALS*5,12):
		court._beacon(chunk,d)
	for center in rooms:
		court._lamp(_world(center)+Vector3.UP*3,Color("ace79b"),3.6,9)
	chunk.finish(court,court.surface)
	chest = Node3D.new()
	court.add_child(chest)
	chest.position = treasure
	var mesh := Chest.new(rng)
	mesh.chest(Vector3.ZERO)
	mesh.finish(chest,court.surface)
	court._lamp(treasure+Vector3.UP*2,Color("ffc26b"),4,5)
