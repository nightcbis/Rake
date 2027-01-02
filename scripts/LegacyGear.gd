extends RefCounted

# Read-only definitions for older characters and stashes. No drop or shop uses these.
const RETIRED := {
	"night_edge":{"name":"Night’s Edge","slot":"Weapon","mods":{"damage":7,"recovery":1,"Quick Slash":5,"Fan of Knives":6}},
	"rootguard":{"name":"Rootguard Mantle","slot":"Armor","mods":{"armor":17,"health":22,"recovery":1,"Regrowth":9}},
	"grave_walk":{"name":"Gravewalker Guards","slot":"Legs","mods":{"armor":10,"health":16,"Bone Spear":10,"Blood Drain":3}},
	"cinder_steps":{"name":"Cinder Steps","slot":"Shoes","mods":{"speed":1,"armor":5,"damage":2,"Fireball":7}},
	"lion_crest":{"name":"Lioncrest","slot":"Helmet","mods":{"armor":9,"health":18,"Cleave":7,"Sword Strike":6}},
	"fox_ring":{"name":"Foxfire Ring","slot":"Ring","mods":{"damage":4,"health":12,"recovery":1,"Fang":6}},
	"moonwell":{"name":"Moonwell Pendant","slot":"Charm","mods":{"health":22,"armor":5,"Fireball":6,"Healing Waters":10}},
	"wind_steps":{"name":"Windrunner Boots","slot":"Shoes","mods":{"speed":1,"health":16,"recovery":1,"Quick Slash":4}},
	"thorn_circlet":{"name":"Thorn Circlet","slot":"Helmet","mods":{"armor":8,"recovery":2,"Fang":7,"Thorn Dart":7}},
	"gilded_legs":{"name":"Gilded Legguards","slot":"Legs","mods":{"armor":11,"health":18,"damage":2,"recovery":1}},
}

# Prototype accessories may already be worn beside gear occupying the new slot.
const MOVED := {"tideglass":"Charm","regrowth_machine":"Charm","last_laugh":"Ring"}

static func decode(id: String, items: Dictionary, types: Dictionary, tiers: Array, labels: Dictionary) -> Dictionary:
	if RETIRED.has(id):
		return RETIRED[id]
	if id.begins_with("legacy_"):
		var base := id.trim_prefix("legacy_")
		if MOVED.has(base):
			return items[base].merged({"slot":MOVED[base],"type":"Accessory"},true)
	if not id.begins_with("test_"):
		return {}
	# Early cheat spawns used generic records, including placeholder Uniques.
	var parts := id.split("_")
	if parts.size()!=4 or not parts[3].is_valid_int():
		return {}
	var slot := parts[1].capitalize()
	var kind := parts[2].capitalize()
	var rank := parts[3].to_int()
	if kind=="Accessory" or kind not in types.get(slot,[]) or rank not in range(tiers.size()):
		return {}
	var title: String = kind if slot=="Weapon" else kind+" "+labels.get(slot,slot)
	var mods := {"damage":5+rank} if slot=="Weapon" else {"armor":(12 if slot=="Armor" else 4)+rank*2}
	if rank>=1:
		mods.health = 8+rank*4
	if rank>=2:
		mods.recovery = rank-1
	if rank>=3:
		mods.resource_reduction = 1
	if rank>=4:
		if slot=="Shoes":
			mods.speed = 1
		elif slot=="Weapon":
			mods.armor = 4
		else:
			mods.damage = 2
	return {"name":tiers[rank]+" "+title,"slot":slot,"type":kind,"tier":rank,"mods":mods}
