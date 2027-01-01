extends "res://scripts/ClassController.gd"
const Battle = preload("res://scripts/NecroBattle.gd")
const SPEAR_DAMAGE := 2
const Undead = preload("res://scripts/Undead.gd")
const FX = preload("res://scripts/NecroFX.gd")
const HUD = preload("res://scripts/NecroHUD.gd")
const Skills = preload("res://scripts/NecroSkills.gd")
const BOOK := Skills.BOOK
const SPEAR_COOLDOWN: float = BOOK.M1.cooldown
const UP := Vector3.UP
const BASE_SKELETON_LIMIT := 4
const LEGION_SKELETON_BONUS := 2
const UNION_SKELETON_BONUS := 4
const BRANCHES := ["Lord of Bones", "Blood Ritualist", "Plaguebringer"]
const TRAITS := [
	["Legion", "Increase max skeletons by 2."],
	["Bone Archers", "Every second skeleton\nwields a bow."],
	["Ossuary", "Both raise spells cost\n2 less mana."],
	["Siphon", "Drain heals 2 life."],
	["Blood Pact", "Blood Drain restores\n1 HP to each ally."],
	["Second Heart", "Heal 1 life for every\n25 souls harvested."],
	["Contagion", "Plague spreads farther.\nStorm lasts 2s longer."],
	["Wither", "Infected enemies\nattack half as often."],
	["Rupture", "Infected enemies burst\nwhen killed, damaging\nnearby foes."]
]

var battle := Battle.new()
var souls := 0
var lich_time := 0.0
var lich: Node3D
var talents: Array[String] = []
var raised := 0
var harvested := 0
var spear_cooldown: float:
	get: return cooldowns.get("M1",0.0)
	set(value): cooldowns.M1 = value
var invulnerable_time := 0.0
var shots: Array[Dictionary] = []
var fields: Array[Dictionary] = []

func _ready() -> void:
	pointer = get_viewport().get_mouse_position()
	arena = get_parent()
	arena.necromancer = self
	hero = arena.player
	for hint in arena.hints:
		hint.hide()
	add_child(battle)
	battle.start(self)
	hero.bag.equipment_changed.connect(trim_army)
	reset_cooldowns(BOOK)
	loadout = SkillLoadout.new(BOOK,battle)
	hud = HUD.new()
	hud.master = self
	add_child(hud)

func effect(kind: String, start: Vector3, end: Vector3, seconds: float, follow: Node3D = null) -> Node3D:
	var visual := FX.new()
	add_child(visual)
	visual.start(kind, hero, start, end, seconds, follow)
	return visual

func knows(trait_name: String) -> bool:
	return trait_name in talents

func points() -> int:
	return hero.passives.points(battle.level)

func has_union_bonus() -> bool:
	return hero.bag.skill_modifier("Necromancer","Raise Skeleton")=="double_raise"

func capacity(in_lich_form: bool = lich_time>0) -> int:
	var maximum := BASE_SKELETON_LIMIT
	if knows("Legion"):
		maximum += LEGION_SKELETON_BONUS
	if has_union_bonus():
		maximum += UNION_SKELETON_BONUS
	return maximum * (2 if in_lich_form else 1)

func trim_army() -> void:
	var limit := capacity()
	while battle.allies.size()>limit:
		battle.lose_ally(battle.allies.back())

func say(text: String) -> void:
	show_message(text,1.65)

func collect(amount: int) -> void:
	souls = mini(100, souls+amount)
	ui.request_autosave()
	if knows("Second Heart"):
		harvested += amount
		while harvested >= 25:
			harvested -= 25
			_heal(1)

func _heal(amount: int) -> void:
	arena.restore_life(amount)

func take_hit(amount := Battle.MOB_DAMAGE) -> void:
	if invulnerable_time > 0 or arena.life <= 0:
		return
	invulnerable_time = 0.52
	arena.damage_player(amount)

