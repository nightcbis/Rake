extends "res://scripts/ClassController.gd"

const Skills = preload("res://scripts/WarriorSkills.gd")
const FX = preload("res://scripts/WarriorFX.gd")
const HUD = preload("res://scripts/WarriorHUD.gd")
const Encounter = preload("res://scripts/Encounter.gd")
const MAX_RAGE := Skills.MAX_RAGE
const RAGE_DELAY := 2.0
const RAGE_LOSS_PER_SECOND := 5.0
const UP := Vector3.UP
var battle := Encounter.new()
var rage_delay := 0.0
var rage_loss := 0.0
var rage := 0:
	set(value):
		if value > rage:
			rage_delay = RAGE_DELAY
			rage_loss = 0.0
		rage = value
var repeat_action := ""
var invulnerable := 0.0
var guard: FX
var strikes: Array[Dictionary] = []
var toss: Dictionary = {}

func _ready() -> void:
	arena = get_parent()
	arena.warrior = self
	hero = arena.player
	pointer = get_viewport().get_mouse_position()
	for hint in arena.hints:
		hint.hide()
	reset_cooldowns(Skills.BOOK)
	_build_gestures()
	add_child(battle)
	battle.start(self,40,1)
	loadout = SkillLoadout.new(Skills.BOOK,battle)
	hud = HUD.new()
	hud.master = self
	add_child(hud)

func _build_gestures() -> void:
	var animator: AnimationPlayer = hero.animator
	var library := AnimationLibrary.new()
	for key in Skills.BOOK:
		var clip := animator.get_animation(Skills.BOOK[key].clip).duplicate(true) as Animation
		clip.loop_mode = Animation.LOOP_NONE
		for i in clip.get_track_count():
			if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D:
				continue
			var bone := clip.track_get_path(i).get_subname(0)
			var turn := Vector3.ZERO
			if bone=="Pelvis" and key=="Whirl":
				turn = Vector3(0,TAU,0)
			elif bone=="Chest":
				turn = {"M1":Vector3(0,0.22,0),"M2":Vector3(-0.36,-0.27,0),
					"Q":Vector3(0,1.04,0),"E":Vector3(-0.73,0,0),
					"R":Vector3(0,-0.88,0),"T":Vector3(0.25,0,0)}.get(key,Vector3.ZERO)
			elif bone=="Arm1" and key in ["E","T"]:
				turn = Vector3(1.3,0,0.37)
			elif bone=="Arm-1" and key in ["M2","R"]:
				turn = Vector3(0.53,0.42,0.12)
			if turn.is_zero_approx():
				continue
			for j in clip.track_get_key_count(i):
				var u := clip.track_get_key_time(i,j)/clip.length
				var rotation := Quaternion.from_euler(turn*(u if bone=="Pelvis" else sin(PI*u)))
				clip.track_set_key_value(i,j,clip.track_get_key_value(i,j)*rotation)
		library.add_animation(key,clip)
	# Keep the shield raised in the existing guard pose while the legs walk or idle.
	var guard_clip := animator.get_animation("Guard")
	for motion in ["Idle","Stride"]:
		var clip := animator.get_animation(motion).duplicate(true) as Animation
		for i in clip.get_track_count():
			var path := clip.track_get_path(i)
			if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D or not path.get_subname_count():
				continue
			var bone := String(path.get_subname(0))
			if not (bone.begins_with("Arm") or bone.begins_with("Grip") or bone.begins_with("Elbow") or bone=="Chest"):
				continue
			var track := guard_clip.find_track(path,Animation.TYPE_ROTATION_3D)
			if track<0:
				continue
			var held := guard_clip.rotation_track_interpolate(track,guard_clip.length*0.52)
			for j in clip.track_get_key_count(i):
				clip.track_set_key_value(i,j,held)
		library.add_animation("Brace" if motion=="Idle" else "BraceWalk",clip)
	animator.stop()
	animator.add_animation_library("Warrior",library)
	animator.play("Idle")

func points() -> int:
	return hero.passives.points(battle.level)

func _decay_rage(delta: float) -> void:
	if rage <= 0:
		return
	var waiting := minf(delta,rage_delay)
	rage_delay -= waiting
	rage_loss += (delta-waiting)*RAGE_LOSS_PER_SECOND
	var points := floori(rage_loss+0.000001)
	if points > 0:
		rage = maxi(0,rage-points)
		rage_loss = maxf(0.0,rage_loss-points)

func gain_rage(amount: int) -> void:
	rage = clampi(rage+amount,0,MAX_RAGE)

