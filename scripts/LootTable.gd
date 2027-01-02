extends RefCounted

# Chance of one equipment drop, in whole percentages.
const DROP_CHANCE := {
	"Normal": 5,
	"Elite": 7,
	"Guardian": 10,
	"Boss": 100,
}

# After a successful drop, keep the best of this many independent rolls.
const RARITY_ROLLS := {
	"Normal": 1,
	"Elite": 2,
	"Guardian": 3,
	"Boss": 4,
}

# Percentages per rarity roll. Common gets the remainder.
const RARITY_CHANCE := {
	"Legendary": 1,
	"Unique": 2,
	"Rare": 15,
	"Uncommon": 40,
}

const Catalog = preload("res://scripts/ItemCatalog.gd")
const Gems = preload("res://scripts/Gemcraft.gd")
# Independent of the equipment roll. Each bundle contains one random color.
const PARTICLES := {
	"Normal":{"chance":25,"amount":1}, "Elite":{"chance":50,"amount":2},
	"Guardian":{"chance":75,"amount":3}, "Boss":{"chance":100,"amount":5}
}

func _init() -> void:
	var total := 0
	for category in DROP_CHANCE:
		assert(DROP_CHANCE[category] in range(101), "Drop chances must be between 0 and 100")
		assert(RARITY_ROLLS[category] is int and RARITY_ROLLS[category]>=1, "Each enemy needs at least one rarity roll")
	for rarity in RARITY_CHANCE:
		assert(rarity in Catalog.TIERS and rarity!="Common")
		assert(RARITY_CHANCE[rarity]>=0)
		total += RARITY_CHANCE[rarity]
	assert(total<=100, "Rarity chances cannot exceed 100% in total")

func _percent() -> int:
	return randi_range(1,100)

func _category(seal: int, final_seal: int, elite: bool) -> String:
	if seal>=0:
		return "Boss" if seal==final_seal else "Guardian"
	return "Elite" if elite else "Normal"

func roll_particles(seal: int, final_seal: int, elite: bool) -> Dictionary:
	var drop: Dictionary = PARTICLES[_category(seal,final_seal,elite)]
	if randi_range(1,100)>drop.chance:
		return {}
	return {"color":Gems.COLORS.keys().pick_random(),"amount":drop.amount}

func roll(seal: int, final_seal: int, elite: bool, character_level := 1, magic_find := 0) -> String:
	var category := _category(seal,final_seal,elite)
	if _percent()>DROP_CHANCE[category]:
		return ""
	return _roll_gear(RARITY_ROLLS[category],character_level,magic_find)

func roll_chest(character_level := 1, magic_find := 0) -> String:
	return _roll_gear(RARITY_ROLLS.Normal,character_level,magic_find)

func _roll_gear(rolls: int, character_level: int, magic_find: int) -> String:
	# Each base roll independently gets a chance at one extra roll. Keep the best tier.
	var tier := 0
	for i in rolls:
		tier = maxi(tier,_roll_tier())
		if magic_find>0 and _percent()<=magic_find:
			tier = maxi(tier,_roll_tier())

	var item_level := maxi(1,character_level+randi_range(-2,2))
	if tier<=Catalog.TIERS.find("Rare"):
		return Catalog.random_item(tier,item_level)
	if tier==Catalog.TIERS.find("Legendary"):
		return Catalog.random_legendary(item_level)
	var pool := Catalog.stock().filter(func(id): return Catalog.tier(id)==tier)
	return Catalog.unique_at_level(pool.pick_random(),item_level)

func _roll_tier() -> int:
	var result := _percent()
	for rarity in RARITY_CHANCE:
		result -= RARITY_CHANCE[rarity]
		if result<=0:
			return Catalog.TIERS.find(rarity)
	return Catalog.TIERS.find("Common")