func raise_from_corpse(corpse: Node3D, archer := false, raise_bonus := 0) -> bool:
	if not corpse or corpse not in battle.corpses:
		return false
	var ranged := archer or (knows("Bone Archers") and raised%2 == 1)
	if not battle.summon("Archer" if ranged else "Skeleton",corpse.position,raise_bonus):
		return false
	if not archer:
		raised += 1
	battle.consume(corpse)
	return true

func dismiss_skeleton(kind: String) -> void:
	if get_tree().paused or arena.won or arena.life<=0:
		return
	for ally in battle.allies:
		if ally.kind == kind:
			battle.lose_ally(ally)
			ui.request_autosave()
			return

func _transform_lich() -> bool:
	if get_tree().paused or arena.won or arena.life <= 0 or lich_time > 0:
		return false
	if souls < 100:
		say("Lich Form needs 100 souls")
		return false
	hero.skill_used.emit()
	souls = 0
	_enter_lich(15.0)
	say("Lich Form   •   Free casting and up to %d skeletons" % capacity())
	return true

func _enter_lich(duration: float) -> void:
	lich_time = duration
	hero.hero_model.hide()
	lich = Undead.new()
	hero.add_child(lich)
	lich.build("Lich")
	effect("Ascend", hero.position, hero.position, 1.34, hero)

func _revert() -> void:
	lich_time = 0.0
	hero.hero_model.show()
	lich.queue_free()
	lich = null
	trim_army()
	effect("Ash", hero.position, hero.position, 0.68)

func _input(event: InputEvent) -> void:
	update_pointer(event)

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or arena.won or arena.life<=0:
		return
	var key := loadout.pressed_skill(event)
	if key.is_empty():
		return
	cast(key,_aim(pointer,key))
	get_viewport().set_input_as_handled()

func _aim(cursor: Vector2, key: String) -> Vector3:
	return battle.aim_at(cursor,34.0 if key in ["M1","M2","R"] else 0.0)

# Clicking the dock casts too, with a nearby target since the pointer is over UI.
func dock_cast(slot: String) -> void:
	var key := loadout.skill_for(slot)
	if key in ["Q","Archer"]:
		cast(key,hero.position)
		return
	if key == "E":
		var corpse := battle.nearest_corpse(battle.flat(hero.position))
		cast(key,corpse.position if corpse else hero.position)
		return
	var point: Vector3 = hero.position+Vector3.FORWARD*2
	var enemy := battle.nearest(hero.position,10.0)
	if enemy:
		point = enemy.body.position
	cast(key,point)

func spear_damage() -> float:
	return SPEAR_DAMAGE+float(hero.bag.skill_bonus("Necromancer","Bone Spear"))/battle.hp_scale

func storm_duration() -> float:
	return (5.2 if knows("Contagion") else 3.2)+hero.bag.skill_bonus("Necromancer","Plague Storm")

func blast_radius() -> float:
	return 4.0*(1.0+hero.bag.skill_bonus("Necromancer","Corpse Explosion")/100.0)

func drain_healing() -> int:
	return (2 if knows("Siphon") else 1)+hero.bag.skill_bonus("Necromancer","Blood Drain")

func mana_cost(key: String) -> int:
	var discount := 2 if key in ["Q","Archer"] and knows("Ossuary") else 0
	return 0 if lich_time>0 else hero.bag.reduced_cost(BOOK[key].mana-discount)

