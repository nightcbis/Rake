extends Node
const Bindings = preload("res://scripts/Bindings.gd")

const SpellEffects = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")
const Encounter = preload("res://scripts/Encounter.gd")
const MageHUD = preload("res://scripts/MageHUD.gd")
const UP := Vector3.UP
@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var hero = arena.player
var panels
var hud
var pointer: Vector2
var battle := Encounter.new()
var levels: Array[int] = [0,0,0,0]
var chain := ""
var prepared_spell := ""
var casts: Array[Dictionary] = []
var ward: SpellEffects
var fire_ward: SpellEffects
var blocks := 0
# Old saves can contain a bolt that was already in flight.
var bolt_cooldown := 0.0
var invulnerable := 0.0
var message := ""
var message_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	arena.mage = self
	pointer = get_viewport().get_mouse_position()
	for hint in arena.hints:
		hint.hide()
	_build_gestures()
	add_child(battle)
	battle.unlocks = Catalog.UNLOCKS
	battle.start(self,40,1)
	battle.barrier = _blocked
	hud = MageHUD.new()
	hud.master = self
	add_child(hud)

# Give each spell a distinct pose, rhythm and release using a local copy
# of the imported motion. Never change the character's shared GLB clips.
func _build_gestures() -> void:
	var animator: AnimationPlayer = hero.animator
	var library := AnimationLibrary.new()
	for spell in Catalog.SPELLS:
		var data: Dictionary = Catalog.SPELLS[spell]
		var clip := animator.get_animation(data.clip).duplicate(true) as Animation
		var strength := 0.45 if spell in Catalog.MASTERY else (0.32 if spell in ["Fireball","Stone Wall","Fire Shield"] else 0.18)
		var sweep: float = [-1.0,0.65,1.0,-0.6][data.element]
		if spell in ["Fireball","Earth Shield","Healing Waters"]:
			sweep = -sweep
		for i in clip.get_track_count():
			if clip.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var path := clip.track_get_path(i)
			if not path.get_subname_count():
				continue
			var axis: Vector3
			match path.get_subname(0):
				"Upper.L": axis = Vector3(sweep,0,1.0)
				"Upper.R": axis = Vector3(1.0,0,-sweep)
				"Chest": axis = Vector3(0.0,sweep*0.52,0.0)
				_: continue
			for j in clip.track_get_key_count(i):
				var u := clip.track_get_key_time(i,j)/clip.length
				var turn := Quaternion(axis.normalized(),strength*axis.length()*sin(u*PI))
				clip.track_set_key_value(i,j,clip.track_get_key_value(i,j)*turn)
		library.add_animation(spell,clip)
	animator.stop()
	animator.add_animation_library("Magic",library)
	animator.play("Idle")

func points() -> int:
	return hero.passives.points(battle.level)

func unlocked(spell: String) -> bool:
	return battle.unlocked(spell)

func clear() -> void:
	chain = ""
	prepared_spell = ""
	message_time = 0
	ui.request_autosave()

func prepare(key: String) -> void:
	if get_tree().paused or arena.won or arena.life <= 0:
		return
	hero.skill_used.emit()
	message_time = 0
	chain = key if chain.length() == 2 else chain+key
	if chain.length()==2:
		prepared_spell = Catalog.for_chain(chain)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or arena.won or arena.life <= 0:
		return
	var key := Bindings.pressed_slot(event)
	match key:
		"": return
		"M2": clear()
		"M1":
			if not prepared_spell.is_empty():
				cast_primary(battle.aim_at(pointer,32.0))
		_: prepare(key)
	get_viewport().set_input_as_handled()

func dock_cast() -> void:
	# The pointer is over the HUD. Use a visible nearby enemy for targeted spells.
	if prepared_spell.is_empty():
		return
	var reach: float = Catalog.SPELLS[prepared_spell].range
	var enemy := battle.nearest(hero.position,reach)
	var aim: Vector3 = enemy.body.position if enemy else hero.position-hero.hero_model.global_basis.z*reach
	cast_primary(aim)

func cast_primary(aim: Vector3) -> void:
	if not prepared_spell.is_empty():
		cast_spell(prepared_spell,aim)

func _say(text: String) -> void:
	message = text
	message_time = 1.4

