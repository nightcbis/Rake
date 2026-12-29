extends "res://scripts/VillageMesh.gd"

const ROOMS := ["Gatehouse","Royal Armory","Winter Chapel","Feasting Hall","Sunken Garden",
	"Grand Library","Crystal Observatory","Hall of Tombs","Crown Treasury","Throne Room"]
const HUES := ["b42b32","437590","55bcef","be5926","4f8944","8c3649","8348cc","29877e","dd9a30","9f1236"]
const LIGHTS := ["ffb35a","b7d6ff","71caff","ff9e44","beff92","ffd599","bf89ff","63ffe1","ffcb58","ff9f61"]
const GOLD := Color(0.82,0.44,0.095)
const IRON := Color(0.09,0.11,0.15)
const PALE := Color(0.61,0.61,0.56)
const TILE := Color(0.18,0.19,0.23)
var court
var hue: Color
var light: Color
var room: int

# Adjacent rooms share a wall. Only linked neighbours have a doorway.
#                          Throne
#                            |
# Observatory — Tombs — Treasury
#                 |
# Garden      — Feast — Library
#                          |
# Chapel      — Entry — Armory
const CELLS := [
	Vector2i(0,0),Vector2i(1,0),Vector2i(-1,0),Vector2i(0,-1),Vector2i(-1,-1),
	Vector2i(1,-1),Vector2i(-1,-2),Vector2i(0,-2),Vector2i(1,-2),Vector2i(1,-3)
]
const LINKS := [[0,2],[0,1],[1,5],[5,3],[3,4],[3,7],[7,6],[7,8],[8,9]]
const GUARDS := [1,3,7,8,9]
const STAGE := [0,0,0,1,1,1,2,2,3,4]
const HALF := 12
const ORIGIN := Vector3(0,0,-6)
var center: Vector3

static func position_of(i: int) -> Vector3:
	return ORIGIN+Vector3(CELLS[i].x,0,CELLS[i].y)*HALF*2

static func room_at(p: Vector3) -> int:
	var local := (p-ORIGIN)/(HALF*2)
	var index := CELLS.find(Vector2i(roundi(local.x),roundi(local.z)))
	return 9 if index<0 else index

static func gate_direction(i: int) -> Vector3:
	return Vector3.RIGHT if i==2 else Vector3.FORWARD

func _layout() -> void:
	court.spawn_points.assign([Vector3.ZERO,ORIGIN+Vector3.FORWARD*0.6])
	court.path.append(Vector3.ZERO)
	# Five legs per guardian, including the turns through the shared doors.
	for i in GUARDS.size():
		var p := position_of(GUARDS[i])
		var dir := gate_direction(i)
		var last: Vector3 = court.path.back()
		var turn := Vector3(last.x,0,p.z)
		if turn==last or turn==p:
			turn = last.lerp(p,0.5)
		court.path.append(last.lerp(turn,0.5))
		court.path.append(turn)
		court.path.append(turn.lerp(p,0.5))
		court.path.append(p)
		court.path.append(p+dir*(HALF-7.5))
	court.exit_position = court.path.back()+Vector3.FORWARD*12
	for i in [2,4,6,8,9]:
		var p := position_of(i)
		for offset in [Vector3(-7,0,0),Vector3(0,0,7),Vector3(7,0,0)]:
			court.patrol_sites.append(p+offset)

func build(area) -> void:
	court = area
	_layout()
	for i in ROOMS.size():
		room = i
		center = position_of(i)
		hue = Color(HUES[i]).srgb_to_linear()
		light = Color(LIGHTS[i])
		_slab(center,HALF,HALF)
		_floor(-HALF,HALF,HALF)
		for dir: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var other := CELLS.find(CELLS[i]+dir)
			if other>=0 and other<i:
				continue
			var door := [i,other] in LINKS or [other,i] in LINKS
			var final_exit := i==9 and dir==Vector2i.UP
			_partition(dir,door or final_exit)
		for side in [-1,1]:
			for z in [-6,6]:
				var at := Vector3(side*5.2,0,z)
				_furnish(at,side)
				court._lamp(center+at+UP*3.3,light,4.2,9)
			for z in [-8,8]:
				_standard(Vector3(side*10.4,0,z))
		if i==9:
			_slab(center+Vector3.FORWARD*16,3,4)
			_floor(12,20,3)
			for side in [-1,1]:
				_wall(Vector3(side*3.5,0,-16),8,true)
			_wall(Vector3(0,0,-20),6,false)
		finish(court,court.surface)
		var mesh := court.get_child(-1) as MeshInstance3D
		mesh.name = ROOMS[i]
		mesh.position = center
		vertices.clear()
		colors.clear()
		normals.clear()
		masks.clear()

