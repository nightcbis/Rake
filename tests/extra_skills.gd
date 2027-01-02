extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const Save = preload("res://scripts/RunSave.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func cast_skill(a, key: String, aim: Vector3) -> bool:
	return a.cast(key,aim) if a.arena.necromancer else a.attack(key,aim)

func run() -> void:
	for who in ["Warrior","Rogue","Druid","Necromancer"]:
		var world = Main.instantiate()
		world.get_node("Court").map_id = 0
		world.get_node("Court").map_seed = 57315
		root.add_child(world)
		current_scene = world
		var ui = world.get_node("GameUI")
		ui.choose(who)
		var a = world.active_controller()
		var battle = a.battle
		await physics_frame
		await physics_frame
		var start: Vector3 = battle.flat(a.hero.position)
		for unit in battle.enemies:
			unit.body.position = start+Vector3.BACK*20
		var aim := start+Vector3.FORWARD*2
		var first = battle.spawn(aim)
		var second = battle.spawn(aim+Vector3.FORWARD)
		for unit in [first,second]:
			unit.maximum = 1000
			unit.hp = 1000
			unit.delay = 500
		var skills: Array = a.loadout.catalog.keys().slice(6)
		check(skills.size()==5,who+" skill count")
		battle.level = 7
		for key in skills:
			check(not a.loadout.equip(key,"M1") and not cast_skill(a,key,aim),key+" unlocked early")
		battle.level = 20
		if who=="Necromancer":
			check(not a.cast("Pact",aim) and not a.cast("Tap",aim) and ui.mana==80,"Failed cast spent resources")
			battle._make_corpse(aim)
		if who=="Warrior":
			check(not a.attack("Skewer",aim) and a.cooldowns.Skewer==0,"Empty Rage allowed Skewer")
			a.rage = 60
		if who=="Druid":
			check(not a.attack("Howl",aim),"Howl wasted with full resources")
			a.hero.travel_cooldown = 1.0
		world.life = 50
		for key in skills:
			check(a.loadout.equip(key,"M1"),"Could not equip "+key)
			if who=="Warrior" and key!="Rally":
				a.rage = 80
			if who!="Warrior":
				ui.mana = 40
			if key=="Tap":
				a.souls = 40
			var hp: float = first.hp
			var other_hp: float = second.hp
			var life: float = world.life
			var mana: float = ui.mana
			check(cast_skill(a,key,aim),"Failed "+key)
			check(a.cooldowns[key]>0 and not cast_skill(a,key,aim),"Cooldown missing "+key)
			a.hud._refresh()
			check(a.hud.buttons.M1.disabled and a.hud.timers.M1.value<1,key+" hotbar timer")
			var hit: int = int(hp-first.hp)
			match key:
				"Rally": check(a.rage==80 and first.stun==1,"Battle Cry")
				"Skewer": check(hit==23 and second.hp==other_hp-23,"Skewer line")
				"Wind": check(world.life==life+25 and a.rage==55,"Second Wind")
				"Whirl": check(hit==26 and a.rage==56,"Whirlwind")
				"Titan": check(hit==68,"Stunned Titan Blow")
				"Smoke": check(a.invulnerable==2 and first.stun==1,"Smoke Bomb")
				"Ricochet": check(hit==16 and second.hp==other_hp-16,"Ricochet bounces")
				"Venom": check(hit==6 and a.poisons.size()==2,"Venom Flask")
				"Siphon": check(hit==15 and ui.mana==mana+12,"Siphon Blade")
				"Detonate": check(hit==37 and a.poisons.size()==1,"Venom Burst")
				"Briar": check(hit==14 and first.stun>1.7,"Briar Lash")
				"Storm": check(hit==44,"Storm Bolt rooted bonus")
				"Howl": check(a.hero.travel_cooldown==0 and ui.mana==mana+18,"Wild Howl")
				"Sun": check(hit==19 and world.life==life+8,"Sunbeam")
				"Hail":
					check(a.moons.size()==1 and a.moons[0].remaining==4,"Frostfall")
					var data := Save.capture(ui)
					check(data.moons[0].data.id=="Hail","Frostfall snapshot")
					for i in 4:
						a._physics_process(0.5)
					check(first.hp==hp-40 and a.moons.is_empty(),"Frostfall pulses")
				"Cage": check(hit==10 and first.stun==2,"Bone Cage")
				"Archer":
					check(battle.allies.size()==1 and battle.allies[0].ranged and battle.corpses.is_empty(),"Raise Archer")
					battle._make_corpse(aim)
				"Tap": check(a.souls==20 and world.life==life+10 and ui.mana==mana+25,"Soul Tap")
				"Rot": check(hit==40 and first.plague>0,"Grave Rot corpse bonus")
				"Pact": check(hit==50 and battle.allies.is_empty() and world.life==life+15,"Death Pact")
				_: check(false,"Untested ability "+key)
			var carried := Save.capture_hero(ui)
			check(carried.skill_slots.M1==key and carried.cooldowns[key]>0,"Lost cooldown or assignment "+key)
			if who=="Druid":
				a.set_form(true,false)
				check(a.hud.titles.M1.text==a.loadout.catalog[key].title,"Wolf form lost "+key)
				a.set_form(false,false)
		print(who," checked ",skills)
		world.queue_free()
		await process_frame
	if not failed:
		print("PASS: 20 additional skills, effects, interactions, cooldowns and saves")
	quit(1 if failed else 0)
