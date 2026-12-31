extends "res://scripts/ClassController.gd"

const Skills = preload("res://scripts/RogueSkills.gd")
const Encounter = preload("res://scripts/Encounter.gd")
const FX = preload("res://scripts/RogueFX.gd")
const HUD = preload("res://scripts/RogueHUD.gd")
const UP := Vector3.UP
var battle := Encounter.new()
var shots: Array[Dictionary] = []
var poisons: Array[Dictionary] = []
var dash_hits: Array[Encounter.Fighter] = []
var spin_time := 0.0
var spin_stats: Dictionary
var invulnerable := 0.0

func _ready() -> void:
	arena = get_parent()
	arena.rogue = self
	hero = arena.player
	pointer = get_viewport().get_mouse_position()
	for hint in arena.hints:
		hint.hide()
	reset_cooldowns(Skills.BOOK)
	_build_gestures()
	add_child(battle)
	battle.start(self,40,1)
	loadout = SkillLoadout.new(Skills.BOOK,battle)
	hero.dash_started.connect(_dash_start)
	hero.dash_step.connect(_dash_step)
	hud = HUD.new()
	hud.master = self
	add_child(hud)

func _build_gestures() -> void:
	# Adjust local animation copies so the original character rig stays untouched.
	var animator: AnimationPlayer = hero.animator
	var library := AnimationLibrary.new()
	for key in Skills.BOOK.keys()+["Dash"]:
		var base: String = "Stride" if key=="Dash" else Skills.BOOK[key].clip
		var clip := animator.get_animation(base).duplicate(true) as Animation
		clip.loop_mode = Animation.LOOP_NONE
		for i in clip.get_track_count():
			if clip.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var path := clip.track_get_path(i)
			if not path.get_subname_count():
				continue
			var bone := String(path.get_subname(0))
			var side := -1.0 if bone.ends_with("-1") else 1.0
			for j in clip.track_get_key_count(i):
				var u := clip.track_get_key_time(i,j)/clip.length
				var weight := sin(PI*u)
				var turn := Quaternion.IDENTITY
				if bone=="Pelvis" and key=="E":
					turn = Quaternion(UP,TAU*2.0*u)
				elif bone=="Chest":
					var twist: float = {"Q":0.31,"R":-0.44,"T":0.3,"M1":0.68,"M2":-0.61}.get(key,0.0)
					turn = Quaternion(Vector3.RIGHT,-weight*(0.62 if key=="Dash" else 0.18))*Quaternion(UP,twist*weight)
				elif bone.begins_with("Arm"):
					match key:
						"Q","E": turn = Quaternion(Vector3.FORWARD,side*weight*(1.0 if key=="E" else 0.74))
						"T": turn = Quaternion(Vector3.RIGHT,weight*0.91)*Quaternion(UP,side*weight*0.84)
						"M2","R": turn = Quaternion(Vector3.RIGHT,weight*(1.25 if side<0 else -0.5))
						"Dash": turn = Quaternion(Vector3.RIGHT,-weight*0.85)
				else:
					continue
				clip.track_set_key_value(i,j,clip.track_get_key_value(i,j)*turn)
		library.add_animation(key,clip)
	animator.stop()
	animator.add_animation_library("Rogue",library)
	animator.play("Idle")

func points() -> int:
	return hero.passives.points(battle.level)

func dash_damage() -> int:
	return 9 if ranks[1]>=3 else 4

func _say(text: String) -> void:
	show_message(text,1.0)

func take_hit(amount := Encounter.MOB_DAMAGE) -> void:
	if arena.life<=0 or invulnerable>0 or hero.travel_time>0:
		return
	invulnerable = 0.48
	arena.damage_player(amount)

func _input(event: InputEvent) -> void:
	update_pointer(event)

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or arena.won or arena.life<=0:
		return
	var key := loadout.pressed_skill(event)
	if key.is_empty():
		return
	attack(key,battle.aim_at(pointer))
	get_viewport().set_input_as_handled()

func skill_stats(key: String) -> Dictionary:
	var data: Dictionary = hero.bag.enhance("Rogue",Skills.stats(key,ranks))
	match hero.bag.skill_modifier("Rogue",data.title):
		"seven_blades": data.count = 7
		"smoke_decoy": data.dodge += 1.5
	return data

func dock_attack(slot: String) -> void:
	var key := loadout.skill_for(slot)
	var enemy := battle.nearest(hero.position,Skills.BOOK[key].reach)
	attack(key,enemy.body.position if enemy else hero.position-hero.hero_model.global_basis.z)

