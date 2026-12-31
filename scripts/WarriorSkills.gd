extends RefCounted

const MAX_RAGE := 100
const BOOK := {
	"Q":{"title":"Cleave","cost":20,"damage":21,"reach":3.8,"cooldown":1.8,"clip":"Strike","gesture":0.47,"tint":"ffd27b"},
	"E":{"title":"Ground Slam","cost":30,"damage":18,"reach":4.1,"cooldown":3.5,"stun":1.0,"clip":"Channel","gesture":0.63,"tint":"ff9f64"},
	"R":{"title":"Shield Toss","cost":25,"damage":10,"reach":10.0,"cooldown":3.0,"clip":"Guard","gesture":0.49,"tint":"8cdbff"},
	"T":{"title":"Solar Wrath","cost":50,"damage":14,"reach":8.0,"radius":3.5,"cooldown":6.0,"clip":"Channel","gesture":0.77,"tint":"ffe6a1"},
	"M1":{"title":"Sword Strike","cost":0,"gain":5,"damage":8,"reach":2.85,"cooldown":0.43,"clip":"Strike","gesture":0.39,"tint":"e1f1ff"},
	"M2":{"title":"Shield Bash","cost":15,"damage":12,"reach":2.75,"cooldown":2.1,"stun":1.6,"clip":"Guard","gesture":0.38,"tint":"83e4d7"},
	"Rally":{"title":"Battle Cry","cost":0,"gain":20,"reach":4.5,"stun":1.0,"cooldown":10.0,"clip":"Channel","gesture":0.55,"tint":"ffb66d"},
	"Skewer":{"title":"Skewer","cost":15,"damage":23,"reach":6.0,"cooldown":2.4,"clip":"Strike","gesture":0.38,"tint":"8cdaff"},
	"Wind":{"title":"Second Wind","cost":25,"heal":25,"reach":0,"cooldown":12.0,"clip":"Guard","gesture":0.6,"tint":"89edbe"},
	"Whirl":{"title":"Whirlwind","cost":30,"damage":26,"reach":3.6,"refund":3,"cap":15,"cooldown":4.0,"clip":"Strike","gesture":0.55,"tint":"ff935f"},
	"Titan":{"title":"Titan Blow","cost":35,"damage":34,"reach":3.0,"cooldown":5.0,"clip":"Channel","gesture":0.64,"tint":"ffe67c"}
}
const TRACKS := ["Sword","Shield","Fury"]
const TALENTS := [
	["Forged Edge","Sword Strike deals 3 more damage."],
	["Long Reach","Cleave reaches 1 m farther."],
	["Sundering Blow","Cleave deals 8 more damage."],
	["Concussion","Shield Bash stuns for 1 more second."],
	["Iron Rim","Shield Toss deals 4 more damage on each pass."],
	["Aftershock","Ground Slam stuns for 1 more second."],
	["Battle Rhythm","Build 5 more Rage per successful Sword Strike."],
	["Discipline","Spend 5 less Rage on every skill."],
	["High Noon","Solar Wrath deals 5 more damage per pulse."]
]

static func stats(key: String, ranks: Array[int]) -> Dictionary:
	var data: Dictionary = BOOK[key].duplicate()
	match key:
		"M1":
			if ranks[0]>=1: data.damage += 3
			if ranks[2]>=1: data.gain += 5
		"Q":
			if ranks[0]>=2: data.reach += 1.0
			if ranks[0]>=3: data.damage += 8
		"M2":
			if ranks[1]>=1: data.stun += 1.0
		"R":
			if ranks[1]>=2: data.damage += 4
		"E":
			if ranks[1]>=3: data.stun += 1.0
		"T":
			if ranks[2]>=3: data.damage += 5
	if ranks[2]>=2:
		data.cost = maxi(0,data.cost-5)
	return data

static func describe(key: String, data: Dictionary) -> String:
	match key:
		"Q": return "Sweep your sword in a wide arc. All enemies\nin front of you take %d damage." % data.damage
		"E": return "Strike the ground for %d damage and\nstun nearby enemies for %.1f seconds." % [data.damage,data.stun]
		"R": return "Hurl a shield of light. It deals %d damage\non the way out and %d on the way back." % [data.damage,data.damage]
		"T": return "Call down three bursts of sunlight at the\ncursor. Each deals %d damage within %.1f m." % [data.damage,data.radius]
		"M1": return "Strike one enemy for %d damage and gain\n%d Rage on hit. Hold to keep attacking." % [data.damage,data.gain]
		"M2": return "Slam enemies in front of you for %d damage\nand stun them for %.1f seconds." % [data.damage,data.stun]
		"Rally": return "Gain %d Rage and stun enemies around you\nfor %.1f second." % [data.gain,data.stun]
		"Skewer": return "Thrust straight ahead for %d damage to every\nenemy in a narrow line." % data.damage
		"Wind": return "Spend Rage to recover %d health.\nCannot be used at full health." % data.heal
		"Whirl": return "Spin for %d damage all around you. Regain\n%d Rage per enemy hit, up to %d." % [data.damage,data.refund,data.cap]
		"Titan": return "Crush one enemy for %d damage. A stunned\ntarget takes %d damage instead." % [data.damage,data.get("double_damage",data.damage*2)]
	return ""