func _slab(p: Vector3, x: int, z: int) -> void:
	court._solid(court.walls,p-UP*0.5,Vector3(x*2,1,z*2))
	court.castle_floor.append(Rect2(p.x-x,p.z-z,x*2,z*2))

func _partition(dir: Vector2i, door: bool) -> void:
	var along_z := dir.x!=0
	var axis := Vector3.BACK if along_z else Vector3.RIGHT
	var mid := Vector3(dir.x,0,dir.y)*HALF
	if not door:
		_wall(mid,HALF*2,along_z)
		return
	var turn := Basis(UP,PI/2 if along_z else 0.0)
	for side in [-1,1]:
		_wall(mid+axis*side*7.5,9,along_z)
		var post: Vector3 = mid+axis*side*3.28
		box(post+UP*2.15,Vector3(0.64,4.3,1.35),PALE*0.75,turn)
		for h in [0.26,3.98]:
			box(post+UP*h,Vector3(0.84,0.32,1.5),GOLD,turn)
		for face in [-1,1]:
			lantern(post+UP*1.65+turn.z*face*0.94)
	box(mid+UP*4.44,Vector3(7.5,0.52,1.26),PALE*0.76,turn)
	box(mid+UP*4.76,Vector3(7.8,0.13,1.4),GOLD,turn)
	court._lamp(center+mid+UP*2.6,Color("ffbb65"),5,8)

func _block(p: Vector3, size: Vector3) -> void:
	court._solid(court.walls,center+p+UP*size.y*0.5,size)
	var footprint := Vector2(size.x,size.z)
	court.map_pillars.append(Rect2(Vector2(center.x+p.x,center.z+p.z)-footprint*0.5,footprint))

func _wall(p: Vector3, length: int, along_z: bool) -> void:
	var turn := Basis(UP,PI/2 if along_z else 0.0)
	var span := Vector3(1,6,length) if along_z else Vector3(length,6,1)
	_block(p,span)
	box(p+UP*2.45,Vector3(length,5,0.92),IRON,turn)
	for row in 7:
		var x := 0.0
		while x<length:
			var width := minf(0.85 if x==0 and row%2 else 1.7,length-x)
			var brick := p+turn.x*(x+width*0.5-length*0.5)+UP*(0.35+row*0.7)
			box(brick,Vector3(width-0.027,0.67,1),TILE.lerp(hue,0.09)*rng.randf_range(0.78,1.3),turn)
			x += width
	for h in [0.21,3.8,5.0]:
		box(p+UP*h,Vector3(length,0.23,1.18),PALE*0.65,turn)

func _floor(near: int, far: int, width: int) -> void:
	panel(Vector3(0,-0.025,-(near+far)*0.5),Vector3.RIGHT*width,Vector3.BACK*(far-near)*0.5,IRON*0.45)
	for d in range(near,far):
		for x in range(-width,width):
			var tile_at := Vector3(x+0.5,0,-d-0.5)
			var col := TILE.lerp(hue,0.12)*rng.randf_range(0.84,1.13)
			if room in [2,3,8,9] and (x+d)%2==0:
				col = PALE*0.68
			if room==4:
				col = Color(0.12,0.21,0.13)*rng.randf_range(0.6,1.3)
			if room==7:
				col *= 0.52
			panel(tile_at,Vector3.RIGHT*0.485,Vector3.BACK*0.485,col)
	if width==HALF:
		for link in LINKS:
			if room in link:
				var other: int = link[1] if room==link[0] else link[0]
				_runner(center.direction_to(position_of(other)),HALF)
		if room in [0,9]:
			_runner(Vector3.BACK if room==0 else Vector3.FORWARD,HALF)
		var tile := Vector3.UP*0.025
		panel(tile,Vector3.RIGHT*1.72,Vector3.BACK*1.72,hue*0.75)
		var diamond := Vector3(0.82,0,0.82)
		panel(tile+UP*0.004,diamond,diamond.rotated(UP,PI/2),GOLD)
		panel(tile+UP*0.008,diamond*0.86,diamond.rotated(UP,PI/2)*0.86,hue)
	else:
		_runner(Vector3.FORWARD,far,near)
	if room in [6,8]:
		for d in range(near+5,far-2,8):
			var mid := Vector3(0,0.025,-d)
			for radius in [1.65,2.1,2.2]:
				for j in 32:
					var v := Vector3.RIGHT.rotated(UP,j*TAU/32)
					beam(mid+v*radius,mid+v.rotated(UP,TAU/32)*radius,0.035,0.035,GOLD,4)
			for j in 8:
				var v := Vector3.RIGHT.rotated(UP,j*TAU/8)
				panel(mid+v*0.78,v*0.76,v.rotated(UP,PI/2)*0.07,hue,1.4)

