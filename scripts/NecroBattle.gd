extends Node3D

const Undead = preload("res://scripts/Undead.gd")
const UP := Vector3.UP
const REVENANT = preload("res://assets/models/revenant-game.glb")

class Fighter:
	var kind: String
	var body: Node3D
	var bar: ProgressBar
	var anim: AnimationPlayer
	var hp: int
	var maximum: int
	var delay := 0.0
	var plague := 0.0
	var plague_tick := 0.0
	var expiry := -1.0
	var alert := false
	var ranged := false

	func _init(model: Node3D, role: String, health: int):
		body = model
		kind = role
		hp = health
		maximum = health
		ranged = role == "Archer"

var master
var arena
var hero: Node3D
var boss: Fighter
var enemies: Array[Fighter] = []
var allies: Array[Fighter] = []
var corpses: Array[Node3D] = []
var loot: Array[Dictionary] = []
var guardians_defeated := 0

func start(controller) -> void:
	master = controller
	arena = master.arena
	hero = arena.player
	arena.guardian_max_life = 10
	arena.enemy_life = arena.guardian_max_life
	arena.enemy_bar.max_value = arena.guardian_max_life
	arena.enemy_bar.size.y = 8
	arena._refresh()
	for mob in arena.extra_mobs:
		_enemy(mob)
	_guard()

func _bar(unit: Fighter, friendly: bool) -> void:
	var bar := arena.enemy_bar.duplicate() as ProgressBar
	arena.get_node("HUD").add_child(bar)
	bar.size = Vector2(57,6)
	bar.max_value = unit.maximum
	bar.value = unit.hp
	bar.hide()
	if friendly:
		var fill := bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
		fill.bg_color = Color("57e3b2")
		bar.add_theme_stylebox_override("fill", fill)
	unit.bar = bar

func _enemy(model: Node3D, guardian := false) -> Fighter:
	var unit := Fighter.new(model, "Guardian" if guardian else "Thrall", arena.enemy_life if guardian else 3)
	unit.anim = model.find_child("AnimationPlayer", true, false)
	unit.delay = 1.6 if arena.intro else 0.54
	unit.anim.play("Idle")
	if not guardian:
		model.scale = Vector3.ONE*0.81
		_bar(unit, false)
	enemies.append(unit)
	return unit

func _guard() -> void:
	boss = _enemy(arena.foe, true)
	# Each seal has a pair of flanking sentries for spreading and area spells.
	for side in [-1,1]:
		var add := REVENANT.instantiate() as Node3D
		add_child(add)
		add.position = arena.foe.position + Vector3(side*1.94,0,0.72)
		_enemy(add)

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	for unit in enemies + allies:
		if unit == boss:
			continue
		var point: Vector3 = unit.body.position + UP*2.04
		var bar: ProgressBar = unit.bar
		bar.visible = not camera.is_position_behind(point) and hero.position.distance_to(point) < 15.0
		if bar.visible:
			bar.position = camera.unproject_position(point)-bar.size*0.5

func flat(p: Vector3) -> Vector3:
	return p.slide(UP)

