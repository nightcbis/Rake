extends "res://scripts/AutoPickup.gd"

func _init(value: int) -> void:
	amount = value
	name = "GoldDrop"
	var coin := Parts.joint(self,Vector3.ZERO)
	coin.rotation.x = PI*0.36
	Parts.piece(coin,Vector3.ZERO,Vector3(0.52,0.10,0.52),Color("ffb320"),"disc",1.15)
	Parts.piece(coin,Vector3.ZERO,Vector3(0.40,0.12,0.40),Color("b9670b"),"disc",0.7)
	var crest := Parts.piece(coin,Vector3.ZERO,Vector3(0.18,0.14,0.18),Color("ffdf67"),"box",1.65)
	crest.rotation.y = PI/4

func _collect(battle) -> void:
	var hero = battle.hero
	hero.gold += amount
	battle.arena.show_floating_text(hero,"+%d gold" % amount,Color("ffda63"))
