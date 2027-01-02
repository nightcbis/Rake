extends "res://scripts/Encounter.gd"

const Undead = preload("res://scripts/Undead.gd")
const CORPSE_RANGE := 10.0
const SKELETON_DAMAGE := 1.1
var corpses: Array[Node3D] = []
var loot: Array[Dictionary] = []

func nearest_corpse(aim: Vector3) -> Node3D:
	var chosen: Node3D
	var best := INF
	var start := flat(hero.position)
	for corpse in corpses:
		var distance := aim.distance_squared_to(corpse.position)
		if distance >= best or start.distance_squared_to(corpse.position) > CORPSE_RANGE*CORPSE_RANGE:
			continue
		if clear_path(start,corpse.position):
			chosen = corpse
			best = distance
	return chosen

func summon(role: String, at: Vector3, raise_bonus := 0) -> Fighter:
	if allies.size() >= master.capacity():
		return null
	var model := Undead.new()
	add_child(model)
	model.build(role)
	model.position = flat(at)
	if not clear_path(hero.position, model.position):
		model.position = flat(hero.position)
	model.body.scale *= 0.06
	model.create_tween().tween_property(model.body, "scale", model.body.scale/0.06, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var unit := Fighter.new(model,role,40)
	unit.raise_bonus = raise_bonus
	unit.delay = 0.4
	_bar(unit, true)
	allies.append(unit)
	master.effect("Rise", at, at, 0.83)
	return unit

func _on_boss_hit(before: int, damage: int) -> void:
	# Award three souls for each ten HP removed, including partial hits across attacks.
	master.collect(3*(ceili(before/10.0)-ceili((before-damage)/10.0)))

func _on_kill(unit: Fighter, p: Vector3) -> void:
	_drop(p, 18 if unit.kind == "Guardian" else 12)
	if unit.plague > 0 and master.knows("Rupture"):
		master.effect("Rupture", p, p, 0.6)
		for other in nearby(p, 3.2):
			hurt(other, 20)

func _drop(p: Vector3, amount: int) -> void:
	_make_corpse(p)
	_make_soul(p,amount)

func _make_corpse(p: Vector3) -> void:
	var bones := Undead.joint(self, flat(p))
	corpses.append(bones)
	Undead.skull(bones, UP*0.21).rotation = Vector3(-0.74,0.38,0.12)
	for i in 4:
		var bone := Vector3(cos(i*2.1),0,sin(i*2.1))*0.48
		Undead.rod(bones, bone+UP*0.11, -bone*0.7+UP*0.09, 0.078, Undead.IVORY)

func _make_soul(p: Vector3, amount: int) -> void:
	var orb := Undead.joint(self, flat(p)+UP*0.48)
	Undead.piece(orb, Vector3.ZERO, Vector3(0.21,0.33,0.21), Undead.MINT, "round", 4.5)
	var light := OmniLight3D.new()
	orb.add_child(light)
	light.light_color = Undead.MINT
	light.light_energy = 1.65
	light.omni_range = 1.8
	loot.append({"orb": orb, "value": amount, "age": 0.0})

func consume(body: Node3D) -> void:
	corpses.erase(body)
	body.queue_free()

func _harvest(dt: float) -> void:
	for drop in loot.duplicate():
		drop.age += dt
		var orb: Node3D = drop.orb
		var goal := hero.position+UP*1.26
		if drop.age < 0.43 or orb.position.distance_to(goal) > 8.5:
			orb.position.y = 0.84+0.27*sin(drop.age*4.0)
		else:
			orb.position = orb.position.move_toward(goal, dt*12.0)
			if orb.position.distance_to(goal) < 0.25:
				master.collect(drop.value)
				orb.queue_free()
				loot.erase(drop)
	if master.lich_time > 0:
		for corpse in corpses.duplicate():
			if allies.size() >= master.capacity():
				break
			if hero.position.distance_to(corpse.position) < 8.5 and clear_path(hero.position, corpse.position):
				master.raise_from_corpse(corpse)

func infect(unit: Fighter, seconds: float) -> void:
	if unit.hp <= 0 or unit.plague > 0:
		return
	unit.plague = seconds
	unit.plague_tick = 0.83
	master.effect("Blight", unit.body.position, unit.body.position, seconds, unit.body)

func _disease(unit: Fighter, dt: float) -> void:
	unit.plague -= dt
	unit.plague_tick -= dt
	if unit.plague_tick <= 0:
		unit.plague_tick += 0.9
		for other in nearby(unit.body.position, 4.8 if master.knows("Contagion") else 3.3):
			if other != unit:
				infect(other, 3.7)
		hurt(unit, 10)

func _ally(unit: Fighter, index: int, dt: float) -> void:
	var model := unit.body as Undead
	var home := flat(hero.position)
	var angle := index*2.4+0.6
	var formation := home + Vector3(cos(angle),0,sin(angle))*(1.55+0.19*index)
	if not clear_path(home, formation):
		formation = home
	if model.position.distance_to(home) > 10 or not clear_path(home,model.position):
		model.position = formation
	var prey := nearest(model.position, 8.5, false)
	var goal := formation
	var reach := 0.36
	if prey and prey.body.position.distance_to(home) < 9.5:
		goal = prey.body.position
		reach = 6.0 if unit.ranged else 1.47
	else:
		prey = null
	model.walking = model.position.distance_to(goal) > reach
	if model.walking:
		_move(unit, goal, dt*7.1)
	elif prey:
		if flat(goal-model.position).length_squared() > 0.001:
			model.look_at(goal)
		if unit.delay <= 0:
			unit.delay = 1.32 if unit.ranged else 1.14
			model.swing = 0.43
			if unit.ranged:
				master.effect("Arrow", model.position+UP*1.3, goal+UP*1.04, 0.23)
			hurt(prey,SKELETON_DAMAGE*(1.0+unit.raise_bonus/100.0),true)

func _attack_interval(unit: Fighter) -> float:
	return 2.0 if unit.plague > 0 and master.knows("Wither") else 1.0

func _enemy_turn(unit: Enemy, dt: float) -> void:
	if unit.plague > 0.0:
		_disease(unit,dt)
	super._enemy_turn(unit,dt)

func advance(dt: float) -> void:
	_harvest(dt)
	super.advance(dt)
	if arena.life <= 0:
		return
	for unit in allies.duplicate():
		unit.delay -= dt
		_ally(unit, allies.find(unit), dt)