func _say(text: String) -> void:
	show_message(text,1.0)

func _effect(key: String, start: Vector3, end: Vector3, duration: float) -> FX:
	var fx := FX.new()
	add_child(fx)
	fx.start(key,hero,start,end,duration)
	return fx

func take_hit(amount := Encounter.MOB_DAMAGE) -> void:
	if arena.life<=0 or arena.won:
		return
	if hero.holding_block():
		_say("Blocked")
		_effect("Block",hero.position,hero.position-hero.hero_model.global_basis.z,0.36)
		return
	if invulnerable>0:
		return
	invulnerable = 0.48
	arena.damage_player(amount)

func _input(event: InputEvent) -> void:
	update_pointer(event)
	if repeat_action and (event.is_action_released(repeat_action) or (event.is_action_pressed("special_ability") and battle.unlocked("Space"))):
		repeat_action = ""

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or arena.won or arena.life<=0:
		return
	var key := loadout.pressed_skill(event)
	if key.is_empty():
		return
	if battle.unlocked(key):
		repeat_action = loadout.action_for(key) if key=="M1" and not hero.holding_block() else ""
	attack(key,battle.aim_at(pointer))
	get_viewport().set_input_as_handled()

func skill_stats(key: String) -> Dictionary:
	var data: Dictionary = hero.bag.enhance("Warrior",Skills.stats(key,ranks))
	if data.has("gain"):
		data.gain = roundi(data.gain*hero.passives.rate("flow",0.1))
	return data

func dock_attack(slot: String) -> void:
	var key := loadout.skill_for(slot)
	var data := skill_stats(key)
	var enemy := battle.nearest(hero.position,data.reach)
	attack(key,enemy.body.position if enemy else hero.position-hero.hero_model.global_basis.z*data.reach)

func attack(key: String, aim: Vector3) -> bool:
	if not Skills.BOOK.has(key) or arena.won or arena.life<=0 or get_tree().paused or hero.holding_block() or cooldowns[key]>0:
		return false
	if not battle.unlocked(key):
		_say("%s unlocks at level %d" % [Skills.BOOK[key].title,battle.level_for(key)])
		return false
	var data := skill_stats(key)
	if rage<data.cost:
		_say("Need %d Rage   ·   Use Sword Strike or Battle Cry" % data.cost)
		return false
	var start := battle.flat(hero.position)
	var offset := battle.flat(aim-start)
	var dir: Vector3 = offset.normalized() if not offset.is_zero_approx() else -hero.hero_model.global_basis.z
	var end: Vector3 = start+dir*data.reach
	var target: Encounter.Fighter
	if key=="Wind" and arena.life>=arena.max_life:
		_say("Already at full health")
		return false
	if key=="Titan":
		target = battle.aimed_enemy(aim,data.reach)
		if not target:
			_say("Aim at an enemy within 3 m")
			return false
		end = target.body.position
		dir = start.direction_to(end)
	elif key=="T":
		end = start+offset.limit_length(data.reach)
		if not battle.clear_path(start,end):
			_say("Blocked by terrain")
			return false
	elif key in ["R","Skewer"]:
		var clipped := battle.line_end(start,end)
		if clipped!=end:
			end = clipped-dir*0.04
		if end.distance_to(start)<0.25:
			return false
	hero.skill_used.emit()
	rage -= data.cost
	cooldowns[key] = data.cooldown
	hero.hero_model.rotation.y = atan2(-dir.x,-dir.z)
	hero.play_cast("Warrior/"+key,data.gesture)
	_say(data.title)
	match key:
		"Rally":
			gain_rage(data.gain)
			for unit in battle.nearby(start,data.reach):
				unit.stun = maxf(unit.stun,data.stun)
			_effect(key,start,end,0.8)
		"Skewer":
			for unit in battle.along_line(start,end,0.75):
				battle.hurt(unit,data.damage)
			_effect(key,start,end,0.4)
		"Wind":
			arena.restore_life(data.heal)
			if hero.bag.skill_modifier("Warrior","Second Wind")=="rage_wind":
				gain_rage(20)
			_effect(key,start,start,0.95)
		"Whirl":
			var hits := 0
			for unit in battle.nearby(start,data.reach):
				var before := unit.hp
				battle.hurt(unit,data.damage)
				if unit.hp<before:
					hits += 1
			gain_rage(mini(data.cap,hits*data.refund))
			_effect(key,start,end,data.gesture)
		"Titan":
			battle.hurt(target,data.damage*(2 if target.stun>0 else 1))
			_effect(key,start,end,0.7)
		"M1":
			# Prioritize the enemy under the cursor. A swing into empty space
			# can still connect with one enemy along the blade's direction.
			var victim: Encounter.Fighter
			var best := INF
			for unit in battle.nearby(start,data.reach):
				var to_enemy := battle.flat(unit.body.position-start)
				if to_enemy.length()>0.45 and dir.dot(to_enemy.normalized())<cos(0.65):
					continue
				var score := to_enemy.distance_squared_to(offset)
				if score<best:
					best = score
					victim = unit
			if victim:
				end = victim.body.position
				battle.hurt(victim,data.damage)
				if hero.bag.skill_modifier("Warrior","Sword Strike")=="double_strike" and victim.hp>0:
					battle.hurt(victim,data.damage)
				var previous := rage
				gain_rage(data.gain)
				_say("Sword Strike   ·   +%d Rage" % (rage-previous))
			_effect(key,start,end,data.gesture)
		"M2","Q":
			_effect(key,start,end,data.gesture)
			var arc := 0.86 if key=="M2" else (PI if hero.bag.skill_modifier("Warrior","Cleave")=="cleave_circle" else 1.62)
			for unit in battle.nearby(start,data.reach):
				var delta := unit.body.position-start
				if delta.length()>0.45 and dir.dot(delta.normalized())<cos(arc):
					continue
				if key=="M2":
					unit.stun = maxf(unit.stun,data.stun)
				battle.hurt(unit,data.damage)
		"E","T":
			var slam := key=="E"
			var center := start if slam else end
			_effect(key,center,center,0.87 if slam else 1.58)
			var pulses: int = 1 if slam else (4 if hero.bag.skill_modifier("Warrior","Solar Wrath")=="sun_burn" else 3)
			strikes.append({"pos":center,"data":data,"radius":data.reach if slam else data.radius,
				"time":0.23,"hits":pulses})
		"R":
			var fx := _effect("R",start,end,1.3)
			fx.set_process(false)
			toss = {"fx":fx,"pos":start,"end":end,"returning":false,"hits":[],"damage":data.damage}
	return true