func clear_path(a: Vector3, b: Vector3) -> bool:
	if a.distance_squared_to(b) < 0.005:
		return true
	var query := PhysicsRayQueryParameters3D.create(flat(a)+UP, flat(b)+UP, 1, [hero.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func nearest(point: Vector3, radius: float, from_hero := true) -> Fighter:
	var best: Fighter
	for unit in enemies:
		var d := flat(point-unit.body.position).length()
		if d <= radius and clear_path(hero.position if from_hero else point, unit.body.position):
			radius = d
			best = unit
	return best

func nearby(point: Vector3, radius: float) -> Array[Fighter]:
	var result: Array[Fighter] = []
	for unit in enemies:
		if flat(point-unit.body.position).length() <= radius and clear_path(point, unit.body.position):
			result.append(unit)
	return result

func summon(role: String, at: Vector3) -> Fighter:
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
	var unit := Fighter.new(model, role, 4)
	if not master.knows("Ossuary"):
		unit.expiry = 45.0
	unit.delay = 0.4
	_bar(unit, true)
	allies.append(unit)
	master.effect("Rise", at, at, 0.83)
	return unit

func lose_ally(unit: Fighter) -> void:
	if not allies.has(unit):
		return
	allies.erase(unit)
	unit.bar.queue_free()
	unit.hp = 0
	unit.body.fall()
	master.effect("Ash", unit.body.position, unit.body.position, 0.76)

func hurt(unit: Fighter, amount: int) -> void:
	if not unit or unit.hp <= 0 or not enemies.has(unit):
		return
	var actual := mini(unit.hp, amount)
	unit.hp -= actual
	unit.alert = true
	var p := unit.body.position
	if unit == boss:
		arena.hit_guardian(actual*10)
		master.collect(actual*3)
	else:
		unit.bar.value = unit.hp
		arena._show_damage(unit.body, actual*10, Color.YELLOW)
		unit.anim.play("Fall" if unit.hp == 0 else "Stagger", 0.065)
	unit.delay = maxf(unit.delay, 0.27)
	if unit.hp > 0:
		return
	enemies.erase(unit)
	if unit == boss:
		guardians_defeated += 1
		boss = null
	else:
		unit.bar.queue_free()
		unit.body.create_tween().tween_property(unit.body, "position:y", -2.0, 0.6).set_delay(1.48)
		unit.body.create_tween().tween_callback(unit.body.queue_free).set_delay(2.2)
	_drop(p, 18 if unit.kind == "Guardian" else 12)
	if unit.plague > 0 and master.knows("Rupture"):
		master.effect("Rupture", p, p, 0.6)
		for other in nearby(p, 3.2):
			hurt(other, 2)

func _drop(p: Vector3, amount: int) -> void:
	var bones := Undead.joint(self, flat(p))
	corpses.append(bones)
	Undead.skull(bones, UP*0.21).rotation = Vector3(-0.74,0.38,0.12)
	for i in 4:
		var bone := Vector3(cos(i*2.1),0,sin(i*2.1))*0.48
		Undead.rod(bones, bone+UP*0.11, -bone*0.7+UP*0.09, 0.078, Undead.IVORY)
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
				master.raise_skeleton(corpse.position)
				consume(corpse)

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
		hurt(unit, 1)

func _move(unit: Fighter, goal: Vector3, amount: float) -> void:
	var model := unit.body
	var offset := flat(goal-model.position)
	for other in allies if unit in allies else enemies:
		if other == unit:
			continue
		var away := flat(model.position-other.body.position)
		if away.length_squared() < 0.77:
			offset += away.normalized()*(0.89-away.length())*2.7
	if offset.is_zero_approx():
		return
	var step := offset.normalized()*minf(amount, offset.length())
	if clear_path(model.position, model.position + step.normalized()*0.43):
		model.position += step
	model.rotation.y = atan2(-step.x,-step.z)

func _ally(unit: Fighter, index: int, dt: float) -> void:
	var model := unit.body as Undead
	if unit.expiry >= 0:
		unit.expiry -= dt
		if unit.expiry <= 0:
			lose_ally(unit)
			return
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
			hurt(prey, 1)

func _enemy_turn(unit: Fighter, dt: float) -> void:
	if unit.plague > 0.0:
		_disease(unit,dt)
	if unit.hp <= 0 or unit.delay > 0.0:
		return
	var p := unit.body.position
	var goal := hero.position
	var distance := flat(goal-p).length()
	if distance > (13.5 if unit.alert else 8.4) or not clear_path(p,goal):
		unit.anim.play("Idle",0.15)
		return
	unit.alert = true
	var victim: Fighter
	for ally in allies:
		var d := p.distance_to(ally.body.position)
		if d < distance and clear_path(p,ally.body.position):
			victim = ally
			goal = ally.body.position
			distance = d
	if distance > 1.59:
		_move(unit, goal, dt*(2.27 if unit == boss else 2.01))
		unit.anim.play("Stride",0.15)
	else:
		if flat(goal-p).length_squared() > 0.001:
			unit.body.look_at(flat(goal))
		unit.anim.play("Strike",0.08)
		unit.anim.seek(0)
		unit.delay = 1.39 if unit == boss else 1.87
		if unit.plague > 0 and master.knows("Wither"):
			unit.delay *= 2.0
		if victim:
			victim.hp -= 1
			victim.bar.value = victim.hp
			if victim.hp <= 0:
				lose_ally(victim)
		elif hero.position.y < 0.7:
			master.take_hit()

func advance(dt: float) -> void:
	if arena.guarding and not boss:
		_guard()
	elif not arena.guarding and boss:
		enemies.erase(boss)
		boss = null
	_harvest(dt)
	for unit in enemies.duplicate():
		unit.delay -= dt
		_enemy_turn(unit, dt)
		if arena.life <= 0:
			return
	for unit in allies.duplicate():
		unit.delay -= dt
		_ally(unit, allies.find(unit), dt)
