extends RefCounted

# IDs are permanent save keys. Loot uses all tiers, the market only the first two.
const TIERS := ["Common","Uncommon","Rare","Unique","Legendary"]
const COLORS := ["c1cbd2","75bfff","ffe45c","d09bff","ff9845"]
const PRICES := [2,5,10,20,35]
const STARTERS := []
const SHAPES := {"Weapon":"sword","Armor":"vest","Legs":"leggings","Shoes":"boots","Helmet":"helm","Ring":"ring","Charm":"charm"}
# Saved Legendary IDs contain a seed. Keep this original order independent of Unique skills.
const LEGENDARY_SKILLS := ["Fireball","Healing Waters","Bone Spear","Blood Drain","Quick Slash",
	"Fan of Knives","Cleave","Sword Strike","Thorn Dart","Fang","Regrowth"]
const SKILLS := {
	"Fireball":["Mage","damage"], "Healing Waters":["Mage","heal"],
	"Stone Wall":["Mage","damage"], "Inferno":["Mage","damage"], "Tidal Wave":["Mage","damage"],
	"Bone Spear":["Necromancer","damage"], "Blood Drain":["Necromancer","heal"],
	"Raise Skeleton":["Necromancer","minion_damage"], "Plague Storm":["Necromancer","duration"], "Corpse Explosion":["Necromancer","radius"],
	"Quick Slash":["Rogue","damage"], "Fan of Knives":["Rogue","damage"],
	"Smoke Bomb":["Rogue","damage"], "Venom Flask":["Rogue","damage"], "Venom Burst":["Rogue","damage"],
	"Cleave":["Warrior","damage"], "Sword Strike":["Warrior","gain"],
	"Ground Slam":["Warrior","damage"], "Solar Wrath":["Warrior","damage"], "Second Wind":["Warrior","heal"],
	"Thorn Dart":["Druid","damage"], "Fang":["Druid","damage"], "Regrowth":["Druid","heal"],
	"Moonfall":["Druid","damage"], "Barkskin":["Druid","heal"]
}
const SKILL_STATS := {
	"damage":"damage", "heal":"healing", "gain":"Rage", "minion_damage":"damage",
	"duration":"duration", "radius":"radius"
}
const MODIFIER_TEXT := {
	"triple_spear":"Fire three piercing spears in a fan.",
	"double_raise":"Increase max skeletons by 4.",
	"storm_follow":"The cloud follows you, leaving a short trail that infects enemies.",
	"corpse_chain":"Each lethal blast ignites the nearest unused corpse within 6 m.",
	"triple_fireball":"Fire three exploding orbs in a fan at the distance you aim.",
	"healing_ripple":"Healing Waters also restores 20 mana.",
	"wall_ring":"Surround the target with four walls. Enemies inside take damage once as the walls rise.",
	"frozen_wave":"Tidal Wave freezes each enemy it hits for 1.2 seconds.",
	"seven_blades":"Throw seven knives in a fan. Each enemy can be hit once.",
	"smoke_decoy":"The smoke deals damage and extends evasion by 1.5 seconds.",
	"venom_spread":"Dying poisoned enemies spread their poison to enemies within 3.2 m.",
	"detonate_all":"Hit your target and detonate all active poisons, even on other enemies.",
	"cleave_circle":"Cleave hits in a full circle around you.",
	"double_strike":"Sword Strike strikes a surviving enemy a second time.",
	"rage_wind":"Second Wind returns 20 Rage when you heal.",
	"sun_burn":"Solar Wrath strikes four times instead of three.",
	"seeking_moons":"Each Moonfall strike seeks the closest enemy within 5 m of the last impact.",
	"bark_reflect":"Barkskin heals you on cast and reduces damage taken by 75% while active.",
	"fang_harvest":"Restore 5 health each time Fang hits.",
	"regrowth_mana":"Regrowth also restores 20 mana."
}

static func stat_unit(key: String) -> String:
	if key in ["armor","magic_find"] or (SKILLS.has(key) and SKILLS[key][1] in ["minion_damage","radius"]):
		return "%"
	return " s" if SKILLS.has(key) and SKILLS[key][1]=="duration" else ""

static func modifier_text(id: String, hero: String) -> String:
	var data: Dictionary = ITEMS[id]
	if not data.has("skill_modifier"):
		return ""
	var owner: String = SKILLS[data.skill][0]
	var prefix := "" if owner==hero else owner+" only · "
	return prefix+MODIFIER_TEXT[data.skill_modifier]