func _effect(key: String, start: Vector3, end: Vector3, duration: float, follow: Node3D = null) -> FX:
	var fx := FX.new()
	add_child(fx)
	fx.start(key,hero,start,end,duration,follow)
	return fx

func attack(key: String, aim: Vector3) -> bool:
	if not Skills.BOOK.has(key) or arena.won or arena.life<=0 or get_tree().paused or hero.travel_time>0:
		return false
	if not battle.unlocked(key):
		_say("%s unlocks at level %d" % [Skills.BOOK[key].title,battle.level_for(key)])
		return false
	if cooldowns[key]>0.0:
		return false
	var data := skill_stats(key)
	if not ui.can_pay(data.mana):
		_say("Need "+ui.cost_label(data.mana))
		return false
	var start := battle.flat(hero.position)
	var heading := battle.flat(aim-start).normalized()
	if heading.is_zero_approx():
		heading = -hero.hero_model.global_basis.z
	var victim: Encounter.Fighter
	var target: Vector3 = start+battle.flat(aim-start).limit_length(data.reach)
	if key in ["Ricochet","Siphon","Detonate"]:
		victim = battle.aimed_enemy(aim,data.reach)
		if not victim:
			_say("Aim at an enemy within %s m" % data.reach)
			return false
		target = victim.body.position
		heading = start.direction_to(target)
	elif key=="Venom" and not battle.clear_path(start,target):
		_say("Aim within line of sight")
		return false
	elif key=="T":
		var best := INF
		for unit in battle.nearby(start,data.reach):
			var score := unit.body.position.distance_squared_to(aim)
			if score<best and heading.dot(start.direction_to(unit.body.position))>=0:
				victim = unit
				best = score
		if not victim:
			_say("Aim at an enemy within 3 m")
			return false
		heading = start.direction_to(victim.body.position)
	hero.skill_used.emit()
	ui.pay(data.mana)
	cooldowns[key] = data.cooldown
	hero.hero_model.rotation.y = atan2(-heading.x,-heading.z)
	hero.play_cast("Rogue/"+key,data.gesture)
	_say(data.title)
	match key:
		"Smoke":
			invulnerable = maxf(invulnerable,data.dodge)
			for unit in battle.nearby(start,data.reach):
				unit.stun = maxf(unit.stun,data.stun)
				if data.damage>0:
					battle.hurt(unit,data.damage)
			_effect(key,start,start+heading*data.reach,data.dodge,hero)
		"Ricochet":
			var visited := []
			var from := start
			for bounce in range(data.jumps+1):
				var point := victim.body.position
				visited.append(victim)
				_effect(key,from,point,0.42+bounce*0.06)
				battle.hurt(victim,data.damage)
				from = point
				victim = null
				var nearest: float = data.radius
				for other in battle.nearby(point,nearest):
					var distance := point.distance_to(other.body.position)
					if other not in visited and distance<=nearest:
						nearest = distance
						victim = other
				if not victim:
					break
		"Venom":
			_effect(key,target,target+heading*data.radius,0.92)
			for unit in battle.nearby(target,data.radius):
				battle.hurt(unit,data.damage)
				_poison(unit,data.tick)
		"Siphon":
			_effect(key,start,target,0.55)
			var before := victim.hp
			battle.hurt(victim,data.damage)
			if victim.hp<before:
				ui.recover_resource(data.restore)
		"Detonate":
			# One base hit per victim, plus every remaining tick on that victim.
			var damage := {victim:data.damage}
			var detonate_all: bool = hero.bag.skill_modifier("Rogue","Venom Burst")=="detonate_all"
			for poison in poisons.duplicate():
				if detonate_all or poison.target==victim:
					damage[poison.target] = damage.get(poison.target,data.damage)+poison.remaining*poison.damage
					if is_instance_valid(poison.fx):
						poison.fx.queue_free()
					poisons.erase(poison)
			for unit in damage:
				if unit.hp>0:
					_effect(key,start,unit.body.position,0.64)
					battle.hurt(unit,damage[unit])
		"M1":
			_effect(key,start,start+heading*data.reach,0.31)
			for unit in battle.nearby(start,data.reach):
				var offset := unit.body.position-start
				if offset.length()<0.45 or heading.dot(offset.normalized())>=cos(deg_to_rad(68)):
					battle.hurt(unit,data.damage)
		"E":
			spin_stats = data
			spin_time = 0.30
			_effect(key,start,start+heading*data.reach,0.62,hero)
			_swing()
		"T":
			var bonus := victim.hp*2<=victim.maximum
			_effect(key,start,victim.body.position,0.49)
			battle.hurt(victim,data.damage*(2 if bonus else 1))
		"Q","R","M2":
			# All paths share a hit list, so point-blank fans cannot stack.
			var hits: Array = []
			var count: int = data.get("count",1)
			for i in count:
				var angle := (i-(count-1)*0.5)*0.23
				_throw(key,data,start,heading.rotated(UP,angle),hits)
	return true

