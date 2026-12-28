extends Node3D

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
	var stun := 0.0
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
var hp_scale := 10
var barrier: Callable
var guardians_defeated := 0
# Each entry is one level. The Mage substitutes its longer list of recipes.
var unlocks := ["M1","M2","Space","Q","E","R","T"]
var xp_per_level := 100
const ENEMY_XP := 20
const GUARDIAN_XP := 60
var level := 1
var xp := 0

func level_for(key: String) -> int:
	# All classes have a basic attack, including the Mage alongside Fireball.
	return 1 if key=="M1" else unlocks.find(key)+1

func unlocked(key: String) -> bool:
	var required := level_for(key)
	return required > 0 and required <= level

func _award_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_per_level and level < unlocks.size():
		xp -= xp_per_level
		level += 1
	if level == unlocks.size():
		xp = 0

func start(controller, health := 10, damage_scale := 10) -> void:
	hp_scale = damage_scale
	master = controller
	arena = master.arena
	hero = arena.player
	arena.guardian_max_life = health
	arena.enemy_life = arena.guardian_max_life
	arena.enemy_bar.max_value = arena.guardian_max_life
	arena.enemy_bar.size.y = 8
	arena._refresh()
	if not arena.resume.is_empty():
		return # RunSave rebuilds the surviving enemies, including any previous groups.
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
	var unit := Fighter.new(model, "Guardian" if guardian else "Thrall", arena.enemy_life if guardian else 30 / hp_scale)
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

func aim_at(pointer: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var target = Plane(UP,0).intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
	var best := 30.0
	for unit in enemies:
		var feet := camera.unproject_position(unit.body.global_position)
		var head := camera.unproject_position(unit.body.global_position+UP*1.95)
		var d := pointer.distance_to(Geometry2D.get_closest_point_to_segment(pointer,feet,head))
		if d < best:
			best = d
			target = unit.body.position
	return target if target!=null else hero.position-hero.hero_model.global_basis.z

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
		arena.hit_guardian(actual*hp_scale, actual)
		_on_boss_hit(actual)
	else:
		unit.bar.value = unit.hp
		arena._show_damage(unit.body, actual*hp_scale, Color.YELLOW)
		unit.anim.play("Fall" if unit.hp == 0 else "Stagger", 0.065)
	unit.delay = maxf(unit.delay, 0.27)
	if unit.hp > 0:
		return
	enemies.erase(unit)
	# Count a defeat once, including kills made by minions and lingering effects.
	_award_xp(GUARDIAN_XP if unit==boss else ENEMY_XP)
	if unit == boss:
		guardians_defeated += 1
		boss = null
	else:
		unit.bar.queue_free()
		unit.body.create_tween().tween_property(unit.body, "position:y", -2.0, 0.6).set_delay(1.48)
		unit.body.create_tween().tween_callback(unit.body.queue_free).set_delay(2.2)
	_on_kill(unit, p)

func _on_kill(_unit: Fighter, _point: Vector3) -> void:
	pass

func _on_boss_hit(_damage: int) -> void:
	pass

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

func _attack_interval(_unit: Fighter) -> float:
	return 1.0

func _enemy_turn(unit: Fighter, dt: float) -> void:
	if unit.stun > 0:
		unit.stun -= dt
		return
	if unit.hp <= 0 or unit.delay > 0.0:
		return
	var p := unit.body.position
	var goal := hero.position
	var distance := flat(goal-p).length()
	if barrier.is_valid() and barrier.call(p, goal):
		unit.anim.play("Idle",0.15)
		return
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
		unit.delay *= _attack_interval(unit)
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
	for unit in enemies.duplicate():
		unit.delay -= dt
		_enemy_turn(unit, dt)
		if arena.life <= 0:
			return
