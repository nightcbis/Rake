extends RefCounted

const CLASSES := ["Warrior","Rogue","Mage","Necromancer","Druid"]
const BRANCHES := ["Offense","Defense","Resources"]
const COLORS := ["ff906c","80caff","86e3af"]
const WIDTHS := [1,3,5,7,8,6,3]
const TOTAL := 100
const MAX_LEVEL := 109
const START := 0
const PRICE := 25
const EFFECTS := {
	"origin":["Foundation","Begin here, then follow any of the three branches."],
	"socket":["Rune socket","Learn the connected talent to insert a rune. Sockets cost no talent points."],
	"harvest":["Replenish","Recover 2 mana or Rage per kill."],
	"flask":["Distillation","+10% mana or Rage restored by potions."],
	"reserve":["Second wind","Recover 1 mana or Rage per second while below half."],
	"life":["Vitality","+5 maximum health"],
	"armor":["Tempered steel","+2 percentage points of armor"],
	"force":["Might","+4% personal damage"],
	"haste":["Quick hands","+5% cooldown recovery"],
	"speed":["Light feet","+3% movement speed"],
	"crit":["Precision","+3% chance to deal double damage"],
	"dodge":["Sidestep","+2% chance to evade a hit"],
	"flow":["Focus","+10% mana regeneration and Rage gained"],
	"drain":["Leech","Heal for 2% of personal damage dealt"],
	"minion":["Grave call","+25% minion damage"],
	"regen":["Renewal","Regenerate 0.25 health per second"],
	"heal":["Restoration","+8% healing received"],
	"kill":["Reaping","Recover 1 health per kill"],
	"iron":["Iron Fortress","+50% armor rating, but move 15% slower."],
	"glass":["Glass Cannon","+40% personal damage, but lose 25% maximum health."],
	"blood":["Blood Magic","Pay spell costs with health. Mana is disabled. Costs cannot kill you."],
	"soul":["Soul Harvest","Recover 5% maximum health per kill. Potions are half as effective."],
	"pack":["Pack Leader","Double minion damage at the cost of 30% personal damage."]
}
# Each branch has 33 learnable nodes. Socket IDs follow the 100 talent IDs.
const PATHS := [
	["force",
	 "crit","haste","force",
	 "minion","force","crit","haste","force",
	 "minion","haste","force","crit","force","haste","crit",
	 "minion","force","crit","haste","force","crit","haste","force",
	 "minion","force","crit","force","haste","crit",
	 "pack","force","glass"],
	["life",
	 "armor","regen","dodge",
	 "armor","life","heal","speed","dodge",
	 "armor","life","regen","heal","dodge","life","speed",
	 "armor","life","armor","regen","life","speed","dodge","heal",
	 "life","armor","regen","heal","speed","dodge",
	 "iron","life","dodge"],
	["flow",
	 "harvest","flask","reserve",
	 "kill","harvest","flow","reserve","drain",
	 "kill","flask","harvest","flow","reserve","drain","flow",
	 "kill","harvest","flask","flow","reserve","drain","flask","harvest",
	 "kill","harvest","flask","flow","reserve","drain",
	 "soul","flow","blood"]
]
var nodes: Array[Dictionary] = []
var gems := preload("res://scripts/Gemcraft.gd").new()
var chosen: Array[int] = []
var totals := {}
var start := START
var hero_class := ""

func _init() -> void:
	_add(Vector2.ZERO,-1,"origin",1)
	for sector in BRANCHES.size():
		var angle := -PI/2+sector*TAU/3
		var previous: Array[int] = [START]
		var offset := 0
		for row in WIDTHS.size():
			var line: Array[int] = []
			var width: int = WIDTHS[row]
			for column in width:
				var theta := angle+((column+0.5)/width-0.5)*1.80
				var power := 2 if offset in [2,6,10,14,19,26,31] else 1
				var id := _add(Vector2.from_angle(theta)*(64+row*56),sector,PATHS[sector][offset],power)
				if column:
					_link(id,id-1)
				_link(id,previous[floori((column+0.5)*previous.size()/width)])
				line.append(id)
				offset += 1
			previous = line
	for sector in BRANCHES.size():
		var angle := -PI/2+sector*TAU/3
		for anchor in [4,15,24]:
			var parent: int = 1+sector*33+anchor
			var radius: float = nodes[parent].pos.length()
			var theta := angle+deg_to_rad(55 if anchor==15 else -55)
			_link(parent,_add(Vector2.from_angle(theta)*radius,sector,"socket",0))

func _add(pos: Vector2,sector: int,key: String,power: int) -> int:
	nodes.append({"pos":pos,"sector":sector,"key":key,"links":[],"power":power})
	return nodes.size()-1

func _link(a: int,b: int) -> void:
	nodes[a].links.append(b)
	nodes[b].links.append(a)

