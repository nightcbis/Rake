extends Node

const Skills = preload("res://scripts/DruidSkills.gd")
const Encounter = preload("res://scripts/Encounter.gd")
const FX = preload("res://scripts/DruidFX.gd")
const HUD = preload("res://scripts/DruidHUD.gd")
const WOLF = preload("res://scripts/WolfModel.gd")
const UP := Vector3.UP
const DART_SPEED := 22.0
const MOON_INTERVAL := 0.5
var arena
var hero
var panels
var ui
var hud
var battle := Encounter.new()
var human: Node3D
var wolf: Node3D
var wolf_form := false
var pointer: Vector2
var repeating := false
var ranks: Array[int] = [0,0,0]
var cooldowns := {}
var shots: Array[Dictionary] = []
var moons: Array[Dictionary] = []
var bark_time := 0.0
var invulnerable := 0.0
var message := ""
var message_time := 0.0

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
	for key in Skills.BOOK:
		cooldowns[key] = 0.0
	add_child(battle)
	battle.unlocks.assign(["M1","Q","Space","M2","E","R","T"])
	battle.start(self,40,1)
	hud = HUD.new()
	hud.master = self
	add_child(hud)

func points() -> int:
	return 1+arena.total_seals()-ranks[0]-ranks[1]-ranks[2]

func learn(branch: int, tier: int) -> bool:
	if branch not in range(3) or tier not in range(3) or ranks[branch]!=tier or points()<1:
		return false
	ranks[branch] += 1
	return true

func _say(text: String) -> void:
	message = text
	message_time = 0.9

func take_hit(amount := Encounter.MOB_DAMAGE) -> void:
	if arena.life<=0 or invulnerable>0 or hero.travel_time>0:
		return
	invulnerable = 0.48
	arena.damage_player(amount*0.5 if bark_time>0 else amount)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position
	if event.is_action_released("druid_primary"):
		repeating = false

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	for action in Skills.ACTIONS:
		if event.is_action_pressed(action):
			var key: String = Skills.ACTIONS[action]
			if key=="M1":
				repeating = true
			attack(key,battle.aim_at(pointer))
			get_viewport().set_input_as_handled()
			return

func skill_stats(key: String, wolf: bool) -> Dictionary:
	return hero.bag.enhance("Druid",Skills.stats(key,ranks,wolf))

func dock_attack(key: String) -> void:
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
	if ui.mana<data.mana:
		_say("Need %d mana" % data.mana)
		return false
	var start := battle.flat(hero.position)
	var offset := battle.flat(aim-start)
	var heading := offset.normalized()
	if heading.is_zero_approx():
		heading = -hero.hero_model.global_basis.z.normalized()
	var target := start+offset.limit_length(data.reach)
	if data.id in ["Roots","Moon"] and not battle.clear_path(start,target):
		_say("Aim within line of sight")
		return false
	ui.mana -= data.mana
	cooldowns[key] = data.cooldown
	if data.reach>0:
		hero.hero_model.rotation.y = atan2(-heading.x,-heading.z)
	_say(data.title)
	match data.id:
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
			_effect("Bloom",start,start,1.15)
		"Bark":
			hero.play_cast("Guard",0.5)
			bark(data.duration)
		"Moon":
			hero.play_cast("Channel",0.86)
			var fx := _effect("Moon",target,target,MOON_INTERVAL*3)
			moons.append({"pos":target,"fx":fx,"time":0.25,"remaining":3,"data":data})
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
	if hit and not single:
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
		cooldowns[key] = maxf(0.0,cooldowns[key]-delta)
	if repeating:
		repeating = Input.is_action_pressed("druid_primary")
		if repeating and cooldowns.M1<=0:
			attack("M1",battle.aim_at(pointer))
	for shot in shots.duplicate():
		_advance_shot(shot,delta)
	for moon in moons.duplicate():
		moon.time -= delta
		if moon.time<=0:
			moon.remaining -= 1
			moon.time += MOON_INTERVAL
			for unit in battle.nearby(moon.pos,moon.data.radius):
				battle.hurt(unit,moon.data.damage)
			if moon.remaining==0:
				moons.erase(moon)
	battle.advance(delta)
