extends RefCounted

signal equipment_changed

# A flask slot points at the same stack used by the hotbar and shared stash.
const CAPACITY := 20
const HOTBAR := ["health","resource"]
# Potions for another class occupy a backpack cell only while carried.
const RESERVE := "reserve"
const FLASKS := [HOTBAR[0],HOTBAR[1],RESERVE]
const Catalog = preload("res://scripts/ItemCatalog.gd")
const Crafting = preload("res://scripts/CraftingCatalog.gd")
const Gemcraft = preload("res://scripts/Gemcraft.gd")
static var GEAR: Dictionary = Catalog.ITEMS
const ORIGINAL_GEAR := ["ring","vest","boots","charm"]
const NAME_LENGTH := 16
var slots: Array[String] = []
var worn: Array[String] = []
var character_name := ""
var gems: Gemcraft

func _init(collection: Gemcraft = null) -> void:
	gems = collection if collection else Gemcraft.new()
	slots.resize(CAPACITY)
	slots.fill("")
	gems.backpack = slots
	for i in HOTBAR.size():
		slots[i] = HOTBAR[i]

# Kept for legacy save migration. Fresh characters do not call this.
func _add_starters() -> void:
	for id in Catalog.STARTERS:
		if not slots.has(id) and not worn.has(id):
			slots[slots.find("")] = id

func swap(first: int, second: int) -> void:
	if first==second or slots[first].is_empty():
		return
	var item := slots[first]
	slots[first] = slots[second]
	slots[second] = item

func equipped_in(kind: String) -> String:
	for id in worn:
		if GEAR[id].slot==kind:
			return id
	return ""

# Equipped items live outside the backpack. A click uses the first free cell,
# while a drag back to the backpack reserves the requested cell.
func toggle(id: String, destination := -1, source := -1, hero := "", level := 999) -> bool:
	if not GEAR.has(id):
		return false
	if worn.has(id):
		if source>=0:
			return false # A spare copy in the bag does not remove equipped gear.
		if destination==-1:
			destination = slots.find("")
		if destination<0 or destination>=CAPACITY or slots[destination]!="":
			return false
		worn.erase(id)
		slots[destination] = id
	else:
		if not hero.is_empty() and not Catalog.can_wear_at_level(id,hero,level):
			return false
		if source<0:
			source = slots.find(id)
		if source<0 or source>=CAPACITY or slots[source]!=id:
			return false
		var previous := equipped_in(GEAR[id].slot)
		slots[source] = previous
		if previous:
			worn.erase(previous)
		worn.append(id)
	equipment_changed.emit()
	return true

func set_gem(equipped: bool, index: int, socket: int, gem: String, source := -1) -> bool:
	var items := worn if equipped else slots
	if index<0 or index>=items.size():
		return false
	var id := items[index]
	var fitted := Catalog.gem_slots(id)
	if socket<0 or socket>=fitted.size():
		return false
	var old := fitted[socket]
	if source==-1:
		source = slots.find(gem)
	if old==gem or source<0 or source>=slots.size() or slots[source]!=gem:
		return false
	if not gem.is_empty() and not Gemcraft.valid_gem(gem):
		return false
	fitted[socket] = gem
	var updated := Catalog.with_gems(id,fitted)
	if updated.is_empty():
		return false
	slots[source] = old
	items[index] = updated
	if equipped:
		equipment_changed.emit()
	return true

func upgrade_gem(equipped: bool, index: int, socket: int, materials: Dictionary) -> bool:
	var items := worn if equipped else slots
	if index<0 or index>=items.size():
		return false
	var id := items[index]
	var fitted := Catalog.gem_slots(id)
	if socket<0 or socket>=fitted.size() or fitted[socket].is_empty():
		return false
	var color := Gemcraft.color_of(fitted[socket])
	var level := Gemcraft.level_of(fitted[socket])
	if not gems.spend(color,materials,level):
		return false
	fitted[socket] = Gemcraft.gem_key(color,level+1)
	items[index] = Catalog.with_gems(id,fitted)
	if equipped:
		equipment_changed.emit()
	return true

# Selling and salvage both return the stones before taking the item.
func can_take_gear(id: String) -> bool:
	var fitted := Catalog.gem_slots(id)
	return GEAR.has(id) and fitted.size()-fitted.count("")<=slots.count("")+1