func _runner(dir: Vector3, end: int, start := 1.72) -> void:
	var across := dir.cross(UP)
	var mid := dir*((start+end)*0.5)+UP*0.022
	var run := dir*((end-start)*0.5)
	panel(mid,across*1.72,run,hue*0.75)
	for x in [-1.6,-1.47,1.47,1.6]:
		panel(mid+across*x+UP*0.004,across*0.028,run,GOLD)
	for d in range(ceili(start)+1,end,4):
		var at := dir*d+UP*0.03
		var axis := Vector3(0.35,0,0.35)
		panel(at,axis,axis.rotated(UP,PI/2),GOLD)
		panel(at+UP*0.004,axis*0.74,axis.rotated(UP,PI/2)*0.74,hue)

func _column(p: Vector3, height: float) -> void:
	_block(p,Vector3(1.46,5,1.46))
	beam(p,p+UP*height,0.65,0.52,PALE,10)
	for h in [0.18,0.46,height-0.32,height]:
		box(p+UP*h,Vector3(1.52,0.24,1.52),PALE*0.72)
	for h in [0.66,height-0.54]:
		beam(p+UP*h,p+UP*(h+0.13),0.7,0.7,GOLD,10)

func _standard(p: Vector3) -> void:
	box(p+UP*2.4,Vector3(0.1,4.8,0.1),GOLD)
	var at := p+UP*3.1
	box(at+UP*1.21,Vector3(1.8,0.1,0.1),GOLD)
	panel(at,Vector3.RIGHT*0.77,UP*1.2,hue)
	tri(at+Vector3(-0.77,-1.2,0),at+Vector3(0.77,-1.2,0),at-UP*1.9,hue,TIMBER)
	panel(at+Vector3.BACK*0.02,Vector3(0.3,0.35,0),Vector3(-0.3,0.35,0),GOLD)

