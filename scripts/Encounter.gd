extends Node3D

const UP := Vector3.UP
const MOB_DAMAGE := 1.5
const RUN_SPEED := 6.6
const WALK_SPEED := 1.48
const NOTICE := 9.5
const REVENANT = preload("res://assets/models/revenant-game.glb")

class Fighter:
	var kind: String
	var body: Node3D
	var bar: ProgressBar
	var anim: AnimationPlayer
	var hp: float
	var maximum: int
	var delay := 0.0
	var stun := 0.0
	var plague := 0.0
	var plague_tick := 0.0
	var expiry := -1.0
	var alert := false
	var ranged := false
	# -1 is a sentry, 0 is the opening guardian, 1..5 protect their own seals.
	var seal := -1
	var home: Vector3
	var destination: Vector3
	var rest := 0.0
	var elapsed := 0.0

	func _init(model: Node3D, role: String, health: int):
		body = model
		kind = role
		hp = health
		maximum = health
		ranged = role == "Archer"

var master
var court
var patrol_rng := RandomNumberGenerator.new()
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
const FIRST_LEVEL_XP := 100
const LEVEL_XP_STEP := 40
const ENEMY_XP := 5
const GUARDIAN_XP := 10
var level := 1
var xp := 0
var xp_per_level: int:
	get:
		return FIRST_LEVEL_XP+(level-1)*LEVEL_XP_STEP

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
	arena = master.arena if master else get_parent()
	arena.population = self
	court = arena.get_node("Court")
	patrol_rng.seed = court.map_seed ^ 0x617c
	hero = arena.player
	arena.guardian_max_life = health
	arena.enemy_life = arena.guardian_max_life
	arena.enemy_bar.max_value = arena.guardian_max_life
	arena.enemy_bar.size.y = 8
	arena._refresh()
	if not arena.resume.is_empty():
		return # RunSave restores survivors in the original combat order.
	for site in court.patrol_sites:
		spawn(site)
	boss = spawn(arena.foe.position,0,arena.foe)
	for seal in range(1,court.SEALS+1):
		spawn(court.path[seal*5],seal)

func _bar(unit: Fighter, friendly: bool) -> void:
	var bar := arena.enemy_bar.duplicate() as ProgressBar
	arena.get_node("HUD").add_child(bar)
	bar.size = Vector2(57,6)
	bar.step = 0.01
	bar.max_value = unit.maximum
	bar.value = unit.hp
	bar.hide()
	if friendly:
		var fill := bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
		fill.bg_color = Color("57e3b2")
		bar.add_theme_stylebox_override("fill", fill)
	unit.bar = bar

func spawn(at: Vector3, seal := -1, model: Node3D = null) -> Fighter:
	if not model:
		model = REVENANT.instantiate()
		add_child(model)
	model.position = at
	var guardian := seal>=0
	var unit := Fighter.new(model,"Guardian" if guardian else "Thrall",arena.guardian_max_life if guardian else 30 / hp_scale)
	unit.seal = seal
	unit.home = at
	unit.destination = at
	unit.anim = model.find_child("AnimationPlayer",true,false)
	unit.anim.play("Idle")
	unit.anim.seek(patrol_rng.randf()*unit.anim.current_animation_length)
	unit.delay = 1.6 if seal==0 else patrol_rng.randf_range(0.0,0.65)
	if not guardian:
		model.scale = Vector3.ONE*0.81
	_bar(unit,false)
	enemies.append(unit)
	return unit

func _guard() -> void:
	# Hand the guardian HUD to the existing resident. No model is spawned or moved.
	for unit in enemies:
		if unit.seal==arena.cleared+1:
			boss = unit
			arena.foe = unit.body
			arena.anim = unit.anim
			arena.enemy_life = int(unit.hp)
			arena.guarding = true
			arena.intro = false
			unit.bar.hide()
			arena._refresh()
			return

func _watch_seals() -> void:
	if arena.intro and hero.position.z < -14:
		# An opening guardian left behind still exists and can be fought on return.
		arena.intro = false
		arena.guarding = false
		boss = null
		arena._refresh()
	if not arena.guarding and arena.cleared<court.SEALS:
		var chamber: Vector3 = court.path[(arena.cleared+1)*5]
		if hero.position.distance_squared_to(chamber)<14.0*14.0:
			_guard()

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
	if unit.seal>0 and unit!=boss:
		if unit.seal!=arena.cleared+1:
			return
		_guard()
	var actual := mini(int(unit.hp), amount)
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
	unit.bar.queue_free()
	_award_xp(GUARDIAN_XP if unit.seal>=0 else ENEMY_XP)
	if unit.seal>=0:
		guardians_defeated += 1
		if unit==boss:
			boss = null
	else:
		unit.body.create_tween().tween_property(unit.body, "position:y", -2.0, 0.6).set_delay(1.48)
		unit.body.create_tween().tween_callback(unit.body.queue_free).set_delay(2.2)
	_on_kill(unit, p)

