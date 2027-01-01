extends "res://scripts/Fields.gd"

const VillageMesh = preload("res://scripts/VillageMesh.gd")
const Cartographer = preload("res://assets/models/cartographer-game.glb")
const EDGE := 17
const NORTH := 19
const PLAZA := Vector3(0,0,-1.8)
const CARTOGRAPHER_POSITION := Vector3(2.3,0.012,-0.7)
const RETURN_PORTAL := Vector3(7.5,0,-2.8)
const MARKET := Vector3(5.85,0,1.9)
const STASH := Vector3(-3.72,0,0.2)
const WELL := Vector3(-6.3,0,2.05)
# The salvage table sits on the southwest lawn, away from the central paving.
const WORKBENCH := Vector3(-5.2,0,5.3)
const GEM_STATION := Vector3(4.6,0,5.8)
const TARGETS := {
	"Market": AABB(MARKET-Vector3(1.8,0,1.1),Vector3(3.6,2.7,2.2)),
	"Stash": AABB(STASH-Vector3(0.94,0,0.57),Vector3(1.88,1.36,1.14)),
	"Well": AABB(WELL-Vector3(1.05,0,1.05),Vector3(2.1,2.7,2.1)),
	"Crafting": AABB(WORKBENCH-Vector3(0.8,0,0.6),Vector3(1.6,1.4,1.2)),
	"Gems": AABB(GEM_STATION-Vector3(1.1,0,1.1),Vector3(2.2,2.55,2.2)),
	"Cartographer": AABB(CARTOGRAPHER_POSITION-Vector3(0.65,0,0.65),Vector3(1.3,2.35,1.3))
}

static func in_reach(target: AABB, at: Vector3) -> bool:
	var nearest := at.clamp(target.position,target.end)
	return at.distance_squared_to(nearest) <= 2.25*2.25

func build(area: Node3D) -> void:
	court = area
	rng = court.rng
	court.spawn_points.append(Vector3(0,0,1.5))
	court.exit_position = Vector3(0,0,-5.5)
	_sunlight()
	# Reveal the player behind buildings without erasing nearby shop fittings.
	court.surface.set_shader_parameter("cutaway_scale",0.46)
	var sun := court.get_parent().get_node("Moon") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-35,-32,0)
	sun.light_color = Color("ffddb1")
	var village := VillageMesh.new(rng)
	_square(village)
	_buildings(village)
	_gateway(village)
	village.finish(court, court.surface)
	_cartographer()
	_gardens()

func _cartographer() -> void:
	# Face the plaza from the market side, clear of the main path and shop entrance.
	var npc := Cartographer.instantiate() as Node3D
	npc.name = "Cartographer"
	npc.position = CARTOGRAPHER_POSITION
	npc.rotation_degrees.y = 163
	court.add_child(npc)
	_obstacle(npc.position,Vector3(0.78,1.9,0.78))
	var animator := npc.find_child("AnimationPlayer",true,false) as AnimationPlayer
	animator.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	animator.play("Idle")

func _square(mesh: VillageMesh) -> void:
	var south: int = -court.START_DEPTH
	court._solid(court.walls, Vector3(0,-0.5,(south-NORTH)*0.5), Vector3(EDGE*2+2,1,south+NORTH+2))
	for depth in range(court.START_DEPTH, NORTH+1):
		court.map_banks.append(Vector2(-EDGE, EDGE))
	for x in [-EDGE,EDGE]:
		_rail(mesh, Vector3(x,0,south), Vector3(x,0,-NORTH))
	for z in [-NORTH,south]:
		_rail(mesh, Vector3(-EDGE,0,z), Vector3(EDGE,0,z))
	# Lawn continues beyond the fence. Leave the paving flush with the collision floor.
	var a := Vector3(-54,-0.025,32)
	var b := Vector3(54,-0.025,32)
	var c := Vector3(54,-0.025,-64)
	var d := Vector3(-54,-0.025,-64)
	var lawn := Vector3.ONE*4
	mesh.ground(a,d,c,Color.WHITE,Color.WHITE,Color.WHITE,lawn)
	mesh.ground(a,c,b,Color.WHITE,Color.WHITE,Color.WHITE,lawn)
	for row in range(-23,20):
		for col in range(-18,19):
			var p := Vector3((col+0.5*(row&1))*0.72,0.012,row*0.5)
			if not is_paved(p):
				continue
			var edge := absf(p.x) > 1.6 and p.distance_to(PLAZA) > 4.0
			var stone := Color("a28766" if edge else "b8ab94").srgb_to_linear()
			stone *= rng.randf_range(0.72,1.13)
			mesh.panel(p,Vector3.BACK*0.24,Vector3.RIGHT*0.35,stone)