func _furnish(p: Vector3, side: int) -> void:
	var inward := Vector3.LEFT*side
	var fire := light.srgb_to_linear()
	match room:
		0: # Iron-bound gatehouse
			_column(p,4.3)
			lantern(p+inward*0.91+UP*1.8)
			for i in 3:
				crate(p-inward*(2+i%2)+UP*floori(i/2.0))
		1: # Weapon stands with crossed steel and a round shield
			_block(p,Vector3(1.8,2,1))
			box(p+UP*0.62,Vector3(1.75,1.24,0.65),WOOD)
			for sign_x in [-1,1]:
				var v := Vector3(sign_x*0.53,1,0)
				var h := p+UP*1.28+Vector3.BACK*0.36
				beam(h-v,h+v*1.37,0.105,0.045,PALE,4)
				var crossbar := Vector3(0.31,-sign_x*0.16,0)
				beam(h-v*0.52-crossbar,h-v*0.52+crossbar,0.065,0.065,GOLD)
			beam(p+UP*1.16,p+Vector3(0,1.16,0.57),0.75,0.75,IRON,12)
			beam(p+Vector3(0,1.16,0.57),p+Vector3(0,1.16,0.63),0.63,0.63,hue,12)
			formation(p+Vector3(0,1.1,0.66),Vector3(0.23,0.26,0.19),GOLD)
		2: # Luminous chapel lancets and pews
			_block(p,Vector3(2.4,1.1,1))
			box(p+UP*0.48,Vector3(2.4,0.8,0.86),WOOD)
			box(p+Vector3(0,0.92,0.39),Vector3(2.4,0.96,0.12),DARK)
			var at := p-inward*2.4
			_block(at,Vector3(2,5,0.6))
			box(at+UP*2.35,Vector3(2,4.7,0.45),IRON)
			for j in range(-2,3):
				var h := 1.85-absf(j)*0.28
				panel(at+Vector3(j*0.35,0.62+h,0.25),Vector3.RIGHT*0.15,UP*h,fire if j%2 else Color("5063df").srgb_to_linear(),1.7)
			box(at+Vector3(0,2.32,0.3),Vector3(1.85,0.09,0.08),GOLD)
		3: # Banquet tables
			_block(p,Vector3(1.9,1.2,4.6))
			box(p+UP,Vector3(1.9,0.18,4.6),WOOD)
			for z in [-1.7,1.7]:
				box(p+Vector3(0,0.48,z),Vector3(1.46,0.96,0.26),DARK)
			for z in [-1.5,0,1.5]:
				var at := p+Vector3(0,1.1,z)
				beam(at,at+UP*0.08,0.38,0.43,PALE,12)
				formation(at+UP*0.08,Vector3(0.31,0.25,0.29),Color("ae4221").srgb_to_linear())
				lantern(at-inward*0.62)
		4: # Planted cloister
			_block(p,Vector3(2.25,3,2.25))
			box(p+UP*0.25,Vector3(2.25,0.5,2.25),PALE)
			oak(p+UP*0.4,0.8,Color(0.09,0.34,0.08))
			for j in 10:
				var v := Vector3.RIGHT.rotated(UP,j*TAU/10)
				fern(p+UP*0.5+v,0.73,Color(0.22,0.5,0.08))
				formation(p+UP*0.84+v,Vector3(0.15,0.21,0.16),Color(1,0.41,0.12))
		5: # Book stacks
			_block(p,Vector3(1,4,4))
			box(p+UP*1.9,Vector3(0.85,3.8,4),DARK)
			for row in 5:
				var at := p+UP*(0.15+row*0.72)
				box(at,Vector3(1.1,0.11,4.12),WOOD)
				for j in 18:
					var binding := at+inward*0.42+Vector3(0,0.33,j*0.21-1.8)
					var tint := Color.from_hsv(rng.randf(),0.74,0.6).srgb_to_linear()
					box(binding,Vector3(0.35,rng.randf_range(0.42,0.62),0.19),tint)
					box(binding+inward*0.18+UP*0.1,Vector3(0.02,0.04,0.19),GOLD)
		6: # Armillary spheres
			_block(p,Vector3(1.8,3,1.8))
			beam(p,p+UP*1.1,0.94,0.55,IRON,8)
			var center := p+UP*2.4
			formation(center-UP*0.64,Vector3(0.48,1.42,0.48),fire,2,Vector3.ZERO,2.4)
			for tilt in [0.35,1.22,2.1]:
				var axis := Vector3.UP.rotated(Vector3.RIGHT,tilt)
				for j in 24:
					var v := Vector3.RIGHT.rotated(axis,j*TAU/24)
					beam(center+v*1.3,center+v.rotated(axis,TAU/24)*1.3,0.048,0.048,GOLD,5)
		7: # Sealed sarcophagi
			_block(p,Vector3(1.9,1.6,3.4))
			box(p+UP*0.64,Vector3(1.65,1.28,3.2),TILE)
			box(p+UP*1.36,Vector3(1.9,0.22,3.4),PALE*0.62)
			panel(p+UP*1.48,Vector3.RIGHT*0.1,Vector3.BACK*1.17,fire,1.4)
			panel(p+Vector3(0,1.49,-0.53),Vector3.RIGHT*0.51,Vector3.BACK*0.1,fire,1.4)
			lantern(p+Vector3(0,1.5,1.28))
		8: # Coin vault
			_block(p,Vector3(2.3,1.4,2.5))
			chest(p)
			for j in 18:
				var coin := p+Vector3(rng.randf_range(-1,1),0,rng.randf_range(0.6,1.3))
				beam(coin,coin+UP*rng.randf_range(0.1,0.62),0.17,0.17,GOLD*rng.randf_range(0.83,1.2),10)
		9: # Paired seats of the old court
			if p.z > 0:
				_column(p,5)
				_standard(p+Vector3.BACK*0.86)
				return
			_block(p,Vector3(3.2,4,3.2))
			for j in 3:
				box(p+UP*(0.11+j*0.22),Vector3(3.2-j*0.44,0.22,3.2-j*0.44),PALE)
			box(p+UP*1.2,Vector3(1.94,1.17,1.7),hue)
			box(p+Vector3(0,2.54,-0.76),Vector3(2,3.7,0.32),hue)
			for j in range(-3,4):
				var foot := p+Vector3(j*0.32,0.69,-0.94)
				beam(foot,foot+UP*(4.8-absf(j)*0.36),0.16,0.12,GOLD,6)
			for x in [-1,1]:
				box(p+Vector3(x,1.59,0),Vector3(0.22,1.84,1.92),GOLD)
