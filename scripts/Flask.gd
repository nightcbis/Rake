extends RefCounted

enum Kind { HEALTH, MANA, RAGE }
const STRENGTH := [0.75, 0.75, 0.25]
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
		Kind.MANA: return not ui.blood_magic() and ui.mana < ui.max_mana
	return false

func drink(arena, ui) -> bool:
	if not can_use(arena,ui):
		return false
	var strength: float = amount*arena.player.passives.rate("soul",-0.5)
	if kind!=Kind.HEALTH:
		strength *= arena.player.passives.rate("flask",0.1)
	match kind:
		Kind.HEALTH: arena.restore_life(strength*arena.max_life if percentage else strength)
		Kind.RAGE: arena.warrior.gain_rage(roundi(strength*arena.warrior.MAX_RAGE if percentage else strength))
		Kind.MANA: ui.mana = minf(ui.max_mana,ui.mana+(strength*ui.max_mana if percentage else strength))
	charges -= 1
	return true