const Legacy = preload("res://scripts/LegacyGear.gd")

const STANDARD_ITEMS := {
	# Necromancer uniques
	"threefold_agony":{"name":"The Threefold Agony","slot":"Weapon","type":"Scythe","tier":3,"skill":"Bone Spear","skill_modifier":"triple_spear","mods":{"damage":12,"health":20,"resource_reduction":2,"Bone Spear":8}},
	"dead_union":{"name":"The Dead Don’t Unionize","slot":"Armor","type":"Cloth","tier":3,"skill":"Raise Skeleton","skill_modifier":"double_raise","mods":{"armor":8,"health":28,"recovery":2,"Raise Skeleton":25}},
	"forecast_rot":{"name":"Forecast: Eternal Rot","slot":"Helmet","type":"Cloth","tier":3,"skill":"Plague Storm","skill_modifier":"storm_follow","mods":{"armor":7,"recovery":2,"resource_reduction":2,"Plague Storm":3}},
	"corpse_dividend":{"name":"The Corpse Dividend","slot":"Legs","type":"Cloth","tier":3,"skill":"Corpse Explosion","skill_modifier":"corpse_chain","mods":{"armor":10,"health":24,"recovery":2,"Corpse Explosion":40}},
	# Mage uniques
	"triune_ember":{"name":"The Triune Ember","slot":"Weapon","type":"Staff","tier":3,"skill":"Fireball","skill_modifier":"triple_fireball","mods":{"damage":14,"health":16,"resource_reduction":2,"Fireball":10}},
	"tideglass":{"name":"Tideglass Heart","slot":"Shoes","type":"Cloth","tier":3,"skill":"Healing Waters","skill_modifier":"healing_ripple","mods":{"health":26,"recovery":2,"resource_reduction":2,"Healing Waters":12}},
	"ashen_cathedral":{"name":"Ashen Cathedral","slot":"Armor","type":"Cloth","tier":3,"skill":"Stone Wall","skill_modifier":"wall_ring","mods":{"armor":8,"health":22,"recovery":2,"Stone Wall":10}},
	"winter_contract":{"name":"The Winter Contract","slot":"Helmet","type":"Cloth","tier":3,"skill":"Tidal Wave","skill_modifier":"frozen_wave","mods":{"armor":8,"recovery":2,"resource_reduction":2,"Tidal Wave":12}},
	# Rogue uniques
	"seven_sisters":{"name":"The Seven Sisters","slot":"Weapon","type":"Knife","tier":3,"skill":"Fan of Knives","skill_modifier":"seven_blades","mods":{"damage":13,"health":18,"resource_reduction":2,"Fan of Knives":9}},
	"smoke_and_mirrors":{"name":"Smoke and Mirrors","slot":"Armor","type":"Leather","tier":3,"skill":"Smoke Bomb","skill_modifier":"smoke_decoy","mods":{"armor":8,"health":24,"recovery":2,"Smoke Bomb":20}},
	"venomous_circumstance":{"name":"Venomous Circumstance","slot":"Legs","type":"Leather","tier":3,"skill":"Venom Flask","skill_modifier":"venom_spread","mods":{"armor":9,"health":18,"damage":6,"Venom Flask":8}},
	"last_laugh":{"name":"The Last Laugh","slot":"Helmet","type":"Leather","tier":3,"skill":"Venom Burst","skill_modifier":"detonate_all","mods":{"damage":10,"health":22,"recovery":2,"Venom Burst":12}},
	# Warrior uniques
	"cleave_present":{"name":"Cleave and Present","slot":"Weapon","type":"Sword","tier":3,"skill":"Cleave","skill_modifier":"cleave_circle","mods":{"damage":16,"health":24,"resource_reduction":2,"Cleave":10}},
	"iron_encore":{"name":"Iron Encore","slot":"Armor","type":"Plate","tier":3,"skill":"Sword Strike","skill_modifier":"double_strike","mods":{"armor":14,"health":26,"recovery":2,"Sword Strike":5}},
	"second_windfall":{"name":"Second Windfall","slot":"Shoes","type":"Chain","tier":3,"skill":"Second Wind","skill_modifier":"rage_wind","mods":{"armor":8,"speed":1,"health":22,"Second Wind":12}},
	"solar_debt":{"name":"Solar Debt","slot":"Helmet","type":"Plate","tier":3,"skill":"Solar Wrath","skill_modifier":"sun_burn","mods":{"armor":12,"health":20,"resource_reduction":2,"Solar Wrath":8}},
	# Druid uniques
	"moonlight_tax":{"name":"Moonlight Tax","slot":"Weapon","type":"Staff","tier":3,"skill":"Moonfall","skill_modifier":"seeking_moons","mods":{"damage":14,"health":18,"resource_reduction":2,"Moonfall":10}},
	"bark_to_the_future":{"name":"Bark to the Future","slot":"Armor","type":"Leather","tier":3,"skill":"Barkskin","skill_modifier":"bark_reflect","mods":{"armor":10,"health":26,"recovery":2,"Barkskin":20}},
	"fang_and_fortune":{"name":"Fang and Fortune","slot":"Legs","type":"Leather","tier":3,"skill":"Fang","skill_modifier":"fang_harvest","mods":{"armor":9,"recovery":2,"health":22,"Fang":10}},
	"regrowth_machine":{"name":"The Regrowth Machine","slot":"Shoes","type":"Leather","tier":3,"skill":"Regrowth","skill_modifier":"regrowth_mana","mods":{"health":28,"armor":5,"resource_reduction":2,"Regrowth":12}}
}