func spell_stats(spell: String) -> Dictionary:
	var data := Catalog.stats(spell,levels)
	if data.has("heal_fraction"):
		data.heal = arena.max_life * data.heal_fraction
	if hero.bag.skill_modifier("Mage",spell)=="triple_fireball":
		data.salvo = 3
		data.summary = "Launch three fireballs in a fan. Each explodes at the distance you aimed."
	if hero.bag.skill_modifier("Mage",spell)=="wall_ring":
		data.enclosure = true
		data.summary = "Enclose the target in four stone walls. The rising stones damage enemies inside once."
	return hero.bag.enhance("Mage",data,spell)

func cast_spell(spell: String, aim: Vector3) -> bool:
	if not Catalog.SPELLS.has(spell) or arena.won or arena.life<=0 or get_tree().paused:
		return false
	var data := spell_stats(spell)
	if not unlocked(spell):
		_say("%s unlocks at level %d" % [spell,battle.level_for(spell)])
		return false
	if spell == "Healing Waters" and arena.life >= arena.max_life:
		_say("Already at full life")
		return false
	var cost: int = data.mana
	if not ui.can_pay(cost):
		_say("Need "+ui.cost_label(cost))
		return false
	var start := battle.flat(hero.position)
	var offset := battle.flat(aim-start)
	var dir := offset.normalized() if not offset.is_zero_approx() else Vector3.FORWARD
	var target := start + offset.limit_length(data.range)
	if spell in ["Tidal Wave","Fire Blast"]:
		target = start+dir*data.range
		# Stop the front at the first wall even when the cursor is closer.
		var ray := PhysicsRayQueryParameters3D.create(start+UP,target+UP,1,[hero.get_rid()])
		var obstruction := hero.get_world_3d().direct_space_state.intersect_ray(ray) as Dictionary
		if not obstruction.is_empty():
			target = battle.flat(obstruction.position)-dir*0.16
	# Keep the wall away from the caster's feet, even on a self click.
	if spell == "Stone Wall" and start.distance_to(target)<0.95:
		target = start + dir*0.95
	if not battle.clear_path(start,target):
		_say("Blocked by terrain")
		return false
	hero.skill_used.emit()
	ui.pay(cost)
	hero.play_cast("Magic/"+spell,data.speed)
	_say(spell)
	if spell=="Fireball":
		var salvo: int = data.get("salvo",1)
		for i in salvo:
			var shot_dir := dir.rotated(UP,(i-(salvo-1)*0.5)*0.13)
			var end := battle.line_end(start,start+shot_dir*start.distance_to(target))
			_queue_cast(spell,data,start,end,shot_dir)
		return true
	if spell=="Stone Wall" and data.get("enclosure",false):
		var half_width: float = data.width*0.5
		for i in 4:
			var normal := dir.rotated(UP,i*PI/2)
			_queue_cast(spell,data,start,target+normal*half_width,normal)
		for unit in battle.nearby(target,half_width*sqrt(2.0)):
			var delta: Vector3 = unit.body.position-target
			if maxf(absf(delta.dot(dir)),absf(delta.dot(dir.cross(UP))))<=half_width:
				battle.hurt(unit,data.damage)
		return true
	var fx := SpellEffects.new()
	arena.add_child(fx)
	fx.play(spell,hero,target)
	if spell=="Fire Shield":
		if is_instance_valid(fire_ward):
			fire_ward.queue_free()
		fire_ward = fx
		return true
	if data.has("heal"):
		if data.has("blocks"):
			if is_instance_valid(ward):
				ward.queue_free()
			ward = fx
			blocks = data.blocks
		var healed: float = arena.restore_life(data.heal)
		if spell=="Healing Waters" and hero.bag.skill_modifier("Mage","Healing Waters")=="healing_ripple":
			ui.recover_resource(20)
		if healed > 0:
			_say("%s   •   +%s life" % [spell,String.num(healed,2).trim_suffix(".0")])
		return true
	_queue_cast(spell,data,start,target,dir,fx)
	return true

func _queue_cast(spell: String, data: Dictionary, start: Vector3, target: Vector3, dir: Vector3, fx: SpellEffects = null) -> void:
	if not fx:
		fx = SpellEffects.new()
		arena.add_child(fx)
		fx.play(spell,hero,target)
		if spell=="Stone Wall":
			fx.direction = dir
			fx.across = dir.cross(UP)
			fx.sample(0.0)
	var impact: float = fx.flight_time() if spell=="Fireball" else data.get("delay",0.0)
	casts.append({"spell":spell,"stats":data,"fx":fx,"start":start,"end":target,"dir":dir,
		"time":0.0,"next":impact,"remaining":data.get("ticks",1),"hits":[]})

