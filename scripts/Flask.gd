extends RefCounted

enum Kind { HEALTH, MANA, RAGE }
const TITLES := ["Health Potion","Mana Potion","Rage Potion"]
var kind: Kind
var amount: float
var percentage: bool
var charges: int

func _init(type: Kind, strength: float, count: int, relative := true) -> void:
	kind = type
	amount = strength
	percentage = relative
	charges = count

func title() -> String:
	return TITLES[kind]

func description() -> String:
	return title()+"   ·   "+effect()

func effect() -> String:
	var resource: String = ["health","mana","Rage"][kind]
	if not percentage:
		return "+%d %s" % [amount,resource]
	return "+%s%% of max %s" % [String.num(amount*100,2).trim_suffix(".0"),resource]

func can_use(arena, ui) -> bool:
	if amount <= 0 or charges <= 0 or arena.life <= 0 or arena.won:
		return false
	match kind:
		Kind.HEALTH: return arena.life < arena.max_life
		Kind.RAGE: return arena.warrior != null and arena.warrior.rage < arena.warrior.MAX_RAGE
		Kind.MANA: return ui.mana < ui.max_mana
	return false

func drink(arena, ui) -> bool:
	if not can_use(arena,ui):
		return false
	match kind:
		Kind.HEALTH: arena.restore_life(amount*arena.max_life if percentage else amount)
		Kind.RAGE: arena.warrior.gain_rage(roundi(amount*arena.warrior.MAX_RAGE if percentage else amount))
		Kind.MANA: ui.mana = minf(ui.max_mana,ui.mana+(amount*ui.max_mana if percentage else amount))
	charges -= 1
	return true
