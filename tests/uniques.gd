extends "res://tests/trade.gd"

const Tooltip = preload("res://scripts/ItemTooltip.gd")

func run() -> void:
	Save.legacy_slot = "user://test-unique-%s.save" % Time.get_ticks_usec()
	var old_bag := Save.Inventory.new()
	old_bag.worn.assign(["tideglass","test_shoes_cloth_4"])
	var old_data := old_bag.snapshot()
	Save.Inventory.restore_moved_slots(old_data,"Mage")
	check(Save.Inventory.valid(old_data) and old_data.worn.has("legacy_tideglass"),"Old accessory displaced equipped boots")
	var counts := {}
	for id in Catalog.stock():
		var item: Dictionary = Catalog.ITEMS[id]
		var who: String = Catalog.SKILLS[item.skill][0]
		counts[who] = counts.get(who,0)+1
		check(item.slot not in ["Ring","Charm"] and Catalog.can_wear(id,who),"Wrong type for "+id)
		check(item.mods.has(item.skill) and item.mods.size()==4 and Catalog.modifier_text(id,who)!="","Invalid Unique "+id)
		var tooltip := Tooltip.new()
		tooltip.gear(id,"",who,false)
		tooltip.free()
		var leveled := Catalog.unique_at_level(id,21)
		var scaled: Dictionary = Catalog.ITEMS[leveled].mods.duplicate()
		check(scaled.keys()==item.mods.keys() and scaled!=item.mods,"Wrong leveled affixes "+id)
		Catalog.ITEMS.erase(leveled)
		check(Catalog.ensure_generated(leveled) and Catalog.ITEMS[leveled].mods==scaled and Catalog.ITEMS[leveled].skill_modifier==item.skill_modifier,"Lost fixed design "+id)
		check(not Catalog.can_wear_at_level(leveled,who,20) and Catalog.can_wear_at_level(leveled,who,21),"Level requirement")
	for i in 40:
		var drop := FixedLoot.new([1,2]).roll(-1,5,false,20)
		check(Catalog.ITEMS[drop].level in range(18,23),"Unscaled Unique drop")
	check(Catalog.ensure_generated("loot_4_1_0") and Catalog.ITEMS.loot_4_1_0.mods.get("Bone Spear")==10,"Legendary base roll changed")
	check(Catalog.ensure_generated("loot_4_20_0") and Catalog.ITEMS.loot_4_20_0.mods.get("Bone Spear")==14,"Legendary skill did not scale")
	for who in Save.CLASSES:
		check(counts.get(who)==4,"Expected four Uniques for "+who)
		await start(who,Court.OUTDOOR)
		var arena = current_scene
		var active = arena.active_controller()
		var battle = arena.population
		battle.level = 20
		arena.life = 50
		var target = battle.spawn(Vector3.FORWARD*2)
		target.maximum = 1000
		target.hp = 1000
		match who:
			"Mage": mage(active,target)
			"Rogue": rogue(active,target)
			"Necromancer": necromancer(active,target)
			"Druid": druid(active,target)
			"Warrior": warrior(active,target)
		var saved := Save.capture(arena.get_node("GameUI"))
		saved.bag.slots[3] = "grave_walk"
		check(not Save._validated_run(saved).is_empty(),"Old gear hid the saved character")
		var stash := Save.read_stash()
		stash.slots[0] = "night_edge"
		check(Stash.valid_slots(stash) and "night_edge" not in Catalog.stock(),"Retired stash item")
		await battle.wait_for_drops()
	await check_union_limits()
	if not failed:
		print("PASS: 20 Unique designs, skill behavior, leveled drops, equipment and save compatibility")
	quit(1 if failed else 0)

func equip(id: String) -> void:
	var bag = current_scene.player.bag
	bag.worn.clear()
	bag.slots[2] = id
	check(bag.toggle(id,-1,2,current_scene.get_node("GameUI").chosen_class,20),"Cannot equip "+id)
	current_scene.active_controller().hud._refresh()

