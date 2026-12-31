extends Node3D

const Parts = preload("res://scripts/Undead.gd")
const REACH := 3.25
var amount: int
var age := 0.0
var collecting := false

func _init(value: int) -> void:
	amount = value
	name = "GoldDrop"
	var coin := Parts.joint(self,Vector3.ZERO)
	coin.rotation.x = PI*0.36
	Parts.piece(coin,Vector3.ZERO,Vector3(0.52,0.10,0.52),Color("ffb320"),"disc",1.15)
	Parts.piece(coin,Vector3.ZERO,Vector3(0.40,0.12,0.40),Color("b9670b"),"disc",0.7)
	var crest := Parts.piece(coin,Vector3.ZERO,Vector3(0.18,0.14,0.18),Color("ffdf67"),"box",1.65)
	crest.rotation.y = PI/4

func advance(battle, dt: float) -> bool:
	age += dt
	rotation.y += dt*2.7
	var hero = battle.hero
	if not collecting:
		position.y = 0.54 + 0.1*sin(age*4.5) + 0.83*sin(PI*minf(1.0,age/0.4))
		if age < 0.4 or battle.flat(position-hero.position).length() > REACH:
			return false
		collecting = battle.clear_path(position,hero.position)
		if not collecting:
			return false
	var target: Vector3 = hero.position+Vector3.UP
	position = position.move_toward(target,dt*13.0)
	if position.distance_to(target)>0.18:
		return false
	hero.gold += amount
	battle.arena.show_floating_text(hero,"+%d gold" % amount,Color("ffda63"))
	battle.arena.get_node("GameUI").request_autosave()
	return true
