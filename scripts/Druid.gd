extends "res://scripts/ClassController.gd"

const Skills = preload("res://scripts/DruidSkills.gd")
const Encounter = preload("res://scripts/Encounter.gd")
const FX = preload("res://scripts/DruidFX.gd")
const HUD = preload("res://scripts/DruidHUD.gd")
const WOLF = preload("res://scripts/WolfModel.gd")
const UP := Vector3.UP
const DART_SPEED := 22.0
const MOON_INTERVAL := 0.5
var battle := Encounter.new()
var human: Node3D
var wolf: Node3D
var wolf_form := false
var repeat_action := ""
var shots: Array[Dictionary] = []
var moons: Array[Dictionary] = []
var bark_time := 0.0
var invulnerable := 0.0

func _ready() -> void:
	arena = get_parent()
	arena.druid = self
	hero = arena.player
	human = hero.hero_model
	wolf = WOLF.instantiate()
	wolf.scale = Vector3.ONE*1.22
	wolf.hide()
	hero.add_child(wolf)
	var animator := wolf.find_child("AnimationPlayer",true,false) as AnimationPlayer
	for clip in ["Idle","Stride"]:
		animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	animator.stop()
	pointer = get_viewport().get_mouse_position()
	for hint in arena.hints:
		hint.hide()
	reset_cooldowns(Skills.BOOK)
	add_child(battle)
	battle.unlocks.assign(["M1","Q","Space","M2","E","R","T"])
	battle.start(self,40,1)
	loadout = SkillLoadout.new(Skills.BOOK,battle)
	hud = HUD.new()
	hud.master = self
	add_child(hud)

func points() -> int:
	return hero.passives.points(battle.level)

func _say(text: String) -> void:
	show_message(text)

func take_hit(amount := Encounter.MOB_DAMAGE) -> void:
	if arena.life<=0 or invulnerable>0 or hero.travel_time>0:
		return
	invulnerable = 0.48
	var bark_reduction := 0.25 if bark_time>0 and hero.bag.skill_modifier("Druid","Barkskin")=="bark_reflect" else (0.5 if bark_time>0 else 1.0)
	arena.damage_player(amount*bark_reduction)

func _input(event: InputEvent) -> void:
	update_pointer(event)
	if repeat_action and event.is_action_released(repeat_action):
		repeat_action = ""

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or arena.won or arena.life<=0:
		return
	var key := loadout.pressed_skill(event)
	if key.is_empty():
		return
	if key=="M1":
		repeat_action = loadout.action_for(key)
	attack(key,battle.aim_at(pointer))
	get_viewport().set_input_as_handled()

func skill_stats(key: String, wolf: bool) -> Dictionary:
	var data: Dictionary = hero.bag.enhance("Druid",Skills.stats(key,ranks,wolf))
	if data.id=="Fang" and hero.bag.skill_modifier("Druid","Fang")=="fang_harvest":
		data.heal = 5
	return data

func dock_attack(slot: String) -> void:
	var key := loadout.skill_for(slot)
	var enemy := battle.nearest(hero.position,skill_stats(key,wolf_form).reach)
	attack(key,enemy.body.position if enemy else hero.position-hero.hero_model.global_basis.z)

func _effect(id: String, start: Vector3, end: Vector3, seconds: float) -> FX:
	var fx := FX.new()
	add_child(fx)
	fx.start(id,hero,start,end,seconds)
	return fx

func set_form(as_wolf: bool, animate := true) -> void:
	wolf_form = as_wolf
	var facing: float = hero.hero_model.rotation.y
	hero.animator.stop()
	human.visible = not as_wolf
	wolf.visible = as_wolf
	hero.hero_model = wolf if as_wolf else human
	hero.hero_model.rotation.y = facing
	hero.animator = hero.hero_model.find_child("AnimationPlayer",true,false)
	hero.cast_animation = &""
	hero.animator.play("Idle")
	if animate:
		_effect("Shift",hero.position,hero.position,0.65)
	hud._update_details()
	hud._refresh()

func bark(seconds: float) -> void:
	bark_time = seconds
	if seconds>0:
		_effect("Bark",hero.position,hero.position,seconds)

func bound_damage() -> int:
	return 18 if ranks[0]>=2 else 10