func take_gear(index: int) -> String:
	var id := slots[index]
	if not can_take_gear(id):
		return ""
	slots[index] = ""
	for gem in Catalog.gem_slots(id):
		if not gem.is_empty():
			slots[slots.find("")] = gem
	return Catalog.base_item(id)

func bonus(key: String) -> float:
	var total := 0.0
	for id in worn:
		total += GEAR[id].mods.get(key,0)
	return total

func resource_reduction() -> int:
	return int(bonus("resource_reduction"))

func reduced_cost(base: int) -> int:
	return maxi(0,base-resource_reduction())

func armor() -> int:
	return int(bonus("armor"))

func skill_bonus(hero: String, skill: String) -> int:
	if not Catalog.SKILLS.has(skill) or Catalog.SKILLS[skill][0]!=hero:
		return 0
	return int(bonus(skill))

func skill_modifier(hero: String, skill: String) -> String:
	for id in worn:
		var data: Dictionary = GEAR[id]
		if data.get("skill","")==skill and Catalog.SKILLS.get(skill,[""])[0]==hero:
			return data.get("skill_modifier","")
	return ""

# Skill tables return a fresh dictionary after applying talents. Apply each
# class-specific modifier here so the spellbook and combat use the same value.
func enhance(hero: String, data: Dictionary, spell := "") -> Dictionary:
	if data.has("cooldown"):
		data.cooldown = gems.cooldown(data.cooldown)
	if data.has("mana"):
		data.mana = reduced_cost(data.mana)
	elif data.has("cost"):
		data.cost = reduced_cost(data.cost)
	var skill: String = spell if spell else data.title
	var amount := skill_bonus(hero,skill)
	if amount:
		data[Catalog.SKILLS[skill][1]] += amount
	return data

func hit_damage(base: float, scale: int) -> float:
	if base<=0:
		return base
	# Gear is expressed in displayed HP. Necromancer combat uses ten HP per unit.
	return base+bonus("damage")/scale

func displayed_damage(base: float, scale: int) -> int:
	return roundi(hit_damage(base,scale)*scale)

func snapshot() -> Dictionary:
	return {"version":3,"slots":slots.duplicate(),"worn":worn.duplicate(),"name":character_name}

# A prototype Unique may have moved from jewelry to armor. Preserve an old
# equipped copy if moving it would displace gear or bypass class restrictions.
static func restore_moved_slots(data: Dictionary, hero: String) -> void:
	if not data.get("worn") is Array:
		return
	for i in data.worn.size():
		var id = data.worn[i]
		if not id is String or not Catalog.Legacy.MOVED.has(id):
			continue
		var conflict := not Catalog.can_wear(id,hero)
		for other in data.worn:
			if other is String and other!=id and Catalog.ensure_generated(other) and GEAR[other].slot==GEAR[id].slot:
				conflict = true
		if conflict:
			data.worn[i] = "legacy_"+id

static func valid(data: Dictionary) -> bool:
	if not data.get("slots") is Array or data.slots.size()!=CAPACITY or not data.get("worn") is Array:
		return false
	var version = data.get("version",1)
	if not data.get("name") is String or data.name.length()>NAME_LENGTH or version not in [1,2,3]:
		return false
	var seen := {}
	for item in data.slots:
		if item=="":
			continue
		if not item is String or (item not in FLASKS and not Gemcraft.is_item(item) and not Catalog.ensure_generated(item) and not Crafting.ITEMS.has(item)):
			return false
		# A shared stash can supply extra copies of gear, never extra hotbar bindings.
		if seen.has(item) and (version<3 or item in FLASKS):
			return false
		seen[item] = true
	# Version one marked a backpack item as worn without moving it.
	var legacy: bool = version==1
	var equipped := {}
	for item in data.worn:
		if not item is String or not Catalog.ensure_generated(item) or equipped.has(GEAR[item].slot):
			return false
		if version<3 and seen.has(item)!=legacy:
			return false
		equipped[GEAR[item].slot] = true
		seen[item] = true
	return seen.has_all(HOTBAR) and (version==3 or seen.has_all(ORIGINAL_GEAR if legacy else Catalog.STARTERS))

func restore(data: Dictionary, boots: bool) -> void:
	if data.is_empty():
		# Older characters already have the boot bonus in their saved speed.
		if boots:
			toggle("boots")
		return
	slots.assign(data.slots)
	worn.assign(data.worn)
	character_name = data.name
	if data.get("version",1)==1:
		for id in worn:
			slots[slots.find(id)] = ""
		_add_starters()
