extends RefCounted

# IDs are permanent save keys. Loot uses all tiers, the market only the first two.
const TIERS := ["Common","Uncommon","Rare","Unique","Legendary"]
const COLORS := ["c1cbd2","75bfff","ffe45c","d09bff","ff9845"]
const PRICES := [2,5,10,20,35]
const STARTERS := []
const SHAPES := {"Weapon":"sword","Armor":"vest","Legs":"leggings","Shoes":"boots","Helmet":"helm","Ring":"ring","Charm":"charm"}
const SKILLS := {
	"Fireball":["Mage","damage"], "Healing Waters":["Mage","heal"],
	"Bone Spear":["Necromancer","damage"], "Blood Drain":["Necromancer","heal"],
	"Quick Slash":["Rogue","damage"], "Fan of Knives":["Rogue","damage"],
	"Cleave":["Warrior","damage"], "Sword Strike":["Warrior","gain"],
	"Thorn Dart":["Druid","damage"], "Fang":["Druid","damage"], "Regrowth":["Druid","heal"]
}
const STANDARD_ITEMS := {
	# Unique
	"night_edge":{"name":"Night’s Edge","slot":"Weapon","mods":{"damage":7,"recovery":1,"Quick Slash":5,"Fan of Knives":6}},
	"rootguard":{"name":"Rootguard Mantle","slot":"Armor","mods":{"armor":17,"health":22,"recovery":1,"Regrowth":9}},
	"grave_walk":{"name":"Gravewalker Guards","slot":"Legs","mods":{"armor":10,"health":16,"Bone Spear":10,"Blood Drain":3}},
	"cinder_steps":{"name":"Cinder Steps","slot":"Shoes","mods":{"speed":1,"armor":5,"damage":2,"Fireball":7}},
	"lion_crest":{"name":"Lioncrest","slot":"Helmet","mods":{"armor":9,"health":18,"Cleave":7,"Sword Strike":6}},
	"fox_ring":{"name":"Foxfire Ring","slot":"Ring","mods":{"damage":4,"health":12,"recovery":1,"Fang":6}},
	"moonwell":{"name":"Moonwell Pendant","slot":"Charm","mods":{"health":22,"armor":5,"Fireball":6,"Healing Waters":10}},
	"wind_steps":{"name":"Windrunner Boots","slot":"Shoes","mods":{"speed":1,"health":16,"recovery":1,"Quick Slash":4}},
	"thorn_circlet":{"name":"Thorn Circlet","slot":"Helmet","mods":{"armor":8,"recovery":2,"Fang":7,"Thorn Dart":7}},
	"gilded_legs":{"name":"Gilded Legguards","slot":"Legs","mods":{"armor":11,"health":18,"damage":2,"speed":1}},

	# Legendary
	"sunbreaker":{"name":"Sunbreaker","slot":"Weapon","mods":{"damage":8,"health":20,"recovery":2,"Cleave":10,"Sword Strike":8}},
	"deathless":{"name":"Deathless Raiment","slot":"Armor","mods":{"armor":20,"health":30,"recovery":2,"Bone Spear":10,"Blood Drain":5}},
	"shadowstep":{"name":"Shadowstep Greaves","slot":"Legs","mods":{"armor":12,"speed":1,"damage":3,"Quick Slash":6,"Fan of Knives":8}},
	"wild_hunt":{"name":"The Wild Hunt","slot":"Shoes","mods":{"speed":2,"armor":6,"health":18,"Fang":8,"Regrowth":12}},
	"twin_suns":{"name":"Crown of Twin Suns","slot":"Helmet","mods":{"armor":10,"health":22,"damage":3,"Fireball":10,"Healing Waters":12}},
	"wyrm_band":{"name":"Wyrmheart Band","slot":"Ring","mods":{"damage":4,"armor":5,"health":20,"recovery":2,"Cleave":8}},
	"green_moon":{"name":"Green Moon","slot":"Charm","mods":{"health":28,"recovery":2,"Thorn Dart":9,"Fang":8,"Regrowth":10}},
	"last_breath":{"name":"Last Breath","slot":"Charm","mods":{"health":25,"armor":6,"damage":3,"Bone Spear":10,"Blood Drain":4}},
	"starfall":{"name":"Starfall Signet","slot":"Ring","mods":{"damage":4,"health":18,"recovery":2,"Quick Slash":5,"Fan of Knives":8,"resource_reduction":2}},
	"dawnstar":{"name":"Dawnstar Scepter","slot":"Weapon","art":"wand","mods":{"damage":8,"health":18,"recovery":2,"Fireball":12,"Healing Waters":15}}
}

