extends SceneTree

const Loot = preload("res://scripts/LootTable.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const FixedLoot = preload("res://tests/FixedLoot.gd")

func _initialize() -> void:
	check_slots()
	check_magic_find()
	var table := Loot.new()
	for rank in 3:
		var id := Catalog.random_item(rank)
		assert(Catalog.tier(id)==rank)
		assert(Catalog.ITEMS[id].mods.size()==[1,2,4][rank])
		for key in Catalog.ITEMS[id].mods:
			assert(key in Catalog.RANDOM_AFFIXES)
			assert(not key in Catalog.SKILLS)
		print(Catalog.TIERS[rank], " ", Catalog.ITEMS[id].name, " ", Catalog.ITEMS[id].mods)
	for i in 12:
		var id := table.roll(-1,0,false)
		if id:
			assert(Catalog.tier(id) in range(Catalog.TIERS.size()))
	var leveled := Catalog.random_item_for("Helmet","Cloth",0,7)
	assert(Catalog.ITEMS[leveled].level==7 and not Catalog.can_wear_at_level(leveled,"Mage",6) and Catalog.can_wear_at_level(leveled,"Mage",7))
	for i in 20:
		var legendary := Catalog.random_legendary()
		assert(Catalog.tier(legendary)==4 and Catalog.ITEMS[legendary].mods.size()==5)
		var skill_count := 0
		for key in Catalog.ITEMS[legendary].mods:
			if key in Catalog.SKILLS:
				skill_count += 1
				assert(Catalog.can_wear(legendary,Catalog.SKILLS[key][0]))
		assert(skill_count==1)
	print("PASS: gear slot restrictions, seeded affixes and Magic Find rarity rolls")
	quit()

func check_slots() -> void:
	for index in Catalog.RANDOM_SLOTS.size():
		var slot: String = Catalog.RANDOM_SLOTS[index]
		for rank in [0,1,2,4]:
			var speed := false
			var magic_find := false
			for seed_value in 64:
				var id := "loot_%d_1_%d_0_%d" % [rank,index,seed_value]
				assert(Catalog.ensure_generated(id))
				var mods: Dictionary = Catalog.ITEMS[id].mods
				assert(mods.size()==[1,2,4,0,5][rank])
				speed = speed or mods.has("speed")
				magic_find = magic_find or mods.has("magic_find")
			assert(speed==(slot in ["Shoes","Ring","Charm"]))
			assert(magic_find==(slot in ["Ring","Charm"]))
	for id in Catalog.stock()+Catalog.Legacy.RETIRED.keys()+["test_helmet_plate_4","test_weapon_staff_4"]:
		assert(Catalog.ensure_generated(id))
		var item: Dictionary = Catalog.ITEMS[id]
		assert(not item.mods.has("speed") or item.slot in ["Shoes","Ring","Charm"])
		assert(not item.mods.has("magic_find") or item.slot in ["Ring","Charm"])

func check_magic_find() -> void:
	# A failed drop never rolls rarity, even at 100% Magic Find.
	assert(FixedLoot.new([6]).roll(-1,5,false,1,100)=="")
	var baseline := [0,0,0,0,0]
	for value in range(1,101):
		var item := FixedLoot.new([value]).roll_chest()
		baseline[Catalog.tier(item)] += 1
	assert(baseline==[42,40,15,2,1])
	assert(Catalog.tier(FixedLoot.new([5,100,8,1]).roll(-1,5,false,1,8))==4)
	assert(Catalog.tier(FixedLoot.new([100,9]).roll_chest(1,8))==0)
	assert(Catalog.tier(FixedLoot.new([2,8,100]).roll_chest(1,8))==3)
	var boss := FixedLoot.new([100, 100,9, 100,8,30, 100,9, 100,8,1])
	assert(Catalog.tier(boss.roll(5,5,false,1,8))==4 and boss.rolls.is_empty())