func points(level: int) -> int:
	return maxi(0,mini(level,MAX_LEVEL)-9)-chosen.size()

func available(id: int) -> bool:
	if id<0 or id>=TOTAL:
		return false
	if id==start:
		return chosen.is_empty()
	if id in chosen:
		return false
	for other in nodes[id].links:
		if other in chosen:
			return true
	return false

func take(id: int,level: int) -> bool:
	if id<0 or id>=nodes.size() or points(level)<=0 or not available(id):
		return false
	chosen.append(id)
	var node := nodes[id]
	totals[node.key] = count(node.key)+node.power
	return true

func reset() -> bool:
	if gems.backpack.count("")<gems.sockets.size():
		return false
	for id in gems.sockets.keys():
		set_socket(id,"")
	_clear()
	return true

func _clear() -> void:
	chosen.clear()
	totals.clear()
	gems.sockets.clear()

func socket_open(id: int) -> bool:
	return id>=TOTAL and id<nodes.size() and nodes[id].links[0] in chosen

func set_socket(id: int, item: String, source := -1) -> bool:
	if not socket_open(id):
		return false
	if source==-1:
		source = gems.backpack.find(item)
	if source<0 or source>=gems.backpack.size() or gems.backpack[source]!=item:
		return false
	if item.is_empty():
		if not gems.sockets.erase(id):
			return false
		gems.backpack[source] = gems.RUNE
		return true
	if item!=gems.RUNE or gems.sockets.has(id):
		return false
	gems.backpack[source] = ""
	gems.sockets[id] = item
	return true

func trim_to_level(level: int) -> bool:
	var keep := chosen.size()+points(level)
	var path := chosen.slice(0,keep)
	var retained := gems.sockets.duplicate()
	for id in gems.sockets:
		if nodes[id].links[0] not in path:
			retained.erase(id)
	if gems.backpack.count("")<gems.sockets.size()-retained.size():
		return false
	for id in gems.sockets.keys():
		if not retained.has(id):
			set_socket(id,"")
	restore(hero_class,level,path)
	gems.sockets = retained
	return true

func restore(hero: String,level: int,ids: Array) -> bool:
	_clear()
	hero_class = hero
	for id in ids:
		if not id is int or not take(id,level):
			_clear()
			return false
	return true

func count(key: String) -> int:
	return totals.get(key,0)

func rate(key: String,step: float) -> float:
	return 1.0+count(key)*step

func damage(base: float,ally: bool) -> int:
	var factor := rate("minion",0.25)*rate("pack",1.0) if ally else rate("force",0.04)+0.4*count("glass")-0.3*count("pack")
	if not ally and count("crit") and randf()<0.03*count("crit"):
		factor *= 2.0
	# Stochastic rounding preserves small percentage bonuses on one-HP hits.
	var raw := base*factor
	return floori(raw)+int(raw>floorf(raw) and randf()<raw-floorf(raw))

# Each class retains its original skill upgrades alongside the shared passives.
const TRAINING := {
	"Mage":[[START,1],[34,36],[3,7],[2,4]],
	"Warrior":[[START,1,3],[34,36,40],[67,69,73]],
	"Druid":[[START,1,3],[67,69,73],[34,36,40]],
	"Rogue":[[START,1,3],[2,4,7],[67,69,73]],
	"Necromancer":[[START,1,2],[67,69,73],[3,4,7]]
}

func track(id: int) -> int:
	for branch in TRAINING[hero_class].size():
		if id in TRAINING[hero_class][branch]:
			return branch
	return -1

func training(controller,id: int) -> String:
	var branch := track(id)
	if branch<0:
		return ""
	var tier := 0
	for other in chosen:
		if other==id:
			break
		if track(other)==branch:
			tier += 1
	if controller.arena.mage:
		var spells = controller.Catalog
		return spells.BENEFITS[branch] if tier==0 else "+%d damage per hit with %s" % [spells.MASTERY_DAMAGE[branch],spells.MASTERY[branch]]
	var entries: Array = controller.TRAITS if controller.arena.necromancer else controller.Skills.TALENTS
	return entries[branch*3+tier][1].replace("\n"," ")

func sync_training(controller) -> void:
	var ranks: Array[int] = [0,0,0]
	if controller.arena.mage:
		ranks.append(0)
	if controller.arena.necromancer:
		controller.talents.clear()
	for id in chosen:
		var branch := track(id)
		if branch<0:
			continue
		if controller.arena.necromancer:
			controller.talents.append(controller.TRAITS[branch*3+ranks[branch]][0])
		ranks[branch] += 1
	if controller.arena.mage:
		controller.levels.assign(ranks)
	elif controller.arena.necromancer:
		controller.trim_army()
		if controller.knows("Ossuary"):
			for ally in controller.battle.allies:
				ally.expiry = -1.0
	else:
		controller.ranks.assign(ranks)
	if controller.hud.has_method("_update_details"):
		controller.hud._update_details()