func land() -> void:
	_effect("Bound",hero.position,hero.position,0.55)
	for unit in battle.nearby(hero.position,2.4):
		battle.hurt(unit,bound_damage())

func attack(key: String, aim: Vector3) -> bool:
	if not Skills.BOOK.has(key) or arena.won or arena.life<=0 or get_tree().paused or hero.travel_time>0:
		return false
	var data := skill_stats(key,wolf_form)
	if not battle.unlocked(key):
		_say("%s unlocks at level %d" % [data.title,battle.level_for(key)])
		return false
	if cooldowns[key]>0.0:
		return false
	if key=="E" and arena.life>=arena.max_life:
		_say("Already at full health")
		return false
	if not ui.can_pay(data.mana):
		_say("Need "+ui.cost_label(data.mana))
		return false
	var start := battle.flat(hero.position)
	var offset := battle.flat(aim-start)
	var heading := offset.normalized()
	if heading.is_zero_approx():
		heading = -hero.hero_model.global_basis.z.normalized()
	var target := start+offset.limit_length(data.reach)
	var victim: Encounter.Fighter
	if data.id=="Storm":
		victim = battle.aimed_enemy(aim,data.reach)
		if not victim:
			_say("Aim at an enemy within 11 m")
			return false
		target = victim.body.position
		heading = start.direction_to(target)
	if data.id=="Howl" and hero.travel_cooldown<=0 and (ui.blood_magic() or ui.mana>=ui.max_mana):
		_say("Bound is ready and no mana is needed")
		return false
	if data.id in ["Roots","Moon","Hail"] and not battle.clear_path(start,target):
		_say("Aim within line of sight")
		return false
	hero.skill_used.emit()
	ui.pay(data.mana)
	cooldowns[key] = data.cooldown
	if data.reach>0:
		hero.hero_model.rotation.y = atan2(-heading.x,-heading.z)
	_say(data.title)
	match data.id:
		"Briar":
			hero.play_cast("Strike",0.48)
			_effect("Briar",start,start+heading*data.reach,0.64)
			for unit in battle.nearby(start,data.reach):
				if heading.dot(start.direction_to(unit.body.position))<0.5:
					continue
				unit.stun = maxf(unit.stun,data.stun)
				battle.hurt(unit,data.damage)
				if unit.hp>0:
					_effect("Snare",unit.body.position,unit.body.position,data.stun)
		"Storm":
			hero.play_cast("Channel",0.51)
			_effect("Storm",start,target,0.52)
			battle.hurt(victim,data.damage*(2 if victim.stun>0 else 1))
		"Howl":
			hero.play_cast("Channel",0.72)
			hero.travel_cooldown = 0.0
			ui.recover_resource(data.restore)
			_effect("Howl",start,start,0.93)
		"Sun":
			hero.play_cast("Channel",0.66)
			var end := battle.line_end(start,start+heading*data.reach)
			_effect("Sun",start,end,0.65)
			var hits := 0
			for unit in battle.along_line(start,end,0.85):
				var before := unit.hp
				battle.hurt(unit,data.damage)
				if unit.hp<before:
					hits += 1
			if hits:
				arena.restore_life(mini(data.cap,hits*data.heal))
		"Wolf","Human":
			set_form(not wolf_form)
		"Thorn":
			hero.play_cast("Strike",0.37)
			_throw(start,start+heading*data.reach,data.damage)
		"Fang","Rend":
			_maul(start,heading,data)
		"Roots":
			hero.play_cast("Channel",0.56)
			_effect("Roots",target,target,data.stun)
			for unit in battle.nearby(target,data.radius):
				unit.stun = maxf(unit.stun,data.stun)
				battle.hurt(unit,data.damage)
				if unit.hp>0:
					_effect("Snare",unit.body.position,unit.body.position,data.stun)
		"Bloom":
			hero.play_cast("Channel",0.75)
			arena.restore_life(data.heal)
			if hero.bag.skill_modifier("Druid","Regrowth")=="regrowth_mana":
				ui.recover_resource(20)
			_effect("Bloom",start,start,1.15)
		"Bark":
			hero.play_cast("Guard",0.5)
			bark(data.duration)
			arena.restore_life(data.heal)
		"Moon","Hail":
			hero.play_cast("Channel",0.86)
			var pulses := 4 if data.id=="Hail" else 3
			var fx := _effect(data.id,target,target,MOON_INTERVAL*pulses)
			moons.append({"pos":target,"fx":fx,"time":0.25,"remaining":pulses,"data":data})
	return true