const MATERIALS := ["Plate","Chain","Leather","Cloth"]
const SPAWN_TYPES := {
	"Helmet":MATERIALS, "Armor":MATERIALS, "Legs":MATERIALS, "Shoes":MATERIALS,
	"Weapon":["Sword","Knife","Scythe","Staff"], "Ring":["Accessory"], "Charm":["Accessory"]
}
const SLOT_LABELS := {"Armor":"Chest","Shoes":"Boots"}
const Gems = preload("res://scripts/Gemcraft.gd")
const SOCKET_LIMITS := {"Helmet":1,"Armor":2,"Weapon":2,"Ring":1}
static var ITEMS: Dictionary = _initial_items()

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
const RANDOM_AFFIXES := ["damage", "health", "armor", "recovery", "speed", "resource_reduction", "magic_find"]

# Linear growth from the level-one roll. Apply only after rolling so a seed
# always identifies the same gear, affixes and skill, regardless of level.
const POWER_PER_LEVEL := 0.02
const UTILITY_PER_LEVEL := 0.005
const SPEED_PER_LEVEL := 0.01
const COST_REDUCTION_INTERVAL := 50
const MATERIAL_ARMOR_SCALE := {"Cloth":0.75,"Leather":1.0,"Chain":1.25,"Plate":1.5}
const MATERIAL_DAMAGE_SCALE := {"Cloth":1.5,"Leather":1.25,"Chain":1.0,"Plate":0.75}

static func _initial_items() -> Dictionary:
	var items := STANDARD_ITEMS.duplicate()
	for id in STANDARD_ITEMS:
		var design: Dictionary = STANDARD_ITEMS[id]
		items[id] = design.merged({"mods":_scaled_mods(design.mods,1,design.type)},true)
	return items

static func _scaled_mods(base: Dictionary, item_level: int, kind := "") -> Dictionary:
	var mods := base.duplicate()
	var levels := maxi(0,item_level-1)
	if levels>0:
		for key in base:
			var stat: String = SKILLS[key][1] if SKILLS.has(key) else key
			var value: int = base[key]
			match stat:
				"speed":
					mods[key] = snappedf(minf(2.0,value*(1.0+levels*SPEED_PER_LEVEL)),0.01)
				"resource_reduction":
					mods[key] = mini(3,value+floori(float(levels)/COST_REDUCTION_INTERVAL))
				"armor","magic_find","duration","radius","minion_damage","gain":
					mods[key] = roundi(value*(1.0+levels*UTILITY_PER_LEVEL))
				_:
					mods[key] = roundi(value*(1.0+levels*POWER_PER_LEVEL))
	if kind in MATERIAL_ARMOR_SCALE and mods.has("armor"):
		mods.armor = maxi(1,roundi(mods.armor*MATERIAL_ARMOR_SCALE[kind]))
	if kind in MATERIAL_DAMAGE_SCALE and mods.has("damage"):
		mods.damage = maxi(1,roundi(mods.damage*MATERIAL_DAMAGE_SCALE[kind]))
	return mods

