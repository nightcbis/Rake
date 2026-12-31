extends RefCounted

# The controller, dock and skill guide all use the same numbers.
const BOOK := {
	"Q":{"title":"Fan of Knives","mana":10,"damage":13,"reach":9.0,"cooldown":2.6,
		"clip":"Channel","gesture":0.44,"speed":19.0,"tint":"ffce80"},
	"E":{"title":"Blade Dance","mana":12,"damage":9,"reach":2.9,"cooldown":3.0,
		"clip":"Strike","gesture":0.60,"tint":"ff9376"},
	"R":{"title":"Venom Dart","mana":10,"damage":6,"reach":11.0,"cooldown":4.0,
		"clip":"Channel","gesture":0.4,"speed":22.0,"tick":4,"tint":"bada72"},
	"T":{"title":"Execution","mana":15,"damage":20,"reach":3.0,"cooldown":5.0,
		"clip":"Guard","gesture":0.48,"tint":"ff7186"},
	"M1":{"title":"Quick Slash","mana":0,"damage":9,"reach":2.55,"cooldown":0.34,
		"clip":"Strike","gesture":0.30,"tint":"ffdea4"},
	"M2":{"title":"Piercing Knife","mana":0,"damage":8,"reach":11.0,"cooldown":0.52,
		"clip":"Strike","gesture":0.36,"speed":24.0,"tint":"aee2ee"},
	"Smoke":{"title":"Smoke Bomb","damage":0,"mana":12,"reach":3.5,"cooldown":10.0,"stun":1.0,"dodge":2.0,
		"clip":"Guard","gesture":0.38,"tint":"c5bafa"},
	"Ricochet":{"title":"Ricochet","mana":13,"damage":16,"reach":9.0,"jumps":3,"radius":4.5,"cooldown":3.2,
		"clip":"Strike","gesture":0.43,"tint":"87dfff"},
	"Venom":{"title":"Venom Flask","mana":15,"damage":6,"tick":4,"reach":9.0,"radius":3.2,"cooldown":5.0,
		"clip":"Channel","gesture":0.5,"tint":"b5f06d"},
	"Siphon":{"title":"Siphon Blade","mana":0,"damage":15,"restore":12,"reach":3.0,"cooldown":4.0,
		"clip":"Strike","gesture":0.34,"tint":"72e4de"},
	"Detonate":{"title":"Venom Burst","mana":9,"damage":21,"reach":10.0,"cooldown":4.0,
		"clip":"Channel","gesture":0.45,"tint":"ff7fb8"}
}
const TRACKS := ["Blades","Throwing","Venom"]
const TALENTS := [
	["Sharp Edge","+3 damage with Quick Slash."],
	["Whirlwind","+3 damage per Blade Dance swing."],
	["Finishing Blow","+5 base damage with Execution."],
	["Steel Tips","+3 damage with Piercing Knife."],
	["Wide Fan","Throw seven knives instead of five."],
	["Razor Step","Dash deals 9 damage instead of 4."],
	["Potent Venom","+2 damage per poison tick."],
	["Light Fingers","Skills cost 3 less mana."],
	["Swift Hands","Reduce attack cooldowns by 20%."]
]

static func stats(key: String, ranks: Array[int]) -> Dictionary:
	var data: Dictionary = BOOK[key].duplicate()
	match key:
		"M1":
			if ranks[0]>=1: data.damage += 3
		"E":
			if ranks[0]>=2: data.damage += 3
		"T":
			if ranks[0]>=3: data.damage += 5
		"M2":
			if ranks[1]>=1: data.damage += 3
		"Q": data.count = 7 if ranks[1]>=2 else 5
		"R","Venom":
			if ranks[2]>=1: data.tick += 2
	if ranks[2]>=2:
		data.mana = maxi(0,data.mana-3)
	if ranks[2]>=3:
		data.cooldown *= 0.8
	return data

static func describe(key: String, data: Dictionary) -> String:
	match key:
		"Q": return "Throw %d knives in a fan. Each enemy takes\n%d damage once, even if several blades hit." % [data.count,data.damage]
		"E": return "Spin twice for %d damage per swing.\nMove to catch enemies on the second turn." % data.damage
		"R": return "Hit the first enemy for %d damage, then\ndeal %d poison damage four times." % [data.damage,data.tick]
		"T": return "Cross your blades for %d damage. At half\nhealth or less, the target takes %d instead." % [data.damage,data.get("double_damage",data.damage*2)]
		"M1": return "Slash for %d damage in a wide arc\nin front of you. Costs no mana." % data.damage
		"M2": return "Throw a blade through every enemy in\nits path for %d damage each. Costs no mana." % data.damage
		"Smoke":
			if data.damage:
				return "Deal %d damage and stun for %.1f s.\nEvade incoming hits for %.1f s." % [data.damage,data.stun,data.dodge]
			return "Stun nearby enemies for %.1f second and\nevade incoming attacks for %.1f seconds." % [data.stun,data.dodge]
		"Ricochet": return "Bounce a knife between up to %d enemies.\nEach takes %d damage once." % [data.jumps+1,data.damage]
		"Venom": return "Splash a %s m area for %d damage, then deal\n%d poison damage four times to each enemy." % [data.radius,data.damage,data.tick]
		"Siphon": return "Stab one enemy for %d damage and\nrestore %d mana on a successful hit." % [data.damage,data.restore]
		"Detonate": return "Deal %d damage to one target and consume\nits poison to deal all remaining ticks now." % data.damage
	return ""