func mage(a, target) -> void:
	var aim: Vector3 = target.body.position
	equip("triune_ember")
	check(a.cast_spell("Fireball",aim) and a.casts.size()==3,"Missing fireballs")
	check(a.casts[1].end.is_equal_approx(aim),"Center shot lost its target")
	for action in a.casts.duplicate():
		a._advance_spell(action,0.8)
	check(target.hp==1000-3*(25+10+14),"Fireball damage")
	equip("ashen_cathedral")
	var before: float = target.hp
	check(a.cast_spell("Stone Wall",aim) and a.casts.size()==4 and target.hp==before-10,"Stone enclosure")
	check(a._blocked(aim,aim+Vector3.RIGHT*5),"Wall collision")
	equip("tideglass")
	var mana: float = a.ui.mana
	check(a.cast_spell("Healing Waters",aim) and a.ui.mana>mana and a.arena.life>80,"Healing ripple")
	equip("winter_contract")
	check(a.cast_spell("Tidal Wave",aim),"Wave cast")
	a._hit(a.casts.back(),target)
	check(target.stun>=1.2,"Wave freeze")

func necromancer(a, target) -> void:
	var aim: Vector3 = target.body.position
	equip("threefold_agony")
	check(is_equal_approx(a.spear_damage()*a.battle.hp_scale,28.0),"Truncated spear bonus")
	check(a.cast("M1",aim) and a.shots.size()==3,"Missing spears")
	a._projectiles(0.13)
	check(is_equal_approx(target.hp,1000-3*4.0),"Actual spear damage")
	equip("dead_union")
	a.battle._make_corpse(aim)
	check(a.cast("Q",aim) and a.battle.allies.size()==1,"Raise Skeleton summon count")
	var ally = a.battle.allies.front()
	check(ally.maximum==40 and ally.raise_bonus==25,"Skeleton stats")
	for i in 5:
		a.battle.summon("Skeleton",aim)
	a.battle._make_corpse(aim)
	check(a.cast("Q",aim) and a.battle.allies.size()==7,"One open army slot")
	equip("forecast_rot")
	check(a.cast("R",aim) and is_equal_approx(a.fields[0].time,6.2),"Storm duration")
	a._poison(0.01)
	a.hero.position = Vector3.RIGHT*4
	a._poison(0.74)
	check(a.fields[0].p.is_equal_approx(a.hero.position) and a.fields[0].trail.size()==2,"Following storm")
	a.hero.position = Vector3.ZERO
	equip("corpse_dividend")
	check(is_equal_approx(a.blast_radius(),5.6),"Blast radius")
	a.battle._make_corpse(aim)
	a.battle._make_corpse(aim+Vector3.RIGHT)
	var before: float = target.hp
	check(a.cast("E",aim) and is_equal_approx(before-target.hp,10.0),"Duplicate explosion")
	a.battle._make_corpse(aim)
	a.battle._make_corpse(aim+Vector3.RIGHT*5)
	check(a.cast("E",aim) and a.battle.corpses.size()==1,"Chained without a kill")
	a.battle._make_corpse(aim)
	a.battle.spawn(aim)
	check(a.cast("E",aim) and a.battle.corpses.size()==1,"Missing kill chain")