static func random_item(rank: int, item_level := 1) -> String:
	var seed := randi()
	var id := "loot_%d_%d_%d" % [rank, item_level, seed]
	return _build_random_item(id, rank, seed, "", "", item_level)

static func random_legendary(item_level := 1) -> String:
	var seed := randi()
	var id := "loot_4_%d_%d" % [item_level, seed]
	return _build_random_item(id,4,seed, "", "", item_level)

static func random_item_for(slot: String, kind: String, rank: int, item_level := 1) -> String:
	# Cheat previews can be discarded. Never reuse the ID of an existing item.
	var prefix := "loot_%d_%d_%d_%d_" % [rank,item_level,RANDOM_SLOTS.find(slot),RANDOM_MATERIALS[slot].find(kind)]
	var seed := randi()
	while ITEMS.has(prefix+str(seed)):
		seed = randi()
	return _build_random_item(prefix+str(seed),rank,seed,slot,kind,item_level)

# A fixed design can drop at different levels. Never mutate the shared template.
static func unique_at_level(base: String, level: int) -> String:
	if not STANDARD_ITEMS.has(base) or level < 1:
		return ""
	var id := "unique_%d_%s" % [level,base]
	if not ITEMS.has(id):
		var design: Dictionary = STANDARD_ITEMS[base]
		ITEMS[id] = design.merged({"level":level,"mods":_scaled_mods(design.mods,level,gear_type(base))},true)
	return id

static func ensure_generated(id: String) -> bool:
	if ITEMS.has(id):
		return true
	if id.begins_with("socket|"):
		var parts := id.split("|")
		if parts.size() not in [3,4] or parts[1]=="socket" or not ensure_generated(parts[1]):
			return false
		return with_gems(parts[1],parts.slice(2))==id
	if not id.begins_with("loot_") and not id.begins_with("unique_"):
		var record := Legacy.decode(id,STANDARD_ITEMS,SPAWN_TYPES,TIERS,SLOT_LABELS)
		if record.is_empty():
			return false
		ITEMS[id] = record
		return true
	if id.begins_with("unique_"):
		var parts := id.split("_",true,2)
		if parts.size()!=3 or not parts[1].is_valid_int() or parts[1].length()>10:
			return false
		return unique_at_level(parts[2],parts[1].to_int())==id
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
	available.erase("magic_find") # Shuffle the original pool first for saved seeds.
	for i in range(available.size()-1,0,-1):
		var swap := rng.randi_range(0,i)
		var temp = available[i]
		available[i] = available[swap]
		available[swap] = temp
	var mods := {}
	for key in available.slice(0, affix_count):
		mods[key] = _random_affix_value(key, rank, rng)
	if rank==4:
		var skills := _wearable_skills(kind)
		mods[skills[rng.randi_range(0,skills.size()-1)]] = 5+rng.randi_range(0,5)
	var prefix: String = RANDOM_NAMES[rng.randi_range(0,RANDOM_NAMES.size()-1)]
	var base_name: String = RANDOM_WEAPON_NAMES[rng.randi_range(0,RANDOM_WEAPON_NAMES.size()-1)] if slot=="Weapon" else SLOT_LABELS.get(slot,slot)
	var display_name := "%s %s %s" % [prefix,kind if kind!="Accessory" else "",base_name]
	display_name = display_name.replace("  "," ").strip_edges()
	var item := {"name":display_name,"slot":slot,"type":kind,"tier":rank,"level":item_level}
	if rank==2 and SOCKET_LIMITS.has(slot):
		item.sockets = rng.randi_range(0,SOCKET_LIMITS[slot])
	# Apply slot rules after the original rolls to preserve saved names, skills and sockets.
	if slot in ["Ring","Charm"]:
		# Inserting Magic Find anywhere in the shuffle gives it equal odds with other stats.
		var index := rng.randi_range(0,available.size())
		if index<affix_count:
			mods.erase(available[index])
			mods.magic_find = _random_affix_value("magic_find",rank,rng)
	elif slot!="Shoes" and mods.has("speed"):
		mods.erase("speed")
		var replacement: String = available[affix_count]
		mods[replacement] = _random_affix_value(replacement,rank,rng)
	item.mods = _scaled_mods(mods,item_level,kind)
	ITEMS[id] = item
	return id

static func socket_count(id: String) -> int:
	if not ITEMS.has(id):
		return 0
	var data: Dictionary = ITEMS[id]
	var limit: int = SOCKET_LIMITS.get(data.slot,0)
	match tier(id):
		2: return mini(limit,data.get("sockets",0))
		3,4: return limit
	return 0