# Spawn-only items need stable IDs even after a restart. Keep them out of the
# normal loot and market pools, and prefer standard items for each combination.
const MATERIALS := ["Plate","Chain","Leather","Cloth"]
const SPAWN_TYPES := {
	"Helmet":MATERIALS, "Armor":MATERIALS, "Legs":MATERIALS, "Shoes":MATERIALS,
	"Weapon":["Sword","Knife","Scythe","Staff"], "Ring":["Accessory"], "Charm":["Accessory"]
}
const SLOT_LABELS := {"Armor":"Chest","Shoes":"Boots"}
static var ITEMS: Dictionary = STANDARD_ITEMS.duplicate()

const RANDOM_SLOTS := ["Helmet", "Armor", "Legs", "Shoes", "Weapon", "Ring", "Charm"]
const RANDOM_MATERIALS := {
	"Helmet": ["Plate", "Chain", "Leather", "Cloth"],
	"Armor": ["Plate", "Chain", "Leather", "Cloth"],
	"Legs": ["Plate", "Chain", "Leather", "Cloth"],
	"Shoes": ["Plate", "Chain", "Leather", "Cloth"],
	"Weapon": ["Sword", "Knife", "Scythe", "Staff"],
	"Ring": ["Accessory"], "Charm": ["Accessory"]
}
const RANDOM_NAMES := ["Ashen", "Dawn", "Iron", "Moon", "Raven", "Runed", "Storm", "Thorn", "Warden", "Whisper"]
const RANDOM_WEAPON_NAMES := ["Blade", "Crescent", "Edge", "Hammer", "Scepter", "Scythe", "Staff"]
const RANDOM_AFFIXES := ["damage", "health", "armor", "recovery", "speed", "resource_reduction"]

static func _static_init() -> void:
	for slot in SPAWN_TYPES:
		for kind in SPAWN_TYPES[slot]:
			if kind=="Accessory":
				continue
			for rank in TIERS.size():
				var id := _test_id(slot,kind,rank)
				var title: String = kind if slot=="Weapon" else kind+" "+SLOT_LABELS.get(slot,slot)
				var mods := {"damage":5+rank} if slot=="Weapon" else {"armor":(12 if slot=="Armor" else 4)+rank*2}
				if rank>=1:
					mods.health = 8+rank*4
				if rank>=2:
					mods.recovery = rank-1
				if rank>=3:
					mods.resource_reduction = 1
				if rank>=4:
					mods.speed = 1
				ITEMS[id] = {"name":TIERS[rank]+" "+title,"slot":slot,"type":kind,"tier":rank,"mods":mods}
	# Generated loot is registered here as a stable save key.

static func random_item(rank: int, item_level := 1) -> String:
	var seed := randi()
	var id := "loot_%d_%d_%d" % [rank, item_level, seed]
	return _build_random_item(id, rank, seed, "", "", item_level)

static func random_legendary(item_level := 1) -> String:
	var seed := randi()
	var id := "loot_4_%d_%d" % [item_level, seed]
	return _build_random_item(id,4,seed, "", "", item_level)

static func random_item_for(slot: String, kind: String, rank: int) -> String:
	var seed := randi()
	var id := "loot_%d_1_%d_%d_%d" % [rank, RANDOM_SLOTS.find(slot), RANDOM_MATERIALS[slot].find(kind), seed]
	return _build_random_item(id, rank, seed, slot, kind, 1)

static func ensure_generated(id: String) -> bool:
	if ITEMS.has(id):
		return true
	var parts := id.split("_")
	if parts.size() not in [3,4,5,6] or parts[0]!="loot":
		return false
	for i in range(1,parts.size()):
		if parts[i].length()>10 or not parts[i].is_valid_int() or parts[i].to_int()<0:
			return false
	# Pre-level saves omit the level. Targeted rolls also store slot and type before the seed.
	var rank := parts[1].to_int()
	var seed := parts[-1].to_int()
	var item_level := parts[2].to_int() if parts.size() in [4,6] else 1
	if rank not in [0,1,2,4] or item_level<1 or seed>4294967295:
		return false
	if parts.size()>=5:
		var slot_index := parts[-3].to_int()
		var kind_index := parts[-2].to_int()
		if slot_index>=RANDOM_SLOTS.size():
			return false
		var slot: String = RANDOM_SLOTS[slot_index]
		if kind_index>=RANDOM_MATERIALS[slot].size():
			return false
		_build_random_item(id,rank,seed,slot,RANDOM_MATERIALS[slot][kind_index],item_level)
	else:
		_build_random_item(id,rank,seed,"","",item_level)
	return true

