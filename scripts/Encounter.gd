extends Node3D

const UP := Vector3.UP
const MOB_DAMAGE := 12.0
const HP_PER_LEVEL := 0.05
const DAMAGE_PER_LEVEL := 0.02
const WALK_SPEED := 1.48
const Fighter = preload("res://scripts/mobs/Fighter.gd")
const GoldDrop = preload("res://scripts/GoldDrop.gd")
const GemDrop = preload("res://scripts/GemDrop.gd")
const GearDrop = preload("res://scripts/GearDrop.gd")
const GearPickup = preload("res://scripts/GearPickup.gd")
const MobInfo = preload("res://scripts/MobInfo.gd")
const Enemy = preload("res://scripts/mobs/Enemy.gd")
const Guardian = preload("res://scripts/mobs/Guardian.gd")
const Archer = preload("res://scripts/mobs/Archer.gd")
const EnemyMage = preload("res://scripts/mobs/Mage.gd")
const SENTRIES = {
	"Thrall": preload("res://scripts/mobs/Thrall.gd"),
	"Archer": Archer,
	"Mage": EnemyMage,
	"Bat": preload("res://scripts/mobs/Bat.gd"),
	"Spider": preload("res://scripts/mobs/Spider.gd"),
	"Wolf": preload("res://scripts/mobs/Wolf.gd"),
	"Ironback": preload("res://scripts/mobs/Ironback.gd"),
	"Rune Golem": preload("res://scripts/mobs/RuneGolem.gd"),
	"Thornling": preload("res://scripts/mobs/Thornling.gd"),
	"Lantern Wisp": preload("res://scripts/mobs/LanternWisp.gd"),
	"Bone Reaver": preload("res://scripts/mobs/BoneReaver.gd"),
}
const NORMAL_HP := 60
const BOSS_HP := 160
# Resident types in Court.patrol_sites order.
const PATROL = [
	"Thrall", "Archer", "Bat",
	"Spider", "Mage", "Wolf",
	"Ironback", "Thornling", "Spider",
	"Rune Golem", "Wolf", "Lantern Wisp",
	"Bone Reaver", "Archer", "Thrall",
]

var master
var court
var patrol_rng := RandomNumberGenerator.new()
var arena
var hero: Node3D
var boss: Fighter
var enemies: Array[Enemy] = []
var allies: Array[Fighter] = []
var attacks: Array[Node3D] = []
var gold_drops: Array[GoldDrop] = []
var gem_drops: Array[GemDrop] = []
var gear_drops: Array[GearDrop] = []
var last_drop_timer: SceneTreeTimer
var loot_table := preload("res://scripts/LootTable.gd").new()
var barrier: Callable
var guardians_defeated := 0
# Each entry is one level. The Mage substitutes its longer list of recipes.
var unlocks := ["M1","M2","Space","Q","E","R","T"]
const MAX_LEVEL := preload("res://scripts/Passives.gd").MAX_LEVEL
const FIRST_LEVEL_XP := 100
const LEVEL_XP_STEP := 40
const ENEMY_XP := 5
const GUARDIAN_XP := 10
var level := 1:
	set(value):
		if level==value:
			return
		level = value
		if not arena:
			return
		arena.guardian_max_life = scaled_hp(NORMAL_HP*2)
		for unit in enemies:
			_scale_enemy(unit)
		if boss and boss.hp>0:
			focus_health(boss)
			arena.enemy_life = roundi(boss.hp)
			arena._refresh()

func scaled_hp(base: int) -> int:
	return roundi(base*(1.0+HP_PER_LEVEL*(level-1)))

func _scale_enemy(unit: Enemy) -> void:
	var fraction := unit.hp/unit.maximum
	unit.maximum = scaled_hp(unit.base_hp)
	if unit.hp>0:
		unit.hp = maxi(1,roundi(unit.maximum*fraction))
	unit.bar.max_value = unit.maximum
	unit.bar.value = unit.hp

var xp := 0
var xp_per_level: int:
	get:
		return FIRST_LEVEL_XP+(level-1)*LEVEL_XP_STEP

func level_for(key: String) -> int:
	# Unlocks belong to skills (or Mage recipes), independent of hotbar position.
	return unlocks.find(key)+1