static func gem_slots(id: String) -> PackedStringArray:
	if id.begins_with("socket|"):
		return id.split("|").slice(2)
	var empty := PackedStringArray()
	empty.resize(socket_count(id))
	return empty

static func base_item(id: String) -> String:
	return id.get_slice("|",1) if id.begins_with("socket|") else id

# Encode the contents in this copy's save key. The base roll and any other
# copies of the same Unique stay immutable, even across a shared stash transfer.
static func with_gems(id: String, slots: PackedStringArray) -> String:
	var base := base_item(id)
	if not ITEMS.has(base) or slots.size()!=socket_count(base):
		return ""
	if slots.count("")==slots.size():
		return base
	var result := "socket|"+base+"|"+"|".join(slots)
	if ITEMS.has(result):
		return result
	var data: Dictionary = ITEMS[base].duplicate(true)
	data.tier = tier(base)
	data.type = gear_type(base)
	for gem in slots:
		if gem.is_empty():
			continue
		if not Gems.valid_gem(gem):
			return ""
		var stats: Dictionary = Gems.PER_LEVEL[Gems.color_of(gem)]
		for key in stats:
			data.mods[key] = data.mods.get(key,0)+stats[key]*Gems.level_of(gem)
	ITEMS[result] = data
	return result

static func _wearable_skills(kind: String) -> Array[String]:
	var result: Array[String] = []
	for skill in LEGENDARY_SKILLS:
		if can_wear_type(kind,SKILLS[skill][0]):
			result.append(skill)
	return result

static func _random_affix_value(key: String, rank: int, rng: RandomNumberGenerator) -> int:
	match key:
		"damage": return rng.randi_range(2,5)+rank*2
		"health": return rng.randi_range(8,18)+rank*6
		"armor": return rng.randi_range(4,10)+rank*4
		"recovery": return rng.randi_range(1,2)+rank
		"speed": return 1
		"magic_find": return rng.randi_range(3,5)+rank*2
		"resource_reduction": return 1+int(rank>=2)
	return 1

static func spawn_pool(slot: String, kind: String, rank: int) -> Array[String]:
	var pool: Array[String] = []
	for id in STANDARD_ITEMS:
		if ITEMS[id].slot==slot and gear_type(id)==kind and tier(id)==rank:
			pool.append(id)
	return pool

static func stock() -> Array:
	# Common, Uncommon and Rare records are generated at roll time. Unique
	# records remain fixed, while
	# Legendary items are generated by random_legendary().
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
	return ITEMS[id].get("level",1)<=level and can_wear_type(gear_type(id),hero)

static func can_wear_type(kind: String, hero: String) -> bool:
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
	return kind in ["Plate","Chain"] and hero=="Warrior"

static func quality(id: String) -> String:
	return TIERS[tier(id)]+"   ·   Item level "+str(ITEMS[id].get("level",1))+"   ·   "+ITEMS[id].slot

static func stat_text(value: float) -> String:
	return str(int(value)) if value==int(value) else String.num(value,2)

static func describe(id: String, key: String, hero: String) -> String:
	var value: float = ITEMS[id].mods[key]
	match key:
		"damage": return "+%d damage per hit" % value
		"health": return "+%d maximum health" % value
		"armor": return "+%d%% armor" % value
		"speed": return "+%s move speed" % stat_text(value)
		"magic_find": return "+%d%% Magic Find" % value
		"recovery": return "+%d health per kill" % value
		"resource_reduction": return "-%d Rage per skill" % value if hero=="Warrior" else "-%d spell and skill cost" % value
	var skill: Array = SKILLS[key]
	var stat: String = SKILL_STATS[skill[1]]
	var suffix := " (inactive)" if skill[0]!=hero else ""
	return "%s   ·   +%d%s %s %s%s" % [skill[0],value,stat_unit(key),key,stat,suffix]

static func tooltip(id: String, hero: String) -> String:
	var lines := PackedStringArray([ITEMS[id].name,quality(id)])
	for key in ITEMS[id].mods:
		lines.append(describe(id,key,hero))
	if ITEMS[id].has("skill_modifier"):
		lines.append(modifier_text(id,hero))
	for gem in gem_slots(id):
		lines.append(Gems.socket_label(gem))
	return "\n".join(lines)