static func _build_random_item(id: String, rank: int, seed: int, forced_slot := "", forced_kind := "", item_level := 1) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var slot: String = forced_slot if not forced_slot.is_empty() else RANDOM_SLOTS[rng.randi_range(0,RANDOM_SLOTS.size()-1)]
	var materials: Array = RANDOM_MATERIALS[slot]
	var kind: String = forced_kind if not forced_kind.is_empty() else materials[rng.randi_range(0,materials.size()-1)]
	var affix_count: int = 4 if rank==4 else [1, 2, 4][rank]
	var available: Array = RANDOM_AFFIXES.duplicate()
	for i in range(available.size()-1,0,-1):
		var swap := rng.randi_range(0,i)
		var temp = available[i]
		available[i] = available[swap]
		available[swap] = temp
	var mods := {}
	for key in available.slice(0, affix_count):
		mods[key] = _random_affix_value(key, rank, rng)
	if rank==4:
		var skills := _wearable_skills(slot,kind)
		mods[skills[rng.randi_range(0,skills.size()-1)]] = 5+rng.randi_range(0,5)
	var prefix: String = RANDOM_NAMES[rng.randi_range(0,RANDOM_NAMES.size()-1)]
	var base_name: String = RANDOM_WEAPON_NAMES[rng.randi_range(0,RANDOM_WEAPON_NAMES.size()-1)] if slot=="Weapon" else SLOT_LABELS.get(slot,slot)
	var display_name := "%s %s %s" % [prefix,kind if kind!="Accessory" else "",base_name]
	display_name = display_name.replace("  "," ").strip_edges()
	ITEMS[id] = {"name":display_name,
		"slot":slot,"type":kind,"tier":rank,"level":item_level,"mods":mods}
	return id

static func _wearable_skills(slot: String, kind: String) -> Array[String]:
	var heroes: Array[String]
	match kind:
		"Staff": heroes = ["Mage","Druid"]
		"Scythe": heroes = ["Necromancer"]
		"Knife": heroes = ["Rogue"]
		"Sword": heroes = ["Warrior"]
		"Cloth": heroes = ["Mage","Necromancer"]
		"Leather": heroes = ["Rogue","Druid"]
		"Plate", "Chain": heroes = ["Warrior"]
		_: heroes = ["Mage","Necromancer","Rogue","Warrior","Druid"]
	var result: Array[String] = []
	for skill in SKILLS:
		if SKILLS[skill][0] in heroes:
			result.append(skill)
	return result

static func _random_affix_value(key: String, rank: int, rng: RandomNumberGenerator) -> int:
	match key:
		"damage": return rng.randi_range(2,5)+rank*2
		"health": return rng.randi_range(8,18)+rank*6
		"armor": return rng.randi_range(4,10)+rank*4
		"recovery": return rng.randi_range(1,2)+rank
		"speed": return 1
		"resource_reduction": return 1+int(rank>=2)
	return 1

static func _test_id(slot: String, kind: String, rank: int) -> String:
	return "test_%s_%s_%d" % [slot.to_lower(),kind.to_lower(),rank]

static func spawn_pool(slot: String, kind: String, rank: int) -> Array[String]:
	var pool: Array[String] = []
	for id in STANDARD_ITEMS:
		if ITEMS[id].slot==slot and gear_type(id)==kind and tier(id)==rank:
			pool.append(id)
	if pool.is_empty():
		var fallback := _test_id(slot,kind,rank)
		if ITEMS.has(fallback):
			pool.append(fallback)
	return pool

static func stock() -> Array:
	# Fixed Common, Uncommon, and Rare records are legacy compatibility data.
	# New gameplay does not select them. Unique and Legendary remain fixed.
	return STANDARD_ITEMS.keys().filter(func(id): return id not in STARTERS and tier(id)>=3)

