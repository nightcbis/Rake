extends RefCounted

# Damage uses the Necromancer encounter's native scale. The book displays HP.
const BOOK := {
	"Q":{"title":"Raise Skeleton","mana":14,"tint":"f6dbab",
		"description":"Summon a fighter near the cursor for 45 seconds.\nNo corpse needed."},
	"E":{"title":"Corpse Explosion","mana":8,"tint":"ff8097",
		"description":"Burst remains near the cursor. Each blast hits\nenemies within 4 metres."},
	"R":{"title":"Plague Storm","mana":18,"tint":"bded72",
		"description":"Send a poisonous cloud toward the cursor.\nInfected enemies spread the plague."},
	"T":{"title":"Lich Form","mana":0,"souls":100,"tint":"74f1d0",
		"description":"For 15 seconds, cast freely, double your army\ncapacity and raise nearby dead automatically."},
	"M1":{"title":"Bone Spear","mana":0,"cooldown":0.4,"tint":"f6dbab"},
	"M2":{"title":"Blood Drain","mana":9,"tint":"ff8097"},
	"Cage":{"title":"Bone Cage","mana":12,"radius":3.0,"stun":2.0,"damage":1,"cooldown":5.0,"tint":"ffdb99"},
	"Archer":{"title":"Raise Archer","mana":18,"cooldown":4.0,"tint":"8cdbff",
		"description":"Summon a ranged skeleton for 45 seconds.\nShares your army limit with other skeletons."},
	"Tap":{"title":"Soul Tap","mana":0,"souls":20,"heal":10,"restore":25,"cooldown":8.0,"tint":"79f1c7"},
	"Rot":{"title":"Grave Rot","mana":15,"radius":3.5,"damage":2,"duration":3.7,"cooldown":6.0,"tint":"c4ef68"},
	"Pact":{"title":"Death Pact","mana":8,"radius":4.0,"damage":5,"heal":15,"cooldown":7.0,"tint":"fe86b4"}
}

static func describe(key: String, scale: int) -> String:
	var data: Dictionary = BOOK[key]
	match key:
		"Cage": return "Trap enemies within %s m for %s seconds\nand deal %d damage to each." % [data.radius,data.stun,data.damage*scale]
		"Tap": return "Spend souls to recover %d health and %d mana.\nUsable even in Lich Form." % [data.heal,data.restore]
		"Rot": return "Infect enemies within %s m for %d damage.\nA nearby corpse doubles the initial hit." % [data.radius,data.damage*scale]
		"Pact": return "Sacrifice the skeleton nearest the cursor.\nDeal %d damage within %s m and heal %d HP." % [data.damage*scale,data.radius,data.heal]
	return data.description