func _swing() -> void:
	for unit in battle.nearby(hero.position,spin_stats.reach):
		battle.hurt(unit,spin_stats.damage)

func _throw(key: String, data: Dictionary, start: Vector3, dir: Vector3, hits: Array) -> void:
	var end := start+dir*float(data.reach)
	var ray := PhysicsRayQueryParameters3D.create(start+UP,end+UP,1,[hero.get_rid()])
	var wall: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		end = battle.flat(wall.position)
	var duration := maxf(0.01,start.distance_to(end)/data.speed)
	var fx := _effect(key,start,end,duration)
	# Advance the blade and its hit test on the very same physics tick.
	fx.set_process(false)
	shots.append({"key":key,"data":data,"fx":fx,"hits":hits,"pos":start,"end":end,"age":0.0})

func _advance_shot(shot: Dictionary, delta: float) -> void:
	var a: Vector3 = shot.pos
	var b := a.move_toward(shot.end,shot.data.speed*delta)
	var spent := false
	var closest: Encounter.Fighter
	var distance := INF
	for unit in battle.enemies.duplicate():
		if unit in shot.hits:
			continue
		var p := battle.flat(unit.body.position)
		var contact := Geometry3D.get_closest_point_to_segment(p,a,b)
		if contact.distance_squared_to(p)>0.42 or not battle.clear_path(contact,p):
			continue
		if shot.key=="R":
			if a.distance_squared_to(p)<distance:
				distance = a.distance_squared_to(p)
				closest = unit
		else:
			shot.hits.append(unit)
			battle.hurt(unit,shot.data.damage)
	if closest:
		battle.hurt(closest,shot.data.damage)
		_poison(closest,shot.data.tick)
		spent = true
	shot.pos = b
	shot.age += delta
	if spent or b.is_equal_approx(shot.end):
		shot.fx.queue_free()
		shots.erase(shot)
	else:
		shot.fx.sample(shot.age)

func _poison(unit: Encounter.Fighter, damage: int) -> void:
	if unit.hp<=0:
		return
	var mist := _effect("Poison",unit.body.position,unit.body.position,2.52,unit.body)
	poisons.append({"target":unit,"fx":mist,"damage":damage,"time":0.6,"remaining":4})

func _dash_start(start: Vector3, end: Vector3) -> void:
	dash_hits.clear()
	hero.play_cast("Rogue/Dash",hero.DASH_TIME)
	_effect("Dash",start,end,hero.DASH_TIME+0.18)
	_say("Dash")

func _dash_step(a: Vector3, b: Vector3) -> void:
	var forward: Vector3 = hero.travel_start.direction_to(hero.travel_end)
	for unit in battle.enemies.duplicate():
		if unit in dash_hits:
			continue
		var pos := battle.flat(unit.body.position)
		if forward.dot(pos-hero.travel_start)<0 or forward.dot(pos-hero.travel_end)>0.0:
			continue
		var contact := Geometry3D.get_closest_point_to_segment(pos,a,b)
		if pos.distance_squared_to(contact)<=1.0 and battle.clear_path(contact,pos):
			dash_hits.append(unit)
			battle.hurt(unit,dash_damage())

func _physics_process(delta: float) -> void:
	if arena.won or arena.life<=0:
		for shot in shots:
			shot.fx.queue_free()
		shots.clear()
		poisons.clear()
		set_physics_process(false)
		return
	invulnerable -= delta
	message_time -= delta
	for key in cooldowns:
		cooldowns[key] = maxf(0.0,cooldowns[key]-delta*hero.passives.rate("haste",0.05))
	if spin_time>0:
		spin_time -= delta
		if spin_time<=0:
			_swing()
	for shot in shots.duplicate():
		_advance_shot(shot,delta)
	for poison in poisons.duplicate():
		poison.time -= delta
		if poison.target.hp>0 and poison.time<=0:
			poison.remaining -= 1
			poison.time += 0.6
			battle.hurt(poison.target,poison.damage)
		if poison.remaining<=0 or poison.target.hp<=0 or poison.target not in battle.enemies:
			if poison.target.hp<=0 and hero.bag.skill_modifier("Rogue","Venom Flask")=="venom_spread":
				for unit in battle.nearby(poison.target.body.position,3.2):
					if unit.hp>0:
						_poison(unit,poison.damage)
			if is_instance_valid(poison.fx):
				poison.fx.queue_free()
			poisons.erase(poison)
	battle.advance(delta)