func _advance_toss(delta: float) -> void:
	var goal: Vector3 = battle.flat(hero.position) if toss.returning else toss.end
	var p: Vector3 = toss.pos
	var next := p.move_toward(goal,delta*19.0)
	var blocked := not battle.clear_path(p,next)
	if not blocked:
		for unit in battle.enemies.duplicate():
			if unit in toss.hits:
				continue
			var spot := Geometry3D.get_closest_point_to_segment(unit.body.position,p,next)
			if spot.distance_to(unit.body.position)<0.87 and battle.clear_path(spot,unit.body.position):
				toss.hits.append(unit)
				battle.hurt(unit,toss.damage)
		toss.pos = next
		toss.fx.target = next
		toss.fx.sample(toss.fx.age+delta)
	if blocked or next.is_equal_approx(goal):
		if toss.returning or blocked:
			toss.fx.queue_free()
			toss = {}
		else:
			toss.returning = true
			toss.hits.clear()

func _physics_process(delta: float) -> void:
	if arena.life<=0 or arena.won:
		if not toss.is_empty():
			toss.fx.queue_free()
			toss = {}
		if is_instance_valid(guard):
			guard.queue_free()
		set_physics_process(false)
		return
	_decay_rage(delta)
	invulnerable -= delta
	message_time -= delta
	for key in cooldowns:
		cooldowns[key] = maxf(0.0,cooldowns[key]-delta*hero.passives.rate("haste",0.05))
	if hero.holding_block():
		if not is_instance_valid(guard):
			guard = _effect("Guard",hero.position,hero.position,INF)
	elif is_instance_valid(guard):
		guard.queue_free()
		guard = null
	if repeat_action:
		if repeat_action!=loadout.action_for("M1") or not Input.is_action_pressed(repeat_action) or get_viewport().gui_get_hovered_control()!=null:
			repeat_action = ""
		elif cooldowns.M1<=0:
			attack("M1",battle.aim_at(pointer))
	if not toss.is_empty():
		_advance_toss(delta)
	for strike in strikes.duplicate():
		strike.time -= delta
		if strike.time<=0:
			for unit in battle.nearby(strike.pos,strike.radius):
				if strike.data.has("stun"):
					unit.stun = maxf(unit.stun,strike.data.stun)
				battle.hurt(unit,strike.data.damage)
			strike.hits -= 1
			strike.time += 0.45
			if strike.hits<=0:
				strikes.erase(strike)
	battle.advance(delta)