func _maul(start: Vector3, heading: Vector3, data: Dictionary) -> void:
	var single: bool = data.id=="Fang"
	hero.play_cast("Strike",0.30 if single else 0.48)
	var victims := battle.nearby(start,data.reach)
	victims.sort_custom(func(a,b): return start.distance_squared_to(a.body.position)<start.distance_squared_to(b.body.position))
	var hit := false
	var end: Vector3 = start+heading*data.reach
	for unit in victims:
		var offset := battle.flat(unit.body.position-start)
		if offset.length()>0.45 and heading.dot(offset.normalized())<(0.45 if single else 0.0):
			continue
		var hp := unit.hp
		battle.hurt(unit,data.damage)
		if unit.hp==hp:
			continue
		hit = true
		if single:
			end = unit.body.position
			break
	_effect(data.id,start,end,0.32 if single else 0.49)
	if hit and data.heal>0:
		arena.restore_life(data.heal)

func _throw(start: Vector3, end: Vector3, damage: int) -> void:
	var ray := PhysicsRayQueryParameters3D.create(start+UP,end+UP,1,[hero.get_rid()])
	var wall: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		end = battle.flat(wall.position)
	var fx := _effect("Thorn",start,end,maxf(0.01,start.distance_to(end)/DART_SPEED))
	fx.set_process(false)
	shots.append({"pos":start,"end":end,"damage":damage,"fx":fx})

func _advance_shot(shot: Dictionary, delta: float) -> void:
	var start: Vector3 = shot.pos
	var end := start.move_toward(shot.end,DART_SPEED*delta)
	var distance := INF
	var victim: Encounter.Fighter
	for unit in battle.enemies:
		var p := battle.flat(unit.body.position)
		var contact := Geometry3D.get_closest_point_to_segment(p,start,end)
		if contact.distance_squared_to(p)<=0.42 and start.distance_squared_to(p)<distance and battle.clear_path(contact,p):
			victim = unit
			distance = start.distance_squared_to(p)
	if victim:
		battle.hurt(victim,shot.damage)
		_effect("Hit",victim.body.position,victim.body.position,0.27)
	if victim or end.is_equal_approx(shot.end):
		shot.fx.queue_free()
		shots.erase(shot)
	else:
		shot.pos = end
		shot.fx.sample(shot.fx.age+delta)

func _physics_process(delta: float) -> void:
	if arena.won or arena.life<=0:
		for shot in shots:
			shot.fx.queue_free()
		shots.clear()
		moons.clear()
		set_physics_process(false)
		return
	invulnerable -= delta
	message_time -= delta
	bark_time = maxf(0.0,bark_time-delta)
	for key in cooldowns:
		cooldowns[key] = maxf(0.0,cooldowns[key]-delta*hero.passives.rate("haste",0.05))
	if repeat_action:
		if repeat_action!=loadout.action_for("M1") or not Input.is_action_pressed(repeat_action):
			repeat_action = ""
		elif cooldowns.M1<=0:
			attack("M1",battle.aim_at(pointer))
	for shot in shots.duplicate():
		_advance_shot(shot,delta)
	for moon in moons.duplicate():
		moon.time -= delta
		if moon.time<=0:
			moon.remaining -= 1
			moon.time += MOON_INTERVAL
			if moon.data.id=="Moon" and hero.bag.skill_modifier("Druid","Moonfall")=="seeking_moons":
				var nearest := battle.nearest(moon.pos,5.0)
				if nearest:
					moon.pos = nearest.body.position
					if is_instance_valid(moon.fx):
						moon.fx.target = moon.pos
			for unit in battle.nearby(moon.pos,moon.data.radius):
				if moon.data.id=="Hail":
					unit.stun = maxf(unit.stun,moon.data.stun)
				battle.hurt(unit,moon.data.damage)
			if moon.remaining==0:
				moons.erase(moon)
	battle.advance(delta)
