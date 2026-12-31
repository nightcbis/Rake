extends RefCounted

const BOOK := {
	"Q":{"id":"Wolf","title":"Wolf Form","mana":0,"cooldown":0.85,"reach":0,"tint":"aee0ff"},
	"E":{"id":"Bloom","title":"Regrowth","mana":20,"cooldown":10.0,"reach":0,"heal":20,"tint":"90ef98"},
	"R":{"id":"Bark","title":"Barkskin","mana":15,"cooldown":15.0,"reach":0,"duration":8,"heal":0,"tint":"f1bf73"},
	"T":{"id":"Moon","title":"Moonfall","mana":30,"cooldown":12.0,"reach":12.0,"damage":18,"radius":3.8,"tint":"c6c2ff"},
	"M1":{"id":"Thorn","title":"Thorn Dart","mana":0,"cooldown":0.4,"reach":12.0,"damage":10,"tint":"cbec78"},
	"M2":{"id":"Roots","title":"Entangle","mana":12,"cooldown":5.0,"reach":10.0,"damage":12,"radius":3.0,"stun":2.5,"tint":"72e3c2"},
	"Briar":{"id":"Briar","title":"Briar Lash","mana":9,"cooldown":3.5,"reach":4.5,"damage":14,"stun":1.8,"tint":"aee865"},
	"Storm":{"id":"Storm","title":"Storm Bolt","mana":13,"cooldown":3.0,"reach":11.0,"damage":22,"tint":"a7bcff"},
	"Howl":{"id":"Howl","title":"Wild Howl","mana":0,"cooldown":12.0,"reach":0,"restore":18,"tint":"82e0d9"},
	"Sun":{"id":"Sun","title":"Sunbeam","mana":16,"cooldown":5.0,"reach":10.0,"damage":19,"heal":4,"cap":16,"tint":"ffce68"},
	"Hail":{"id":"Hail","title":"Frostfall","mana":24,"cooldown":9.0,"reach":10.0,"radius":3.25,"damage":10,"stun":0.3,"tint":"92e4ff"}
}
# Both forms share the same cooldown slots. Changing form never clears a timer.
const WOLF := {
	"Q":{"id":"Human","title":"Human Form"},
	"M1":{"id":"Fang","title":"Fang","heal":0,"damage":13,"reach":2.6,"cooldown":0.31},
	"M2":{"id":"Rend","title":"Rend","damage":22,"reach":3.25,"heal":5}
}
const TRACKS := ["The Hunt","Moonlight","Old Growth"]
const TALENTS := [
	["Barbs and Fangs","Thorn Dart and Fang deal 3 more damage."],
	["Predator","Bound deals 8 more damage when you land."],
	["Blood Scent","Rend heals 10 HP on a hit. Fang deals 5 more damage."],
	["Deep Roots","Entangle holds enemies for 1 extra second."],
	["Twilight","Entangle and Rend cost 6 less mana."],
	["Full Moon","Each Moonfall strike deals 8 more damage."],
	["Green Sap","Regrowth restores 10 more HP."],
	["Ironbark","Barkskin lasts 4 seconds longer."],
	["Spring Rain","Regrowth costs 10 less mana and recharges in 7 seconds."]
]

static func stats(key: String, ranks: Array[int], wolf := false) -> Dictionary:
	var data: Dictionary = BOOK[key].duplicate()
	if wolf and WOLF.has(key):
		data.merge(WOLF[key],true)
	if key=="M1" and ranks[0]>=1:
		data.damage += 3
	if key=="M2" and ranks[1]>=2:
		data.mana -= 6
	match data.id:
		"Fang":
			if ranks[0]>=3:
				data.damage += 5
		"Rend":
			if ranks[0]>=3:
				data.heal = 10
		"Roots":
			if ranks[1]>=1:
				data.stun += 1.0
		"Moon":
			if ranks[1]>=3:
				data.damage += 8
		"Bloom":
			if ranks[2]>=1:
				data.heal += 10
			if ranks[2]>=3:
				data.mana = 10
				data.cooldown = 7.0
		"Bark":
			if ranks[2]>=2:
				data.duration += 4
	return data

static func describe(_key: String, data: Dictionary) -> String:
	match data.id:
		"Wolf": return "Move 25% faster and fight with Fang and Rend.\nUse again to return to human form."
		"Human": return "Return to ranged combat with Thorn Dart\nand Entangle. Keep your health and mana."
		"Thorn": return "Shoot a thorn for %d damage to the first enemy\nin its path. Hold to fire repeatedly." % data.damage
		"Fang":
			if data.heal>0:
				return "Bite for %d damage and restore %d HP.\nHold to keep biting." % [data.damage,data.heal]
			return "Bite one enemy in front of you for %d damage.\nHold to keep biting." % data.damage
		"Roots": return "Deal %d damage in a 3 m circle. Vines stop\nenemies from moving or attacking for %s s." % [data.damage,data.stun]
		"Rend": return "Claw all enemies in front of you for %d damage.\nRestore %d HP once if the attack hits." % [data.damage,data.heal]
		"Bloom": return "Heal yourself for %d HP in either form.\nCannot be used at full health." % data.heal
		"Bark":
			if data.heal>0:
				return "Heal %d HP and take 75%% less damage\nfor %d seconds in either form." % [data.heal,data.duration]
			return "Take 50%% less damage for %d seconds.\nProtection persists when you change form." % data.duration
		"Moon": return "Call down three beams of moonlight. Each hits\nfor %d damage within %s m of the target." % [data.damage,data.radius]
		"Briar": return "Whip a cone of thorns for %d damage and\nroot enemies for %.1f seconds." % [data.damage,data.stun]
		"Storm": return "Strike one enemy with lightning for %d damage.\nRooted or stunned targets take %d instead." % [data.damage,data.get("double_damage",data.damage*2)]
		"Howl": return "Restore %d mana and immediately refresh\nBound, even in wolf form." % data.restore
		"Sun": return "Burn enemies in a line for %d damage. Heal\n%d HP per enemy hit, up to %d HP." % [data.damage,data.heal,data.cap]
		"Hail": return "Rain down four waves of ice. Each wave deals\n%d damage and freezes enemies for %.1f s." % [data.damage,data.stun]
	return ""