func cast(key: String, aim: Vector3) -> bool:
	if not BOOK.has(key) or arena.life <= 0 or arena.won or get_tree().paused:
		return false
	if not battle.unlocked(key):
		say("%s unlocks at level %d" % [BOOK[key].title,battle.level_for(key)])
		return false
	if cooldowns[key]>0.0:
		return false
	if key == "T":
		return _transform_lich()
	var data: Dictionary = BOOK[key]
	var mana := mana_cost(key)
	if not ui.can_pay(mana):
		say("Need "+ui.cost_label(mana))
		return false
	var start: Vector3 = battle.flat(hero.position)
	var offset := battle.flat(aim-start)
	var dir := offset.normalized() if offset.length_squared() > 0.001 else Vector3.FORWARD
	var point := start+offset.limit_length(10.0)
	if key in ["Cage","Rot"] and not battle.clear_path(start,point):
		say("Aim within line of sight")
		return false
	var muzzle: Vector3 = hero.position+UP*1.28+dir*0.36
	match key:
		"Cage":
			effect(key,point,point+dir*data.radius,data.stun)
			for enemy in battle.nearby(point,data.radius):
				enemy.stun = maxf(enemy.stun,data.stun)
				battle.hurt(enemy,data.damage)
		"Q","Archer":
			if battle.allies.size()>=capacity():
				say("Army at capacity")
				return false
			var bonus: int = hero.bag.skill_bonus("Necromancer","Raise Skeleton") if key=="Q" else 0
			if not raise_from_corpse(battle.nearest_corpse(point),key=="Archer",bonus):
				say("Need a visible corpse within %d m" % Battle.CORPSE_RANGE)
				return false
		"Tap":
			if souls<data.souls:
				say("Soul Tap needs %d souls" % data.souls)
				return false
			if arena.life>=arena.max_life and (ui.blood_magic() or ui.mana>=ui.max_mana):
				say("Already at full resources")
				return false
			souls -= data.souls
			_heal(data.heal)
			ui.recover_resource(data.restore)
			effect(key,start,start,0.94,hero)
		"Rot":
			var damage: int = data.damage
			for corpse in battle.corpses:
				if point.distance_to(corpse.position)<=data.radius and battle.clear_path(point,corpse.position):
					damage *= 2
					break
			effect(key,point,point+dir*data.radius,0.85)
			for enemy in battle.nearby(point,data.radius):
				battle.infect(enemy,data.duration)
				battle.hurt(enemy,damage)
		"Pact":
			var chosen: Battle.Fighter
			var best := INF
			for ally in battle.allies:
				var distance := point.distance_squared_to(ally.body.position)
				if distance<best and battle.clear_path(start,ally.body.position):
					chosen = ally
					best = distance
			if not chosen:
				say("Summon a skeleton first")
				return false
			var center := chosen.body.position
			battle.lose_ally(chosen)
			effect(key,center,center+dir*data.radius,0.72)
			effect("Drain",center+UP,muzzle,0.65,hero)
			for enemy in battle.nearby(center,data.radius):
				battle.hurt(enemy,data.damage)
			_heal(data.heal)
		"M1":
			var spear_dirs: Array[Vector3] = [dir]
			if hero.bag.skill_modifier("Necromancer","Bone Spear")=="triple_spear":
				spear_dirs = [dir.rotated(UP,-0.16),dir,dir.rotated(UP,0.16)]
			for spear_dir in spear_dirs:
				var spear_muzzle: Vector3 = hero.position+UP*1.28+spear_dir*0.36
				var end := start+spear_dir*12.0+UP
				var seconds := end.distance_to(spear_muzzle)/21.0
				var visual := effect("Spear", spear_muzzle, end, seconds)
				shots.append({"visual":visual, "from":spear_muzzle, "to":end, "at":spear_muzzle, "t":0.0, "duration":seconds, "hits":[]})
		"M2":
			var victim := battle.nearest(point,2.85)
			if not victim or victim.body.position.distance_to(start)>11.0:
				say("Aim closer to an enemy")
				return false
			effect("Drain", victim.body.position+UP, muzzle, 0.72, hero)
			battle.hurt(victim, 2)
			_heal(drain_healing())
			if knows("Blood Pact"):
				for ally in battle.allies:
					ally.hp = minf(ally.maximum,ally.hp+1)
					ally.bar.value = ally.hp
		"R":
			var duration := storm_duration()
			var cloud := effect("Storm",start,start,duration)
			var follows: bool = hero.bag.skill_modifier("Necromancer","Plague Storm")=="storm_follow"
			fields.append({"p":start, "velocity":dir*3.1, "time":duration, "tick":0.0, "fx":cloud, "follow":follows, "trail":[]})
		"E":
			if not _explode_corpses(start,point):
				say("Aim at a fallen enemy")
				return false
	hero.skill_used.emit()
	ui.pay(mana)
	cooldowns[key] = hero.passives.gems.cooldown(data.get("cooldown",0.0))
	var clip := "Consume" if key=="M2" else ("Strike" if key=="M1" else "Channel")
	hero.play_cast(clip, 0.62)
	if lich_time > 0:
		lich.swing = 0.43
	say(data.title)
	return true