func check_union_limits() -> void:
	await start("Necromancer",Court.OUTDOOR)
	var a = current_scene.necromancer
	var ui = current_scene.get_node("GameUI")
	a.battle.level = 20
	check(a.capacity()==4 and a.capacity(true)==8,"Base skeleton limits")
	a.talents.append("Legion")
	check(a.capacity()==6 and a.capacity(true)==12 and a.TRAITS[0][1]=="Increase max skeletons by 2.","Legion skeleton limits")
	a.talents.erase("Legion")
	var id := Catalog.unique_at_level("dead_union",20)
	a.hero.bag.slots[2] = id
	ui.panels.toggle_gear(id,-1,2)
	var aim: Vector3 = a.hero.position+Vector3.RIGHT
	check(a.capacity()==8 and a.capacity(true)==16 and Catalog.modifier_text(id,"Necromancer")=="Increase max skeletons by 4.","Missing Union limits")
	ui.mana = 999
	for i in 8:
		a.battle._make_corpse(aim)
		check(a.cast("Q",aim),"Could not raise the full army")
	var mana: float = ui.mana
	check(a.battle.allies.size()==8 and not a.cast("Q",aim) and not a.cast("Archer",aim) and ui.mana==mana,"Normal army cap")
	a.souls = 100
	check(a.cast("T",aim) and a.capacity()==16,"Union Lich limit")
	for i in 8:
		a.battle._make_corpse(aim)
		check(a.cast("Q",aim),"Could not raise the Lich army")
	check(a.battle.allies.size()==16 and not a.cast("Q",aim),"Lich army cap")
	a.hud._refresh()
	check(a.hud.army_buttons.Skeleton.tooltip_text.contains("16 / 16") and a.hud.costs.Q.text=="Full","Full army HUD")
	a._revert()
	check(a.capacity()==8 and a.battle.allies.size()==8,"Lich expiry did not keep eight skeletons")
	a.talents.append("Legion")
	check(a.capacity()==10 and a.capacity(true)==20,"Legion and Union stacking")
	a.souls = 100
	check(a.cast("T",aim) and a.capacity()==20,"Combined Lich limit")
	for i in 12:
		a.battle._make_corpse(aim)
		check(a.cast("Q",aim),"Could not fill combined Lich army")
	check(a.battle.allies.size()==20,"Combined Lich army cap")
	a._revert()
	check(a.capacity()==10 and a.battle.allies.size()==10,"Combined Lich expiry")
	ui.panels.toggle_gear(id)
	check(a.capacity()==6 and a.battle.allies.size()==6,"Removing Union bonus")

func rogue(a, target) -> void:
	var aim: Vector3 = target.body.position
	equip("last_laugh")
	var burst := 21+12+13 # Base, skill bonus and the helmet's leather-scaled damage.
	check(a.attack("Detonate",aim) and target.hp==1000-burst,"Venom Burst lost base damage")
	var other = a.battle.spawn(aim+Vector3.RIGHT)
	other.hp = 200
	a._poison(other,4)
	a._poison(other,4)
	a.cooldowns.Detonate = 0.0
	check(a.attack("Detonate",aim) and other.hp==200-burst-2*4*4 and a.poisons.is_empty(),"Poison stack damage")
	equip("seven_sisters")
	check(a.attack("Q",aim) and a.shots.size()==7 and a.skill_stats("Q").count==7,"Fan mismatch")
	equip("smoke_and_mirrors")
	var before: float = target.hp
	check(a.attack("Smoke",aim) and target.hp==before-20 and a.invulnerable==3.5,"Smoke impact")
	equip("venomous_circumstance")
	check(a.attack("Venom",aim) and a.poisons.size()>=2,"Venom Flask")
	a.battle.hurt(other,999)
	a._physics_process(0.01)
	check(a.poisons.filter(func(p): return p.target==target).size()==2,"Poison spread")

func druid(a, target) -> void:
	var aim: Vector3 = target.body.position
	equip("moonlight_tax")
	check(a.attack("T",aim+Vector3.RIGHT) and a.moons[0].data.damage==28,"Moonfall bonus")
	a._physics_process(0.26)
	check(a.moons[0].pos.is_equal_approx(aim) and target.hp<1000,"Seeking Moonfall")
	equip("regrowth_machine")
	var mana: float = a.ui.mana
	check(a.attack("E",aim) and a.arena.life==82 and a.ui.mana>mana,"Regrowth")
	equip("fang_and_fortune")
	a.set_form(true)
	check(a.attack("M1",aim) and a.arena.life==87,"Fang healing")
	equip("bark_to_the_future")
	check(a.attack("R",aim) and a.arena.life==107 and a.bark_time>0,"Barkskin healing")

func warrior(a, target) -> void:
	var aim: Vector3 = target.body.position
	a.rage = 80
	equip("iron_encore")
	check(a.attack("M1",aim) and target.hp==984 and a.rage==90,"Double strike")
	equip("cleave_present")
	check(a.attack("Q",Vector3.BACK) and target.hp==937,"Rear cleave")
	equip("second_windfall")
	check(a.attack("Wind",aim) and a.arena.life==87 and a.rage==67,"Second Wind")
	equip("solar_debt")
	check(a.attack("T",aim) and a.strikes.back().hits==4,"Solar pulses")