# Three permanent potion offers bring the total to 8–10 items.
static func market_stock(character_level := 1) -> Array[String]:
	var offers: Array[String] = []
	var counts := [randi_range(3,4),randi_range(2,3)]
	var item_level := maxi(1,character_level-2)
	for rarity in counts.size():
		for i in counts[rarity]:
			offers.append(random_item(rarity,item_level))
	return offers

static func valid_market_stock(offers: Variant) -> bool:
	if not offers is Array or offers.size()<5 or offers.size()>7:
		return false
	var seen := {}
	for id in offers:
		if not id is String or not ensure_generated(id) or tier(id)>1 or seen.has(id):
			return false
		seen[id] = true
	return true

static func tier(id: String) -> int:
	return ITEMS[id].get("tier",mini(ITEMS[id].mods.size(),TIERS.size())-1)

static func tint(id: String) -> Color:
	return Color(COLORS[tier(id)])

static func price(id: String) -> int:
	return PRICES[tier(id)]

static func art(id: String) -> String:
	return ITEMS[id].get("art",SHAPES[ITEMS[id].slot])

static func gear_type(id: String) -> String:
	var data: Dictionary = ITEMS[id]
	if data.has("type"):
		return data.type
	if data.slot=="Weapon":
		if art(id)=="wand":
			return "Staff"
		if art(id)=="pike":
			return "Scythe"
		if id in ["night_edge"]:
			return "Knife"
		return "Sword"
	if data.slot in ["Armor","Legs","Shoes","Helmet"]:
		if data.mods.has("Fireball") or data.mods.has("Healing Waters") or data.mods.has("Bone Spear") or data.mods.has("Blood Drain"):
			return "Cloth"
		if data.mods.has("Quick Slash") or data.mods.has("Fan of Knives") or data.mods.has("Fang") or data.mods.has("Thorn Dart") or data.mods.has("Regrowth"):
			return "Leather"
		return "Plate" if data.mods.get("armor",0)>=15 else "Chain"
	return "Accessory"

static func can_wear(id: String, hero: String) -> bool:
	return can_wear_at_level(id,hero,999)

static func can_wear_at_level(id: String, hero: String, level: int) -> bool:
	if ITEMS[id].get("level",1)>level:
		return false
	var kind := gear_type(id)
	if kind=="Accessory":
		return true
	if kind=="Staff":
		return hero in ["Mage","Druid"]
	if kind=="Scythe":
		return hero=="Necromancer"
	if kind=="Knife":
		return hero=="Rogue"
	if kind=="Sword":
		return hero=="Warrior"
	if kind=="Cloth":
		return hero in ["Mage","Necromancer"]
	if kind=="Leather":
		return hero in ["Rogue","Druid"]
	return hero=="Warrior"

static func quality(id: String) -> String:
	return TIERS[tier(id)]+"   ·   Item level "+str(ITEMS[id].get("level",1))+"   ·   "+ITEMS[id].slot

static func damage_bonus(id: String, scale: int) -> int:
	var bonus: int = ITEMS[id].mods.get("damage",0)
	return 1 if scale==10 and bonus>0 else bonus

static func describe(id: String, key: String, hero: String) -> String:
	var value: int = ITEMS[id].mods[key]
	match key:
		"damage":
			var scale := 10 if hero=="Necromancer" else 1
			return "+%d damage per hit" % (damage_bonus(id,scale)*scale)
		"health": return "+%d maximum health" % value
		"armor": return "+%d%% armor" % value
		"speed": return "+%d move speed" % value
		"recovery": return "+%d health per kill" % value
		"resource_reduction": return "-%d Rage per skill" % value if hero=="Warrior" else "-%d spell and skill cost" % value
	var skill: Array = SKILLS[key]
	var stat: String = {"heal":"healing","damage":"damage","gain":"Rage"}[skill[1]]
	var suffix := " (inactive)" if skill[0]!=hero else ""
	return "%s   ·   +%d %s %s%s" % [skill[0],value,key,stat,suffix]

static func tooltip(id: String, hero: String) -> String:
	var lines := PackedStringArray([ITEMS[id].name,quality(id)])
	for key in ITEMS[id].mods:
		lines.append(describe(id,key,hero))
	return "\n".join(lines)