func _on_kill(_unit: Fighter, _point: Vector3) -> void:
	pass

func _on_boss_hit(_damage: int) -> void:
	pass

func _move(unit: Fighter, goal: Vector3, amount: float) -> bool:
	var model := unit.body
	var offset := flat(goal-model.position)
	for other in allies if unit in allies else enemies:
		if other == unit:
			continue
		var away := flat(model.position-other.body.position)
		if away.length_squared() < 0.77:
			offset += away.normalized()*(0.89-away.length())*2.7
	if offset.is_zero_approx():
		return false
	var step := offset.normalized()*minf(amount, offset.length())
	var ahead := model.position+step.normalized()*maxf(0.43,step.length()+0.16)
	if not clear_path(model.position,ahead) or (barrier.is_valid() and barrier.call(model.position,ahead)):
		return false
	model.position += step
	model.rotation.y = atan2(-step.x,-step.z)
	return true

func _attack_interval(_unit: Fighter) -> float:
	return 1.0

func _wander(unit: Fighter, dt: float) -> void:
	var p := unit.body.position
	if unit.rest>0:
		unit.rest -= dt
		unit.anim.play("Idle",0.17)
		return
	if p.distance_squared_to(unit.destination)<0.14:
		var radius := 2.4 if unit.seal>=0 else (10.0 if court.map_id==court.OUTDOOR else 6.5)
		# After a long chase the home position can be around a blind corner.
		# Try short local steps too, so a lost pursuer keeps exploring.
		for attempt in 8:
			var heading := Vector3.RIGHT.rotated(UP,patrol_rng.randf_range(0,TAU))
			var point := unit.home+heading*patrol_rng.randf_range(1.0,radius)
			if attempt>=5 and p.distance_to(unit.home)>radius:
				point = p.move_toward(unit.home,1.3)+heading*2.4
			if p.distance_squared_to(point)>1.0 and court.walkable(point) and clear_path(p,point):
				unit.destination = point
				break
		if p.distance_squared_to(unit.destination)<0.14:
			unit.rest = 0.55
			return
	if _move(unit,unit.destination,dt*WALK_SPEED):
		unit.anim.play("Stride",0.17,0.76)
		if unit.body.position.distance_squared_to(unit.destination)<0.14:
			unit.rest = patrol_rng.randf_range(0.35,1.9)
	else:
		unit.destination = unit.body.position
		unit.rest = 0.35

func _enemy_turn(unit: Fighter, dt: float) -> void:
	if unit.stun > 0:
		unit.stun -= dt
		return
	if unit.hp <= 0 or unit.delay > 0.0:
		return
	var p := unit.body.position
	var goal := hero.position
	var distance := flat(goal-p).length()
	# Distant groups keep patrolling. Batch their steps and skip skeletal
	# updates well beyond the camera instead of freezing unexplored rooms.
	var far := distance>24
	if unit.anim.active != (not far):
		unit.anim.active = not far
	unit.elapsed += dt
	if far and unit.elapsed<0.20:
		return
	dt = unit.elapsed
	unit.elapsed = 0
	if distance <= 15 and barrier.is_valid() and barrier.call(p,goal):
		unit.anim.play("Idle",0.15)
		return
	if distance > (15.0 if unit.alert else NOTICE) or not clear_path(p,goal):
		if unit.alert:
			unit.destination = p
			unit.alert = false
		_wander(unit,dt)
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
		if _move(unit,goal,dt*RUN_SPEED):
			unit.anim.play("Stride",0.11,1.85)
		else:
			unit.anim.play("Idle",0.15)
	else:
		if flat(goal-p).length_squared() > 0.001:
			unit.body.look_at(flat(goal))
		unit.anim.play("Strike",0.08)
		unit.anim.seek(0)
		unit.delay = 1.39 if unit.seal>=0 else 1.87
		unit.delay *= _attack_interval(unit)
		if victim:
			victim.hp = maxf(0,victim.hp-MOB_DAMAGE)
			victim.bar.value = victim.hp
			if victim.hp <= 0:
				lose_ally(victim)
		elif hero.position.y < 0.7:
			if master:
				master.take_hit(MOB_DAMAGE)
			else:
				arena.damage_player(MOB_DAMAGE)

func advance(dt: float) -> void:
	_watch_seals()
	for unit in enemies.duplicate():
		unit.delay -= dt
		_enemy_turn(unit, dt)
		if arena.life <= 0:
			return