func unlocked(key: String) -> bool:
	var required := level_for(key)
	return required > 0 and required <= level

func _award_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_per_level and level < MAX_LEVEL:
		xp -= xp_per_level
		level += 1
	if level == MAX_LEVEL:
		xp = 0
	if master and master.ui:
		master.ui.request_autosave()

func start(controller) -> void:
	master = controller
	arena = master.arena if master else get_parent()
	arena.population = self
	court = arena.get_node("Court")
	patrol_rng.seed = court.map_seed ^ 0x617c
	hero = arena.player
	arena.guardian_max_life = scaled_hp(NORMAL_HP*2)
	arena.enemy_life = arena.guardian_max_life
	arena.enemy_bar.max_value = arena.guardian_max_life
	arena.enemy_bar.size.y = 8
	_color_bar(arena.enemy_bar,MobInfo.TINTS.Guardian)
	arena._refresh()
	if court.map_id!=court.VILLAGE:
		arena.get_node("HUD").add_child(GearPickup.new(self))
		arena.get_node("HUD").add_child(MobInfo.new(self))
	if court.map_id == court.VILLAGE or not arena.resume.is_empty():
		return # RunSave restores survivors in the original combat order.
	for i in court.patrol_sites.size():
		var resident := spawn(court.patrol_sites[i], -1, null, PATROL[i])
		configure_resident(resident)
	boss = spawn(arena.foe.position,0,arena.foe)
	if court.dungeon:
		for seal in range(1,court.SEALS):
			spawn(court.dungeon.guardians[seal],seal)
		return
	for seal in range(1,court.SEALS+1):
		spawn(court.path[seal*5],seal)

func configure_resident(unit: Enemy) -> void:
	if not unit or unit.seal>=0:
		return
	unit.in_patrol = court.patrol_leaders.has(unit.home) or unit.home in court.patrol_leaders.values()
	if unit.in_patrol:
		unit.base_hp = roundi(unit.base_hp*1.5)
		_scale_enemy(unit)
		_color_bar(unit.bar,MobInfo.TINTS.Patrol)
	if court.patrol_leaders.has(unit.home):
		var home: Vector3 = court.patrol_leaders[unit.home]
		for other in enemies:
			if other.home==home and other.seal<0:
				unit.patrol_leader = other
				unit.delay = other.delay
				break
	if not court.dungeon or unit.home not in court.dungeon.residents:
		return
	unit.patrol_radius = 3.0
	if unit.home in court.dungeon.elites:
		unit.base_hp *= 2
		_scale_enemy(unit)
		unit.body.scale *= 1.22
		unit.bar.modulate = Color("ffc059")

func _color_bar(bar: ProgressBar, tint: Color) -> void:
	var fill := bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	fill.bg_color = tint
	bar.add_theme_stylebox_override("fill",fill)

func _bar(unit: Fighter, friendly: bool) -> void:
	var bar := arena.enemy_bar.duplicate() as ProgressBar
	arena.get_node("HUD").add_child(bar)
	bar.size = Vector2(57,6)
	bar.step = 0.01
	bar.max_value = unit.maximum
	bar.value = unit.hp
	bar.hide()
	if friendly:
		_color_bar(bar,Color("57e3b2"))
	elif unit.seal<0:
		_color_bar(bar,Color("cd5139"))
	unit.bar = bar

func spawn(at: Vector3, seal := -1, model: Node3D = null, kind := "Thrall") -> Enemy:
	at = court.mob_spawn_site(at)
	if not at.is_finite():
		return null
	return _place_enemy(at,seal,model,kind)

