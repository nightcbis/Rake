extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Court = preload("res://scripts/Court.gd")
const Save = preload("res://scripts/RunSave.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func verify_plan(court) -> void:
	var plan = court.dungeon
	var visited := {Vector2i.ZERO:true}
	var todo := [Vector2i.ZERO]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for dir: Vector2i in plan.DIRECTIONS:
			var next := at+dir
			if not visited.has(next) and plan.floor_cells.has(next):
				visited[next] = true
				todo.append(next)
	check(visited.size()==plan.floor_cells.size(),"Disconnected cave, seed %d" % court.map_seed)
	for room in plan.rooms:
		check(visited.has(room) and court.walkable(plan._world(room)),"Blocked room "+str(room))
	for site in court.patrol_sites:
		check(court.walkable(site),"Invalid patrol site "+str(site))
	check(court.gates.is_empty(),"A dungeon generated a gate")
	check(plan.rooms.size() in range(25,46) and plan.dead_ends.size() in range(4,9),"Invalid room counts")
	check(plan.elites.size() in range(2,6) and plan.treasures.size() in range(2,5) and plan.secrets.size() in range(1,4),"Invalid reward counts")

func run() -> void:
	var layouts := {}
	for number in [1,97,1452,7023,92771,57315]:
		var world = Main.instantiate()
		var court = world.get_node("Court")
		court.map_id = 0
		court.map_seed = number
		root.add_child(world)
		current_scene = world
		verify_plan(court)
		await physics_frame
		for link: Vector4i in court.dungeon.passages:
			var start := Vector3(link.x,0.05,link.y)
			var finish := Vector3(link.z,0.05,link.w)
			check(not world.player.test_move(Transform3D(Basis.IDENTITY,start),finish-start),"Blocked passage "+str(link))
			var side := start.direction_to(finish).cross(Vector3.UP)
			for offset in [-2.25,2.25]:
				check(not world.player.test_move(Transform3D(Basis.IDENTITY,start+side*offset),finish-start),"Narrow passage "+str(link))
		layouts[hash(court.dungeon.rooms)] = true
		if number!=57315:
			root.remove_child(world)
			world.free()
	check(layouts.size()==6,"Repeated layouts")
	var ui = current_scene.get_node("GameUI")
	ui.choose("Mage")
	await physics_frame
	var plan = current_scene.get_node("Court").dungeon
	var battle = current_scene.population
	var elite = battle.enemies.filter(func(e): return e.home==plan.elites[0]).front()
	var maximum: int = elite.maximum
	elite.hp -= 1
	var location: Vector3 = plan.treasures[0]
	var floor_hash := hash(plan.floor_cells)
	check(ui.minimap.explored[ui.minimap._cell(location)]==0,"Treasure visible at spawn")
	current_scene.player.position = location
	battle.advance(0.01)
	check(not plan.chests[0].visible and battle.gold_drops.size()==1 and battle.gear_drops.size()==2,"Chest did not open")
	var data := Save.capture(ui)
	check(not Save._validated_run(data).is_empty(),"Reward invalidated save")
	set_meta("rake_resume",data)
	reload_current_scene()
	await scene_changed
	plan = current_scene.get_node("Court").dungeon
	battle = current_scene.population
	elite = battle.enemies.filter(func(e): return e.home==plan.elites[0]).front()
	check(plan.treasures[0]==location and hash(plan.floor_cells)==floor_hash,"Layout changed on resume")
	check(elite.maximum==maximum and elite.hp==maximum-1,"Elite reset")
	check(not plan.chests[0].visible and battle.gold_drops.size()==1 and battle.gear_drops.size()==2,"Chest reset")
	for frame in 60:
		await physics_frame
	check(current_scene.player.gold==8 and battle.gold_drops.is_empty(),"Treasure lost or duplicated")
	if not failed:
		print("PASS: six connected layouts, open routes, patrol sites, hidden cache, elite and reload")
	quit(1 if failed else 0)

