extends "res://scripts/AutoPickup.gd"

const Gems = preload("res://scripts/Gemcraft.gd")
var color: String

func _init(hue: String, count: int) -> void:
	name = "GemParticles"
	color = hue
	amount = count
	var tint := Gems.tint(color)
	for side in [-1,1]:
		var half := Parts.piece(self,Vector3.UP*side*0.15,Vector3(0.42,0.3,0.42),tint,"point",1.3 if side==1 else 0.45)
		if side<0:
			half.rotation.x = PI
	for i in 3:
		var at := Vector3(0.32,0.19*(i-1),0).rotated(Vector3.UP,i*TAU/3)
		Parts.piece(self,at,Vector3.ONE*0.08,tint.lightened(0.3),"box",2.0).rotation.z = PI/4

func _collect(battle) -> void:
	var hero = battle.hero
	var materials: Dictionary = hero.get_meta("crafting_resources",{})
	var key := Gems.particle(color)
	materials[key] = materials.get(key,0)+amount
	hero.set_meta("crafting_resources",materials)
	battle.arena.show_floating_text(hero,"+%d %s%s" % [amount,key,"s" if amount>1 else ""],Gems.tint(color))