func _place_enemy(at: Vector3, seal: int, model: Node3D, kind: String) -> Enemy:
	var unit: Enemy
	if seal >= 0:
		var final: bool = court.dungeon!=null and seal==court.SEALS
		var life: int = NORMAL_HP*2
		if seal==court.SEALS:
			life = BOSS_HP
		unit = Guardian.new(seal,life,model)
		if final:
			unit.body.scale *= 1.5
			unit.attack_interval = 1.0
	else:
		var sentry: Script = SENTRIES.get(kind, SENTRIES.Thrall)
		unit = sentry.new(NORMAL_HP)
	if not unit.body.get_parent():
		add_child(unit.body)
	unit.place(at, patrol_rng)
	_bar(unit,false)
	unit.base_hp = roundi(unit.maximum)
	_scale_enemy(unit)
	if seal>=0:
		_color_bar(unit.bar,MobInfo.TINTS.Boss if seal==court.SEALS else MobInfo.TINTS.Guardian)
	if court.dungeon and seal>=0:
		unit.bar.size.x = 110 if seal==court.SEALS else 82
	enemies.append(unit)
	return unit

func focus_health(unit: Enemy) -> void:
	arena.enemy_bar.max_value = unit.maximum
	_color_bar(arena.enemy_bar,MobInfo.TINTS.Boss if unit.seal==court.SEALS else MobInfo.TINTS.Guardian)

func _guard() -> void:
	# Hand the guardian HUD to the existing resident. No model is spawned or moved.
	for unit in enemies:
		if unit.seal==arena.cleared+1:
			boss = unit
			focus_health(unit)
			arena.foe = unit.body
			arena.anim = unit.anim
			arena.enemy_life = ceili(unit.hp)
			arena.guarding = true
			arena.intro = false
			unit.bar.hide()
			arena._refresh()
			return

func _watch_seals() -> void:
	if court.dungeon or court.map_id == court.VILLAGE:
		return
	var left_entry: bool = court.Castle.room_at(hero.position)!=0 if court.map_id==court.CASTLE else hero.position.z < -14
	if arena.intro and left_entry:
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
		var point: Vector3 = unit.body.position + UP * unit.bar_height()
		var bar: ProgressBar = unit.bar
		bar.visible = not camera.is_position_behind(point) and hero.position.distance_to(point) < 15.0
		if bar.visible:
			bar.position = camera.unproject_position(point)-bar.size*0.5

func flat(p: Vector3) -> Vector3:
	return p.slide(UP)

