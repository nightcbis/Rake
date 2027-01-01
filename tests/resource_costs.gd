extends SceneTree

const Save = preload("res://scripts/RunSave.gd")
const WEAPONS := {"Mage":"triune_ember","Necromancer":"threefold_agony","Druid":"moonlight_tax",
	"Rogue":"seven_sisters","Warrior":"cleave_present"}
const CHESTS := {"Mage":"ashen_cathedral","Necromancer":"dead_union","Druid":"bark_to_the_future",
	"Rogue":"smoke_and_mirrors","Warrior":"iron_encore"}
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
	Save.legacy_slot = "user://test-costs-%s.save" % Time.get_ticks_usec()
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
		if hero=="Necromancer":
			active.battle._make_corpse(active.hero.position)
		if hero=="Mage":
			active.prepare("Q")
			active.prepare("Q")
		hud._refresh()
		assert(hud.costs[key].text=="%d %s" % [base,unit])
		bag.slots[2] = CHESTS[hero]
		assert(bag.gems.craft("Blue",{"Blue Particle":2}) and bag.set_gem(false,2,0,"Blue1"))
		assert(bag.resource_reduction()==0)
		ui.panels.toggle_gear(bag.slots[2])
		assert(hud.costs[key].text=="%d %s" % [base-1,unit])
		bag.slots[bag.slots.find("")] = WEAPONS[hero]
		ui.panels.toggle_gear(WEAPONS[hero])
		assert(bag.resource_reduction()==3 and bag.reduced_cost(1)==0)
		ui.panels.toggle_gear(WEAPONS[hero])
		assert(hud.costs[key].text=="%d %s" % [base-1,unit])
		ui.panels.toggle_gear(WEAPONS[hero])
		var cost := base-3
		var price := "%d %s" % [cost,unit]
		hud.toggle("Bag")
		var view = ui.panels.inventory_panel
		assert(view.values[5].text=="3 "+unit)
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
			active.battle._make_corpse(active.hero.position)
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
		Save.delete_run(Save.saved_runs()[hero])
		world.queue_free()
		await process_frame
	print("PASS: resource costs, blue gems, gear, HUD, spellbooks and casts")
	quit()