func fire_time() -> float:
	if not is_instance_valid(fire_ward) or fire_ward.is_queued_for_deletion():
		return 0.0
	return maxf(0.0,fire_ward.lifetime-fire_ward.age)

func take_hit(amount := Encounter.MOB_DAMAGE) -> void:
	if invulnerable>0.0 or arena.life<=0 or amount<=0 or arena.won:
		return
	invulnerable = 0.47
	if fire_time()>0:
		var shield: Dictionary = Catalog.SPELLS["Fire Shield"]
		amount *= 1.0-shield.reduction
		fire_ward.lifetime -= shield.hit_penalty
		if fire_time()<=0:
			fire_ward.queue_free()
			fire_ward = null
	if blocks>0 and is_instance_valid(ward):
		blocks -= 1
		_say("Shield absorbed a hit")
		if blocks==0:
			ward.queue_free()
		return
	arena.damage_player(amount)

func _blocked(enemy: Vector3, player: Vector3) -> bool:
	for cast in casts:
		if cast.spell!="Stone Wall" or not is_instance_valid(cast.fx):
			continue
		var mid: Vector3 = cast.end
		var side: Vector3 = cast.dir.cross(UP)*cast.stats.width*0.5
		if Geometry2D.segment_intersects_segment(Vector2(enemy.x,enemy.z),Vector2(player.x,player.z),
				Vector2(mid.x-side.x,mid.z-side.z),Vector2(mid.x+side.x,mid.z+side.z)) != null:
			return true
	return false

func _hit(cast: Dictionary, unit: Encounter.Fighter) -> void:
	var stats: Dictionary = cast.stats
	if cast.spell=="Tidal Wave" and hero.bag.skill_modifier("Mage","Tidal Wave")=="frozen_wave":
		unit.stun = maxf(unit.stun,1.2)
	if stats.has("stun"):
		unit.stun = maxf(unit.stun,stats.stun)
	if stats.has("push"):
		for i in 12:
			var dest: Vector3 = unit.body.position + cast.dir*stats.push/12.0
			if not battle.clear_path(unit.body.position,dest+cast.dir*0.35):
				break
			unit.body.position = dest
	battle.hurt(unit, stats.damage)

func _advance_spell(cast: Dictionary, dt: float) -> void:
	cast.time += dt
	if not is_instance_valid(cast.fx):
		casts.erase(cast)
		return
	if cast.spell=="Arcane Bolt":
		if cast.time >= cast.next:
			var victim := battle.nearest(cast.end,1.1,false)
			if victim:
				battle.hurt(victim,8)
			casts.erase(cast)
		return
	if cast.spell=="Stone Wall":
		return
	var stats: Dictionary = cast.stats
	if cast.spell in ["Wind Gust","Tidal Wave"]:
		var front: Vector3 = cast.fx.front_at(cast.time)
		for unit in battle.enemies.duplicate():
			if unit in cast.hits:
				continue
			var delta: Vector3 = unit.body.position-front
			var inside := delta.length()<=1.5
			if cast.spell=="Tidal Wave":
				inside = absf(delta.dot(cast.dir))<0.7 and absf(delta.dot(cast.dir.cross(UP)))<stats.width*0.5
			if inside and battle.clear_path(front,unit.body.position):
				cast.hits.append(unit)
				_hit(cast,unit)
		return
	if cast.time < cast.next:
		return
	if cast.spell=="Fire Blast":
		for unit in battle.nearby(cast.start,cast.start.distance_to(cast.end)):
			var delta: Vector3 = unit.body.position-cast.start
			if delta.length()<0.45 or delta.normalized().dot(cast.dir)>=cos(0.47):
				_hit(cast,unit)
	else:
		for unit in battle.nearby(cast.end,stats.radius):
			_hit(cast,unit)
	cast.remaining -= 1
	if cast.remaining <= 0:
		casts.erase(cast)
	else:
		cast.next += stats.interval

func _physics_process(dt: float) -> void:
	if arena.life<=0 or arena.won:
		return
	invulnerable -= dt
	bolt_cooldown = maxf(0.0,bolt_cooldown-dt*hero.passives.rate("haste",0.05))
	message_time -= dt
	if not is_instance_valid(ward):
		blocks = 0
	for cast in casts.duplicate():
		_advance_spell(cast,dt)
	battle.advance(dt)