func clear_path(a: Vector3, b: Vector3) -> bool:
	if flat(a).is_equal_approx(flat(b)):
		return true
	var query := PhysicsRayQueryParameters3D.create(flat(a)+UP, flat(b)+UP, 1, [hero.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func can_cross(a: Vector3, b: Vector3) -> bool:
	return clear_path(a, b) and not (barrier.is_valid() and barrier.call(a, b))

func aim_at(pointer: Vector2, snap_radius := 30.0) -> Vector3:
	pointer = arena.aim_pointer(pointer)
	var camera := get_viewport().get_camera_3d()
	var target = Plane(UP,0).intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
	if target==null:
		target = hero.position-camera.global_basis.z.slide(UP).normalized()*30.0
	if snap_radius<=0:
		return target
	var best := snap_radius
	for unit in enemies:
		if camera.is_position_behind(unit.body.global_position+UP):
			continue
		var feet := camera.unproject_position(unit.body.global_position)
		var head := camera.unproject_position(unit.body.global_position+UP*1.95)
		var d := pointer.distance_to(Geometry2D.get_closest_point_to_segment(pointer,feet,head))
		if d < best:
			best = d
			target = unit.body.position
	return target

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

# Select the closest visible enemy to the cursor within the skill's reach.
func aimed_enemy(aim: Vector3, reach: float, tolerance := 2.0) -> Fighter:
	var best: Fighter
	for unit in nearby(hero.position,reach):
		var distance := flat(unit.body.position-aim).length()
		if distance<=tolerance:
			best = unit
			tolerance = distance
	return best

func line_end(start: Vector3, end: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(start+UP,end+UP,1,[hero.get_rid()])
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	return end if wall.is_empty() else flat(wall.position)

func along_line(start: Vector3, end: Vector3, width: float) -> Array[Fighter]:
	var result: Array[Fighter] = []
	for unit in nearby(start,start.distance_to(end)+width):
		var pos := flat(unit.body.position)
		if pos.distance_to(Geometry3D.get_closest_point_to_segment(pos,start,end))<=width:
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

func hurt(unit: Fighter, amount: float, ally := false) -> void:
	if not unit or unit.hp <= 0 or not enemies.has(unit):
		return
	if not court.dungeon and unit.seal>0 and unit!=boss:
		if unit.seal!=arena.cleared+1:
			return
		_guard()
	var passives = hero.passives
	var before := roundi(unit.hp)
	var actual := mini(before,passives.damage(hero.bag.hit_damage(amount),ally))
	if not ally and passives.count("drain"):
		arena.restore_life(actual*0.02*passives.count("drain"))
	unit.hp = before-actual
	unit.alert = true
	var p := unit.body.position
	if unit == boss:
		arena.hit_guardian(actual)
		_on_boss_hit(before,actual)
	else:
		unit.bar.value = unit.hp
		if court.dungeon and unit.seal>=0:
			_on_boss_hit(before,actual)
		arena._show_damage(unit.body, actual, Color.YELLOW)
		unit.react_to_hit()
	unit.delay = maxf(unit.delay, 0.27)
	if unit.hp > 0:
		return
	enemies.erase(unit)
	if passives.count("harvest"):
		master.ui.recover_resource(2*passives.count("harvest"))
	arena.restore_life(hero.bag.bonus("recovery")+passives.count("kill")+arena.max_life*0.05*passives.count("soul"))
	# Count a defeat once, including kills made by minions and lingering effects.
	unit.bar.queue_free()
	_award_xp(GUARDIAN_XP if unit.seal>=0 else ENEMY_XP)
	# All loot rolls share the same short spawn delay.
	var landing := p+Vector3(0.72,0,0.18)
	var elite: bool = court.dungeon!=null and unit.home in court.dungeon.elites
	var gold_amount := randi_range(5,8) if elite else randi_range(1,3)
	var item := loot_table.roll(unit.seal,court.SEALS,elite,level,hero.bag.magic_find())
	var gear_site := p+Vector3(-0.75,0,0.2)
	if not court.walkable(gear_site) or not can_cross(p,gear_site):
		gear_site = p
	var particles := loot_table.roll_particles(unit.seal,court.SEALS,elite)
	_spawn_death_drops(landing if clear_path(p,landing) else p,gold_amount,gear_site,item,p,particles)
	if unit.seal>=0:
		guardians_defeated += 1
		if court.dungeon:
			if unit.seal==court.SEALS:
				court.dungeon.boss_defeated = true
				arena.map_completed()
			else:
				arena.cleared += 1
				if arena.cleared==court.dungeon.REQUIRED:
					spawn(court.dungeon.boss_site,court.SEALS)
				if not arena.mage and unit.seal>0:
					arena.restore_life(2)
			arena._refresh()
		if unit==boss:
			boss = null
	else:
		unit.body.create_tween().tween_property(unit.body, "position:y", -2.0, 0.6).set_delay(1.48)
		unit.body.create_tween().tween_callback(unit.body.queue_free).set_delay(2.2)
	_on_kill(unit, p)

func drop_gold(at: Vector3, amount: int) -> void:
	var drop := GoldDrop.new(amount)
	add_child(drop)
	drop.position = flat(at)+UP
	gold_drops.append(drop)

func drop_gear(at: Vector3, id: String) -> void:
	var drop := GearDrop.new(id)
	add_child(drop)
	drop.position = flat(at)
	gear_drops.append(drop)

func drop_particles(at: Vector3, color: String, count: int) -> void:
	var drop := GemDrop.new(color,count)
	add_child(drop)
	drop.position = at
	gem_drops.append(drop)

func _spawn_death_drops(gold_site: Vector3, gold_amount: int, gear_site: Vector3, item: String, at: Vector3, particles: Dictionary) -> void:
	last_drop_timer = get_tree().create_timer(0.05)
	await last_drop_timer.timeout
	drop_gold(gold_site,gold_amount)
	if not item.is_empty():
		drop_gear(gear_site,item)
	if not particles.is_empty():
		drop_particles(at,particles.color,particles.amount)

func wait_for_drops() -> void:
	# All deaths use the same delay, so the latest timer covers the whole group.
	if last_drop_timer and last_drop_timer.time_left>0:
		await last_drop_timer.timeout

func _on_kill(_unit: Fighter, _point: Vector3) -> void:
	pass

func _on_boss_hit(_before: int, _damage: int) -> void:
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
	if not can_cross(model.position, ahead):
		return false
	model.position += step
	model.rotation.y = atan2(-step.x,-step.z)
	return true

func _attack_interval(_unit: Fighter) -> float:
	return 1.0

func _follow_patrol(unit: Enemy, dt: float) -> bool:
	var leader: Enemy = unit.patrol_leader
	if leader.hp<=0:
		unit.patrol_leader = null
		return false
	var p := unit.body.position
	if leader.alert or not can_cross(p,leader.body.position):
		return false
	# Walk abreast in open space and fall in behind at narrow turns.
	var goal := leader.destination+(unit.home-leader.home)
	var reach := 0.37
	if not court.walkable(goal) or not can_cross(p,goal):
		goal = leader.body.position
		reach = 1.35
	unit.destination = goal
	if p.distance_to(goal)<=reach:
		unit.anim.play("Idle",0.17)
		return true
	if not _move(unit,goal,dt*WALK_SPEED):
		return false
	unit.anim.play("Stride",0.17,0.76)
	return true

func _wander(unit: Enemy, dt: float) -> void:
	if unit.patrol_leader and _follow_patrol(unit,dt):
		return
	var p := unit.body.position
	if unit.rest>0:
		unit.rest -= dt
		unit.anim.play("Idle",0.17)
		return
	if p.distance_squared_to(unit.destination)<0.14:
		var radius := 10.0 if unit.seal < 0 and court.map_id == court.OUTDOOR else unit.patrol_radius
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

func _enemy_turn(unit: Enemy, dt: float) -> void:
	if unit.stun > 0:
		unit.stun -= dt
		return
	if unit.hp <= 0:
		return
	if unit.advance_attack(self, dt) or unit.delay > 0.0:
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
	if distance > (15.0 if unit.alert else unit.notice) or not clear_path(p,goal):
		if unit.alert:
			unit.destination = p
			unit.alert = false
		_wander(unit,dt)
		return
	unit.alert = true
	var victim: Fighter
	for ally in allies:
		var d := p.distance_to(ally.body.position)
		if d < distance and can_cross(p, ally.body.position):
			victim = ally
			goal = ally.body.position
			distance = d
	unit.engage(self, goal, distance, victim, dt)

func hit_target(victim: Fighter) -> void:
	var damage := MOB_DAMAGE*(1.0+DAMAGE_PER_LEVEL*(level-1))
	if victim:
		victim.hp = maxf(0, victim.hp - damage)
		victim.bar.value = victim.hp
		if victim.hp <= 0:
			lose_ally(victim)
	elif hero.position.y < 0.7:
		if master:
			master.take_hit(damage)
		else:
			arena.damage_player(damage)

func launch(attack: Node3D) -> void:
	add_child(attack)
	attacks.append(attack)

func restore_attack(state: Dictionary) -> void:
	match state.kind:
		"Archer":
			launch(Archer.Arrow.new(state.at, state.heading, state.remaining))
		"Mage":
			launch(EnemyMage.Sigil.new(state.source, state.at, state.elapsed))

func advance(dt: float) -> void:
	if court.dungeon:
		for chest in court.dungeon.chests:
			if chest.visible and hero.position.distance_to(chest.position)<1.9:
				chest.hide()
				drop_gold(chest.position,8)
				var magic_find: int = hero.bag.magic_find()
				drop_gear(chest.position+Vector3(-0.75,0,0.2),loot_table.roll_chest(level,magic_find))
				drop_gear(chest.position+Vector3(0.75,0,0.2),loot_table.roll_chest(level,magic_find))
				if master and master.ui:
					master.ui.request_autosave()
	for drops in [gold_drops,gem_drops]:
		for i in range(drops.size()-1,-1,-1):
			var drop = drops[i]
			if drop.advance(self,dt):
				drops.remove_at(i)
				drop.queue_free()
	_watch_seals()
	for attack in attacks.duplicate():
		if attack.advance(self, dt):
			attacks.erase(attack)
			attack.queue_free()
		if arena.life <= 0:
			return
	for unit in enemies.duplicate():
		unit.delay -= dt
		_enemy_turn(unit, dt)
		if arena.life <= 0:
			return
