extends RefCounted

const ItemCatalog = preload("res://scripts/ItemCatalog.gd")

# Relics and materials share a character's crafting ledger, never equipment slots.
const ITEMS := {
	"ember_core":{
		"name":"Ember Core", "color":"ff7845", "description":"A cinder that never cools.",
		"cost":{"Common Material":3, "Uncommon Material":1}
	},
	"moon_shard":{
		"name":"Moon Shard", "color":"9cdeff", "description":"A fragment of condensed moonlight.",
		"cost":{"Uncommon Material":2, "Rare Material":1}
	},
	"horn_of_thor":{
		"name":"Horn of Thor", "color":"f6c65b", "description":"A carved horn that hums with distant thunder.",
		"cost":{"Rare Material":2, "Unique Material":1, "Legendary Material":1}
	}
}

static func material_key(item_id: String) -> String:
	return ItemCatalog.TIERS[ItemCatalog.tier(item_id)]+" Material"

static func color(key: String) -> Color:
	if ITEMS.has(key):
		return Color(ITEMS[key].color)
	return Color(ItemCatalog.COLORS[ItemCatalog.TIERS.find(key.trim_suffix(" Material"))])

static func restore(saved: Variant) -> Dictionary:
	var counts := {}
	if not saved is Dictionary:
		return counts
	for key in saved:
		if not key is String or not saved[key] is int or saved[key]<=0:
			continue
		# Older saves split each tier by gear type, e.g. "Plate Scrap · Rare".
		var tier: String = key.get_slice(" · ",1) if " · " in key else key.trim_suffix(" Material")
		if tier=="Epic":
			tier = "Unique"
		var id: String = key
		if tier in ItemCatalog.TIERS:
			id = tier+" Material"
		elif key=="shard":
			id = "Common Material"
		elif key=="core":
			id = "ember_core"
		elif key=="horn":
			id = "horn_of_thor"
		counts[id] = counts.get(id,0)+saved[key]
	return counts

static func can_craft(id: String, counts: Dictionary) -> bool:
	if not ITEMS.has(id):
		return false
	var cost: Dictionary = ITEMS[id].cost
	for material in cost:
		if counts.get(material,0)<cost[material]:
			return false
	return true

static func craft(id: String, counts: Dictionary) -> bool:
	if not can_craft(id,counts):
		return false
	var cost: Dictionary = ITEMS[id].cost
	for material in cost:
		counts[material] -= cost[material]
		if counts[material]==0:
			counts.erase(material)
	counts[id] = counts.get(id,0)+1
	return true
