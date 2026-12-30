extends RefCounted

# IDs are permanent save keys. Loot uses all tiers, the market only the first two.
const TIERS := ["Common","Uncommon","Rare","Epic","Legendary"]
const COLORS := ["c1cbd2","7ce39c","75bfff","d09bff","ffc365"]
const PRICES := [2,5,10,20,35]
const STARTERS := ["ring","vest","boots","charm","sword","leggings","helm"]
const SHAPES := {"Weapon":"sword","Armor":"vest","Legs":"leggings","Shoes":"boots","Helmet":"helm","Ring":"ring","Charm":"charm"}
const SKILLS := {
	"Fireball":["Mage","damage"], "Healing Waters":["Mage","heal"],
	"Bone Spear":["Necromancer","damage"], "Blood Drain":["Necromancer","heal"],
	"Quick Slash":["Rogue","damage"], "Fan of Knives":["Rogue","damage"],
	"Cleave":["Warrior","damage"], "Sword Strike":["Warrior","gain"],
	"Thorn Dart":["Druid","damage"], "Fang":["Druid","damage"], "Regrowth":["Druid","heal"]
}
const STANDARD_ITEMS := {
	"ring":{"name":"Ember Ring","slot":"Ring","mods":{"damage":2}},
	"vest":{"name":"Ironbark Vest","slot":"Armor","mods":{"armor":15}},
	"boots":{"name":"Trail Boots","slot":"Shoes","mods":{"speed":1}},
	"charm":{"name":"Heartwood Charm","slot":"Charm","mods":{"health":20}},
	"sword":{"name":"Dawnsteel Sword","slot":"Weapon","mods":{"damage":4}},
	"leggings":{"name":"Sentinel Legguards","slot":"Legs","mods":{"armor":8}},
	"helm":{"name":"Crested Helm","slot":"Helmet","mods":{"armor":5}},

	# Common
	"ash_pike":{"name":"Ashwood Pike","slot":"Weapon","art":"pike","mods":{"damage":5}},
	"hide_coat":{"name":"Tanner’s Coat","slot":"Armor","mods":{"health":24}},
	"ridge_pants":{"name":"Ridgewalker Pants","slot":"Legs","mods":{"speed":1}},
	"iron_treads":{"name":"Iron Treads","slot":"Shoes","mods":{"armor":6}},
	"watch_cap":{"name":"Watchman’s Cap","slot":"Helmet","mods":{"health":14}},
	"copper_band":{"name":"Copper Band","slot":"Ring","mods":{"armor":4}},
	"rowan_token":{"name":"Rowan Token","slot":"Charm","mods":{"recovery":1}},
	"birch_rod":{"name":"Birch Wand","slot":"Weapon","art":"wand","mods":{"health":18}},
	"bronze_mail":{"name":"Bronze Mail","slot":"Armor","mods":{"armor":16}},
	"reed_sandals":{"name":"Reed Sandals","tier":0,"slot":"Shoes","mods":{"health":12,"resource_reduction":1}},

	# Uncommon
	"redbrand":{"name":"Redbrand","slot":"Weapon","mods":{"damage":5,"Fireball":4}},
	"bramble_mail":{"name":"Bramble Mail","slot":"Armor","mods":{"armor":14,"Thorn Dart":5}},
	"duelist_legs":{"name":"Duelist’s Leggings","slot":"Legs","mods":{"armor":7,"Quick Slash":3}},
	"wolf_tracks":{"name":"Wolf Tracks","slot":"Shoes","mods":{"speed":1,"Fang":4}},
	"drill_helm":{"name":"Drillmaster’s Helm","slot":"Helmet","mods":{"armor":6,"Sword Strike":4}},
	"bloodstone":{"name":"Bloodstone Band","slot":"Ring","mods":{"health":12,"Blood Drain":2}},
	"spring_drop":{"name":"Springwater Drop","slot":"Charm","mods":{"health":16,"Healing Waters":7}},
	"oak_crown":{"name":"Old Oak Crown","slot":"Helmet","mods":{"health":18,"recovery":1}},
	"quilted_legs":{"name":"Quilted Cuisses","slot":"Legs","mods":{"armor":8,"health":12}},
	"sun_medal":{"name":"Sunlit Medal","slot":"Charm","mods":{"damage":2,"armor":4}},

	# Rare
	"bone_lance":{"name":"Ossuary Lance","slot":"Weapon","art":"pike","mods":{"damage":5,"health":12,"Bone Spear":10}},
	"bastion":{"name":"Bastion Plate","slot":"Armor","mods":{"armor":16,"health":18,"Cleave":6}},
	"razor_silk":{"name":"Razorsilk Leggings","slot":"Legs","mods":{"armor":9,"speed":1,"Fan of Knives":5}},
	"fern_stride":{"name":"Fernstride","slot":"Shoes","mods":{"speed":1,"health":10,"Regrowth":7}},
	"sky_crown":{"name":"Skyglass Crown","slot":"Helmet","mods":{"armor":7,"damage":2,"Fireball":6}},
	"glacier":{"name":"Glacier Ring","slot":"Ring","mods":{"health":14,"armor":5,"recovery":1}},
	"blackthorn":{"name":"Blackthorn Seal","slot":"Charm","mods":{"damage":3,"health":15,"Thorn Dart":6}},
	"iron_oath":{"name":"Iron Oath","slot":"Ring","mods":{"damage":3,"armor":3,"Sword Strike":5}},
	"storm_rod":{"name":"Stormglass Wand","slot":"Weapon","art":"wand","mods":{"damage":6,"health":14,"recovery":1}},
	"shade_coat":{"name":"Shadeskin Coat","slot":"Armor","mods":{"armor":13,"speed":1,"Blood Drain":3}},

	# Epic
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
	ITEMS.make_read_only()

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
	return STANDARD_ITEMS.keys().filter(func(id): return id not in STARTERS)

# Three permanent potion offers bring the total to 8–10 items.
static func market_stock() -> Array[String]:
	var offers: Array[String] = []
	var counts := [randi_range(3,4),randi_range(2,3)]
	for rarity in counts.size():
		var pool := stock().filter(func(id): return tier(id)==rarity)
		pool.shuffle()
		offers.append_array(pool.slice(0,counts[rarity]))
	return offers

static func valid_market_stock(offers: Variant) -> bool:
	if not offers is Array or offers.size()<5 or offers.size()>7:
		return false
	var seen := {}
	for id in offers:
		if not id is String or not STANDARD_ITEMS.has(id) or id in STARTERS or tier(id)>1 or seen.has(id):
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
	return TIERS[tier(id)]+"   ·   "+ITEMS[id].slot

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
