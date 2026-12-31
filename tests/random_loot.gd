extends SceneTree

const Loot = preload("res://scripts/LootTable.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")

func _initialize() -> void:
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
	print("PASS: random Common, Uncommon, and Rare affixes")
	quit()
