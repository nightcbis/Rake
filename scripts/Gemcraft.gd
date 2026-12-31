extends RefCounted

# The backpack owns loose gems and runes. Station counts are derived from
# the same slots used for dragging, trading and saving.
const COLORS := {
	"Green":"69edaa", "Blue":"67bcff", "Red":"ff796e",
	"Gold":"ffcf60", "Silver":"d9e3f3"
}
const PER_LEVEL := {
	"Green":{"health":10}, "Blue":{"resource_reduction":1}, "Red":{"damage":2},
	"Gold":{"health":5,"damage":1}, "Silver":{"armor":2}
}
const COSTS := [2,4,8,16,32]
const RUNE := "Rune"
const RUNE_COLOR := Color("cda6ff")
const RUNE_COST := 2
const RUNE_PERCENT := 5
const SOCKET_COUNT := 9

var backpack: Array[String] = []
var loose: Dictionary:
	get:
		var counts := {}
		for id in backpack:
			if valid_gem(id):
				counts[id] = counts.get(id,0)+1
		return counts
var runes: int:
	get: return backpack.count(RUNE)+sockets.size()
var sockets := {}
var legacy_overflow := {}

static func particle(color: String) -> String:
	return color+" Particle"

static func gem_key(color: String, level: int) -> String:
	return color+str(level)

static func color_of(gem: String) -> String:
	return gem.left(-1)

static func level_of(gem: String) -> int:
	return gem.right(1).to_int()

static func valid_gem(gem: String) -> bool:
	return COLORS.has(color_of(gem)) and level_of(gem) in range(1,COSTS.size()+1)

static func is_item(id: String) -> bool:
	return id==RUNE or valid_gem(id)

static func item_kind(id: String) -> String:
	return RUNE if id==RUNE else color_of(id)

static func socket_label(gem: String) -> String:
	if gem.is_empty():
		return "Empty socket"
	return "%s gem   ·   Lv %d" % [color_of(gem),level_of(gem)]

static func tint(item: String) -> Color:
	return RUNE_COLOR if item==RUNE else Color(COLORS[item])

static func title(item: String) -> String:
	return "Rune of Haste" if item==RUNE else item+" Gem"

static func effect(item: String, level: int) -> String:
	if item==RUNE:
		return "%d%% cooldown reduction" % RUNE_PERCENT
	var lines := PackedStringArray()
	for key in PER_LEVEL[item]:
		var amount: int = PER_LEVEL[item][key]*level
		match key:
			"health": lines.append("+%d max health" % amount)
			"armor": lines.append("+%d%% armor" % amount)
			"damage": lines.append("+%d damage" % amount)
			"resource_reduction": lines.append("−%d skill cost" % amount)
	return "   ·   ".join(lines)

func cost(item: String, level := 0) -> Dictionary:
	var recipe := {}
	if item==RUNE and level==0 and runes<SOCKET_COUNT:
		for color in COLORS:
			recipe[particle(color)] = RUNE_COST
	elif COLORS.has(item) and level>=0 and level<COSTS.size():
		recipe[particle(item)] = COSTS[level]
	return recipe

func can_craft(item: String, materials: Dictionary, level := 0) -> bool:
	if level==0 and not backpack.has(""):
		return false
	var recipe := cost(item,level)
	for key in recipe:
		if materials.get(key,0)<recipe[key]:
			return false
	return not recipe.is_empty()

func spend(item: String, materials: Dictionary, level: int) -> bool:
	if not can_craft(item,materials,level):
		return false
	var recipe := cost(item,level)
	for key in recipe:
		materials[key] -= recipe[key]
		if materials[key]==0:
			materials.erase(key)
	return true

func craft(item: String, materials: Dictionary, level := 0) -> bool:
	var index := backpack.find(gem_key(item,level) if level>0 else "")
	if index<0 or not spend(item,materials,level):
		return false
	backpack[index] = RUNE if item==RUNE else gem_key(item,level+1)
	return true

func available(item: String) -> int:
	if item==RUNE:
		return backpack.count(RUNE)
	var total := 0
	for id in backpack:
		if valid_gem(id) and color_of(id)==item:
			total += 1
	return total

func reduction() -> int:
	return sockets.size()*RUNE_PERCENT

func cooldown(seconds: float) -> float:
	return seconds*(1.0-reduction()/100.0)

func snapshot() -> Dictionary:
	var data := {"sockets":sockets.duplicate()}
	if not legacy_overflow.is_empty():
		data.overflow = legacy_overflow.duplicate()
	return data

func restore(data: Variant, socket_open: Callable) -> bool:
	if not data is Dictionary or not data.get("sockets",{}) is Dictionary:
		return false
	var total = data.get("runes",data.get("sockets",{}).values().count(RUNE))
	if not total is int or total<0 or total>SOCKET_COUNT:
		return false
	var saved = data.get("loose",{})
	if not saved is Dictionary:
		return false
	for key in saved:
		if not key is String or not valid_gem(key) or not saved[key] is int or saved[key]<1:
			return false
	var fitted := {}
	# Early station saves granted one gem per color, including any placed in
	# the tree. Release these back to the collection and retain fitted runes.
	var legacy = data.get("levels",{})
	if not legacy is Dictionary or (data.has("levels") and data.has("loose")):
		return false
	saved = saved.duplicate()
	for color in legacy:
		if not COLORS.has(color) or not legacy[color] is int or legacy[color] not in range(1,COSTS.size()+1):
			return false
		saved[gem_key(color,legacy[color])] = 1
	for id in data.get("sockets",{}):
		if not id is int or not socket_open.call(id):
			return false
		var item = data.sockets[id]
		if item is String and item==RUNE:
			fitted[id] = RUNE
		elif not item is String or not legacy.has(item):
			return false
	if fitted.size()>total:
		return false
	var overflow = data.get("overflow",{})
	if not overflow is Dictionary:
		return false
	for id in overflow:
		if not id is String or not is_item(id) or not overflow[id] is int or overflow[id]<1:
			return false
		saved[id] = overflow[id]
	if total>fitted.size():
		saved[RUNE] = total-fitted.size()
	sockets = fitted
	# Only older builds kept items outside the bag. Preserve any that don't
	# fit and move those on the next load with a free cell.
	legacy_overflow.clear()
	for id in saved:
		var count: int = saved[id]
		while count>0 and backpack.has(""):
			backpack[backpack.find("")] = id
			count -= 1
		if count:
			legacy_overflow[id] = count
	return true
