extends SceneTree

const Catalog = preload("res://scripts/ItemCatalog.gd")
const CASES := {"Mage":["M1",20],"Necromancer":["Q",14],"Druid":["R",15],"Warrior":["Q",20],"Rogue":["Q",10]}

func _initialize():
	run.call_deferred()

func cast_skill(active,key: String) -> bool:
	var target: Vector3 = active.hero.position+Vector3.FORWARD*2
	if active.arena.mage:
		return active.cast_spell("Fireball",target)
	if active.arena.necromancer:
		return active.cast(key,target)
	return active.attack(key,target)

func run():
	for tier in Catalog.TIERS.size():
		assert(Catalog.stock().filter(func(id): return Catalog.tier(id)==tier).size()==10)
	for hero in CASES:
		var world = load("res://scenes/Main.tscn").instantiate()
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		ui.choose(hero)
		await physics_frame
		var active = world.active_controller()
		var bag = world.player.bag
		var hud = active.hud
		var key: String = CASES[hero][0]
		var base: int = CASES[hero][1]
		var unit := "Rage" if hero=="Warrior" else "MP"
		world.population.level = 20
		if hero=="Mage":
			active.prepare("Q")
			active.prepare("Q")
		hud._refresh()
		assert(hud.costs[key].text=="%d %s" % [base,unit])
		for item in ["reed_sandals","starfall"]:
			bag.slots[bag.slots.find("")] = item
			ui.panels.toggle_gear(item)
			assert(hud.costs[key].text=="%d %s" % [base-bag.resource_reduction(),unit])
		assert(bag.resource_reduction()==3 and bag.reduced_cost(1)==0)
		ui.panels.toggle_gear("starfall")
		assert(hud.costs[key].text=="%d %s" % [base-1,unit])
		ui.panels.toggle_gear("starfall")
		var cost := base-3
		var price := "%d %s" % [cost,unit]
		hud.toggle("Bag")
		var view = ui.panels.inventory_panel
		view._select(view.equipment.Ring)
		assert(view.values[5].text=="3 "+unit and view.modifiers[5].text.begins_with("-2 "))
		if hero=="Mage" and DisplayServer.get_name()!="headless":
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.resize(960,540)
			img.save_png("user://costs.png")
		hud.toggle("Spells")
		assert(hud.overlay.find_children("*","Label",true,false).any(func(label): return label.text.begins_with(price)))
		hud.close()
		for balance in [cost-1,cost]:
			if hero=="Warrior":
				active.rage = balance
			else:
				ui.mana = balance
			hud._refresh()
			assert(hud.costs[key].text==price and hud.buttons[key].disabled==(balance<cost))
			assert(cast_skill(active,key)==(balance==cost))
			assert((active.rage if hero=="Warrior" else ui.mana)==(0 if balance==cost else balance))
		if hero=="Necromancer":
			active.souls = 100
			assert(cast_skill(active,"T") and active.souls==0)
			hud._refresh()
			assert(hud.costs.Q.text=="Free" and cast_skill(active,"Q") and ui.mana==0)
			assert(active.mana_cost("Q")==0 and active.mana_cost("M1")==0)
		if hero=="Warrior":
			active.ranks[2] = 2
			assert(active.skill_stats("Q").cost==12 and active.skill_stats("M1").cost==0)
		if hero=="Rogue":
			active.ranks[2] = 2
			assert(active.skill_stats("Q").mana==4 and active.skill_stats("M1").mana==0)
		print(hero," ",price)
		world.queue_free()
		await process_frame
	print("PASS: resource costs, gear, HUD, spellbooks and casts")
	quit()
