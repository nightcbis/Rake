extends SceneTree

const Passives = preload("res://scripts/Passives.gd")
const Save = preload("res://scripts/RunSave.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for hero in Passives.CLASSES:
		var graph := Passives.new()
		assert(graph.restore(hero,1,[]))
		assert(graph.nodes.size()==109 and graph.nodes[graph.start].pos==Vector2.ZERO and not graph.take(graph.start,9))
		assert(not graph.take((graph.start+20)%100,10))
		assert(graph.take(graph.start,10) and graph.points(10)==0 and graph.points(11)==1)
		for id in graph.nodes[graph.start].links:
			assert(not graph.take(id,10))
		assert(graph.nodes[graph.start].links==[1,34,67])
		for socket in range(100,109):
			assert(graph.nodes[socket].key=="socket" and not graph.take(socket,109))
		for step in 99:
			var next := range(100).find_custom(graph.available)
			assert(next>=0 and graph.take(next,11+step))
		assert(graph.points(109)==0 and graph.count("pack")==1)
		assert(not graph.restore(hero,109,[graph.start,graph.start]))
		var world = load("res://scenes/Main.tscn").instantiate()
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		ui.choose(hero)
		await process_frame
		var controller = world.active_controller()
		var battle = world.population
		var model = world.player.passives
		controller.hud.toggle("Talents")
		await process_frame
		await process_frame
		var map = controller.hud.overlay.get_child(0)
		assert(map.learn.disabled)
		for i in 9:
			battle._award_xp(battle.xp_per_level)
		map._refresh()
		assert(battle.level==10 and not map.learn.disabled)
		map.learn.pressed.emit()
		assert(model.chosen==[model.start] and map.learn.disabled)
		battle._award_xp(battle.xp_per_level)
		var adjacent: int = model.nodes[model.start].links[0]
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = map.get_global_transform()*map._pos(adjacent)
			event.pressed = pressed
			root.push_input(event,true)
		await process_frame
		assert(map.selected==adjacent)
		map._refresh()
		map.learn.pressed.emit()
		assert(model.chosen.size()==2)
		world.player.gold = 30
		map._refresh()
		if hero=="Mage" and DisplayServer.get_name()!="headless":
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(960,540)
			img.save_png("user://talents.png")
		var data := Save.capture(ui)
		assert(not Save._validated_run(data).is_empty())
		map.refund.pressed.emit()
		assert(world.player.gold==30)
		map.refund.pressed.emit()
		assert(world.player.gold==5 and model.chosen.is_empty())
		Save.restore_hero(ui,data)
		assert(model.chosen.size()==2 and model.points(11)==0)
		model.reset()
		for id in [0,67,68,69,70]:
			assert(model.take(id,14))
		assert(model.count("flask")==2 and model.count("harvest")==1)
		ui.mana = 0
		ui.mana_regen = 0
		ui.recover_resource(2*model.count("harvest"))
		controller.hud.close()
		ui._process(1.0)
		assert((controller.rage if hero=="Warrior" else ui.mana)==3)
		world.queue_free()
		await process_frame
	print("PASS: five classes, connected paths, all 100 nodes, point economy, reset and save restoration")
	quit()