static func is_paved(p: Vector3) -> bool:
	return p.distance_squared_to(PLAZA) < 4.55*4.55 or absf(p.x) < 2.0 or (absf(p.z+1.5) < 1.1 and absf(p.x) < 9.0)

func _obstacle(p: Vector3, size: Vector3) -> void:
	court._solid(court.walls,p+UP*size.y*0.5,size)
	var footprint := Vector2(size.x,size.z)
	court.map_pillars.append(Rect2(Vector2(p.x,p.z)-footprint*0.5, footprint))

func _buildings(mesh: VillageMesh) -> void:
	var sites := [Vector3(-7.3,0,-5.7),Vector3(7.5,0,-6.45),Vector3(-10,0,-14),
		Vector3(0,0,-14.5),Vector3(10,0,-14),Vector3(-12,0,4.2),Vector3(12,0,4.2)]
	var roofs := ["9a4025","345464","6b493c","3d665b"]
	for i in sites.size():
		var p: Vector3 = sites[i]
		var roof := Color(roofs[i%roofs.size()]).srgb_to_linear()
		mesh.cottage(p,roof,mesh.LIME*rng.randf_range(0.75,1.0))
		_obstacle(p,Vector3(5.1,4.6,4.56))
		court._lamp(p+Vector3(-0.83,1.85,2.88),Color("ffb55e"),2.6,3.6)
	mesh.crate(Vector3(-3.92,0,-3.36))
	_obstacle(Vector3(-3.92,0,-3.36), Vector3(0.9,0.93,0.9))
	mesh.well(WELL)
	_obstacle(WELL,Vector3(2.1,2.7,2.1))
	mesh.chest(STASH)
	_obstacle(STASH,TARGETS.Stash.size)
	mesh.workbench(WORKBENCH)
	_obstacle(WORKBENCH,TARGETS.Crafting.size)
	mesh.gem_station(GEM_STATION)
	_obstacle(GEM_STATION,Vector3(2.1,1.0,2.1))
	mesh.stall(MARKET)
	mesh.crate(MARKET+Vector3(2.13,0,0.47))
	_obstacle(MARKET+Vector3(2.13,0,0.47), Vector3(0.9,0.93,0.9))
	_obstacle(MARKET,Vector3(3.4,2.5,1.65))

func _gateway(mesh: VillageMesh) -> void:
	var arch: Vector3 = court.exit_position+Vector3.FORWARD*0.63
	for side in [-1,1]:
		_obstacle(arch+Vector3(side*3.2,0,0),Vector3(1.4,4,1.5))
		var post := Vector3(side*2.94,0,-2.36)
		mesh.beam(post,post+UP*1.95,0.135,0.105,mesh.DARK)
		mesh.lantern(post+UP*2)
		_obstacle(post,Vector3(0.35,2.5,0.35))
		court.lanterns.append(court._lamp(post+UP*2.18,Color("ffb565"),4.5,4.8))

func _gardens() -> void:
	_templates()
	var trees: Array[Vector3] = []
	for side in [-1,1]:
		# Keep the approach to the market visible under the tree canopy.
		var south_tree := Vector3(11.6,0,7.6) if side==1 else Vector3(8.7,0,6.6)
		# Keep the northeast cottage entrance and its return portal in view.
		var east_tree := Vector3(14.5 if side==1 else 9.8,0,-0.65)
		for p in [Vector3(13.5,0,-6),Vector3(5.5,0,-11),south_tree,east_tree]:
			p.x *= side
			trees.append(p)
			_obstacle(p,Vector3(0.85,3,0.85))
		for z in range(-27,18,4):
			trees.append(Vector3(side*rng.randf_range(20,23),0,z))
	for x in range(-17,18,4):
		trees.append(Vector3(x,0,rng.randf_range(-26,-21)))
	for i in oaks.size():
		var sites: Array[Vector3] = []
		for j in range(i,trees.size(),oaks.size()):
			sites.append(trees[j])
		_batch(oaks[i],sites,0.82,1.21)
	var tufts: Array[Vector3] = []
	var blooms: Array[Vector3] = []
	for i in 3400:
		var p := Vector3(rng.randf_range(-22,22),0,rng.randf_range(-24,14))
		if is_paved(p):
			continue
		if rng.randf() < 0.14:
			blooms.append(p)
		else:
			tufts.append(p)
	_batch(grass,tufts,0.55,1.12)
	_batch(flowers,blooms,0.75,1.14,BLOOMS)
