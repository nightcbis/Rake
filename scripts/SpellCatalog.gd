extends RefCounted

# Recipes, mechanics, visuals and the two UI views share this catalogue.
const ELEMENTS := ["Fire","Earth","Water","Wind"]
const COLORS := [Color("ff976d"), Color("e6c27b"), Color("72d3ff"), Color("cab1ff")]
const KEYS := "QERT"
# Alternate recipes share their spell's level. Space is Blink.
const UNLOCKS := ["Fireball","Fire Shield","Space","Healing Waters","Fire Blast",
	"Wind Gust","Earth Shield","Water Stream","Stone Wall","Inferno","Cataclysm","Tidal Wave","Tempest"]
const SPELLS := {
	"Fire Blast": {
		"keys":["QR"], "element":0, "mana":15, "damage":15, "range":6.0,
		"shape":"Forward cone", "delay":0.28, "clip":"Strike", "speed":0.49,
		"summary":"Ignite a fan of flames in front of you. Every enemy caught in the cone takes one hit.",
		"tip":"Aim down a tunnel to catch a group. The cone widens as it travels."
	},
	"Fireball": {
		"keys":["QQ"], "element":0, "mana":20, "damage":25, "range":10.0, "radius":3.2,
		"shape":"Blast radius", "clip":"Strike", "speed":0.65,
		"summary":"Launch a blazing orb. It explodes at the aimed point after 0.30–0.57 seconds of flight.",
		"tip":"Lead moving enemies. The blast hits every foe within reach of the impact."
	},
	"Fire Shield": {
		"keys":["EQ"], "element":0, "mana":20, "damage":0, "range":0.0, "reduction":0.5, "hit_penalty":3.0,
		"shape":"Self ward", "clip":"Guard", "speed":0.78,
		"summary":"Wrap yourself in flame for 60 seconds. Incoming hits deal half damage.",
		"tip":"Each hit removes 3 seconds from the timer. Cast again to refresh the shield."
	},
	"Inferno": {
		"keys":["QT"], "element":0, "mana":30, "damage":9, "range":9.0, "radius":2.8,
		"shape":"Burning ground", "delay":0.22, "ticks":5, "interval":0.6, "clip":"Channel", "speed":1.1,
		"summary":"Raise a rolling circle of fire. Five pulses burn any enemies standing inside it.",
		"tip":"Cast at a choke point and use a wall to keep enemies inside."
	},
	"Earth Shield": {
		"keys":["EE"], "element":1, "mana":10, "damage":0, "range":0.0, "heal":2, "blocks":1,
		"shape":"Self ward", "clip":"Guard", "speed":0.89,
		"summary":"Heal immediately and surround yourself with orbiting stones that absorb incoming hits.",
		"tip":"Lasts up to 15 seconds or until all hits are absorbed. Cast again to refresh the ward."
	},
	"Stone Wall": {
		"keys":["ER"], "element":1, "mana":15, "damage":0, "range":8.0, "width":6.4,
		"shape":"Barrier", "clip":"Guard", "speed":0.72,
		"summary":"Raise a ridge perpendicular to your aim. Enemies across it cannot approach or strike through it.",
		"tip":"Place it between yourself and a pursuer. You and your spells can cross it."
	},
	"Cataclysm": {
		"keys":["ET"], "element":1, "mana":28, "damage":24, "range":8.0, "radius":3.3,
		"shape":"Ground rupture", "delay":0.38, "stun":1.6, "clip":"Strike", "speed":0.98,
		"summary":"Fracture the ground and drive a crown of stone spikes through every foe in the circle.",
		"tip":"The spikes briefly stun survivors, giving you time to reposition."
	},
	"Healing Waters": {
		"keys":["RR"], "element":2, "mana":15, "damage":0, "range":0.0, "heal_fraction":0.25,
		"shape":"Self heal", "clip":"Channel", "speed":0.82,
		"summary":"Draw water around you to instantly restore 25% of your maximum health.",
		"tip":"You can aim anywhere. At full life the spell stays ready and costs no mana."
	},
	"Water Stream": {
		"keys":["RQ"], "element":2, "mana":8, "damage":8, "range":10.0, "radius":2.0,
		"shape":"Splash radius", "delay":0.34, "clip":"Channel", "speed":0.9,
		"summary":"Send a jet from your palm to a fixed target. The splash damages nearby foes once.",
		"tip":"A low-cost way to finish weakened targets. The jet stays connected to your hand as you move."
	},
	"Tidal Wave": {
		"keys":["RE"], "element":2, "mana":24, "damage":20, "range":9.0, "width":5.2, "push":2.4,
		"shape":"Moving front", "clip":"Guard", "speed":1.02,
		"summary":"Sweep a broad wave forward. Each enemy it passes takes one hit and is pushed away.",
		"tip":"Use this to clear space in a crowd. The wave travels its full range in the aimed direction."
	},
	"Wind Gust": {
		"keys":["TT","RT","TE"], "element":3, "mana":5, "damage":5, "range":9.0, "radius":1.5,
		"shape":"Moving vortex", "stun":1.5, "clip":"Channel", "speed":0.61,
		"summary":"A travelling whirlwind catches enemies along its path. Each takes one hit and is stunned.",
		"tip":"Aim past your enemies to interrupt several attacks with a single cast."
	},
	"Tempest": {
		"keys":["TR"], "element":3, "mana":26, "damage":11, "range":10.0, "radius":3.0,
		"shape":"Lightning field", "delay":0.22, "ticks":3, "interval":0.53, "stun":0.45, "clip":"Channel", "speed":1.23,
		"summary":"Call down three lightning strikes. Each strike damages and briefly stuns enemies in the field.",
		"tip":"Strike a packed group to keep them from advancing between bolts."
	}
}
const MASTERY := ["Inferno","Cataclysm","Tidal Wave","Tempest"]
const MASTERY_DAMAGE := [2,6,5,3]
const BENEFITS := ["+5 damage to Fire Blast and Fireball", "Earth Shield blocks an extra hit", "Water Stream deals 5 more damage", "Wind Gust stuns for 1 more second"]

static func for_chain(keys: String) -> String:
	if keys.length() != 2:
		return ""
	for spell in SPELLS:
		if keys in SPELLS[spell]["keys"]:
			return spell
	return ""

static func stats(spell: String, levels: Array[int]) -> Dictionary:
	var data: Dictionary = SPELLS[spell].duplicate()
	if levels[data.element] > 0:
		match spell:
			"Fire Blast","Fireball","Water Stream": data.damage += 5
			"Earth Shield": data.blocks += 1
			"Wind Gust": data.stun += 1.0
	if levels[data.element] >= 2 and spell in MASTERY:
		data.damage += MASTERY_DAMAGE[data.element]
	return data
