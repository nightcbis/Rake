extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func run() -> void:
	var scene := load("res://scenes/Main.tscn") as PackedScene
	var classes := ["Mage","Necromancer","Rogue","Warrior","Druid"]
	for id in 5:
		var w = scene.instantiate()
		var court = w.get_node("Court")
		court.map_id = id
		court.map_seed = 57315+id
		root.add_child(w)
		current_scene = w
		var ui = w.get_node("GameUI")
		check(ui.minimap==null,"Map appeared on title screen")
		ui.choose(classes[id])
		await process_frame
		await process_frame
		var map = ui.minimap
		var hero = w.player
		var rect: Rect2 = map.get_global_rect()
		check(rect.position.x>=1040 and rect.position.y<30 and rect.end.x<=1280,"Wrong map position")
		for b in w.find_children("*","Button",true,false):
			if b.is_visible_in_tree():
				check(not rect.intersects(b.get_global_rect()),"Map covers "+b.text)
		var start: Vector3 = hero.position
		var initial: int = map.explored.count(255)
		var start_cell: int = map._cell(start)
		check(initial>0 and map.explored[start_cell]==255,"Spawn missing on map")
		check(map.explored[map._cell(court.exit_position)]==0,"Unvisited exit visible")
		var previous: Vector2 = map.chart.get_shader_parameter("focus")
		Input.action_press("forward")
		for frame in 20:
			await physics_frame
		Input.action_release("forward")
		await process_frame
		check(map.chart.get_shader_parameter("focus").y<previous.y and map.explored.count(255)>initial,"Walking did not scroll and reveal")
		hero.hero_model.rotation.y = -PI/2
		map._track()
		check(is_equal_approx(map.arrow.rotation,PI/2),"East-facing player marker")
		# Stand just inside the gallery and look across the freestanding rock.
		var g: Vector2i = court.galleries[0]
		var pillar: Vector3 = court._at(g.x,g.y*5.9)
		var outer: Vector3 = court._at(g.x,g.y*9.5)
		hero.position = court._at(g.x)
		map._track()
		check(map.terrain[map._cell(pillar)]==0,"Rock marked as floor")
		check(map.terrain[map._cell(outer)]==255 and map.explored[map._cell(outer)]==0,"Saw through rock")
		hero.position = outer
		map._track()
		check(map.explored[map._cell(outer)]==255 and map.explored[start_cell]==255,"Forgot previous areas")
		hero.position = start
		map._track()
		check(map.explored[map._cell(outer)]==255,"Forgot branch on return")
		# A closed seal stops discovery. Opening it should update sight even at rest.
		var gate: Vector3 = court.gates[0].position
		hero.position = gate+Vector3.BACK*2
		var beyond: int = map._cell(gate+Vector3.FORWARD)
		map._track()
		check(map.explored[beyond]==0,"Discovered through closed gate")
		w.cleared = 1
		court.gates[0].queue_free()
		map._track()
		check(map.explored[beyond]==255,"Newly opened gate stayed hidden")
		map.restore(PackedByteArray())
		check(map.explored[start_cell]==0 and map.explored[map._cell(hero.position)]==255,"Legacy save fallback")
		print("Checked ",court.NAMES[id]," • ",classes[id])
		root.remove_child(w)
		w.free()
		await process_frame
	if not failed:
		print("PASS: minimap position, movement, heading, exploration, rocks, gates and legacy saves")
	quit(1 if failed else 0)