func _explode_corpses(start: Vector3, point: Vector3) -> bool:
	# A kill may chain to the nearest unused corpse present before this cast.
	var available := battle.corpses.duplicate()
	var chain: bool = hero.bag.skill_modifier("Necromancer","Corpse Explosion")=="corpse_chain"
	var radius := blast_radius()
	var used := false
	for initial in available.duplicate():
		if initial not in available or initial.position.distance_to(point)>3.7 or not battle.clear_path(start,initial.position):
			continue
		var corpse: Node3D = initial
		while corpse:
			used = true
			var at := corpse.position
			available.erase(corpse)
			battle.consume(corpse)
			effect("Burst",at+Vector3.RIGHT*radius,at,0.78)
			var killed := false
			for enemy in battle.nearby(at,radius):
				if enemy.hp>0:
					battle.hurt(enemy,5)
					killed = killed or enemy.hp<=0
			if not chain or not killed:
				break
			corpse = null
			var closest := 6.0
			for other in available:
				var distance := at.distance_to(other.position)
				if distance<=closest and battle.clear_path(at,other.position):
					closest = distance
					corpse = other
	return used

func _projectiles(dt: float) -> void:
	for shot in shots.duplicate():
		shot.t = minf(1.0,shot.t+dt/shot.duration)
		var point: Vector3 = shot.from.lerp(shot.to,shot.t)
		var blocked := not battle.clear_path(shot.at, point)
		if not blocked:
			for enemy in battle.enemies.duplicate():
				if enemy in shot.hits:
					continue
				var close := Geometry3D.get_closest_point_to_segment(battle.flat(enemy.body.position), battle.flat(shot.at), battle.flat(point))
				if enemy.body.position.distance_to(close) < 0.79:
					shot.hits.append(enemy)
					battle.hurt(enemy, spear_damage())
					effect("Ash",close,close,0.42)
		shot.at = point
		if blocked or shot.t >= 1.0:
			shots.erase(shot)
			if is_instance_valid(shot.visual):
				shot.visual.queue_free()

func _poison(dt: float) -> void:
	for field in fields.duplicate():
		if field.get("follow",false):
			field.p = battle.flat(hero.position)
		else:
			var next: Vector3 = field.p + field.velocity*dt
			if battle.clear_path(field.p,next):
				field.p = next
			else:
				field.velocity = Vector3.ZERO
		if is_instance_valid(field.fx):
			field.fx.target = field.p
		field.tick -= dt
		field.time -= dt
		if field.tick <= 0.0:
			field.tick += 0.73
			var targets := battle.nearby(field.p,2.67)
			if field.get("follow",false):
				var trail: Array = field.get("trail",[])
				for at in trail:
					for enemy in battle.nearby(at,1.8):
						if enemy not in targets:
							targets.append(enemy)
				if trail.size()>=2:
					trail.pop_front()
				trail.append(field.p)
				field.trail = trail
				effect("Rot",field.p,field.p+Vector3.RIGHT*1.8,1.46)
			for enemy in targets:
				battle.infect(enemy,2.3)
				battle.hurt(enemy,1)
		if field.time <= 0.0:
			fields.erase(field)

func _physics_process(dt: float) -> void:
	if arena.life <= 0 or arena.won:
		return
	message_time -= dt
	invulnerable_time -= dt
	var step: float = dt*hero.passives.rate("haste",0.05)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0,cooldowns[key]-step)
		if is_zero_approx(cooldowns[key]):
			cooldowns[key] = 0.0
	if lich_time > 0:
		lich.rotation.y = hero.hero_model.rotation.y
		lich_time -= dt
		if lich_time <= 0:
			_revert()
	_projectiles(dt)
	_poison(dt)
	battle.advance(dt)
