extends Node

const SpellEffects = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")
const Encounter = preload("res://scripts/Encounter.gd")
const MageHUD = preload("res://scripts/MageHUD.gd")
const UP := Vector3.UP
const ACTIONS := ["mage_fire","mage_earth","mage_water","mage_wind"]
@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var hero = arena.player
var panels
var hud
var battle := Encounter.new()
var levels: Array[int] = [0,0,0,0]
var chain := ""
var prepared_spell := ""
var casts: Array[Dictionary] = []
var ward: SpellEffects
var fire_ward: SpellEffects
var blocks := 0
var bolt_cooldown := 0.0
var invulnerable := 0.0
var message := ""
var message_time := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	arena.mage = self
	for hint in arena.hints:
		hint.hide()
	_build_gestures()
	add_child(battle)
	battle.unlocks = Catalog.UNLOCKS
	# Twelve level-ups fit in the same cave as the other classes' six.
	battle.xp_per_level = 50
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
	return 2+battle.guardians_defeated-levels[0]-levels[1]-levels[2]-levels[3]

func learn(element: int) -> void:
	if element >= 0 and element < levels.size() and points()>0 and levels[element]<2:
		levels[element] += 1

func unlocked(spell: String) -> bool:
	return battle.unlocked(spell)

func clear() -> void:
	chain = ""
	prepared_spell = ""
	message_time = 0

func prepare(key: String) -> void:
	if get_tree().paused or arena.won or arena.life <= 0:
		return
	message_time = 0
	chain = key if chain.length() == 2 else chain+key
	prepared_spell = Catalog.for_chain(chain)

func _unhandled_input(event: InputEvent) -> void:
	if arena.won or arena.life <= 0 or get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		for i in ACTIONS.size():
			if event.is_action_pressed(ACTIONS[i]):
				prepare(Catalog.KEYS.substr(i,1))
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and event.pressed:
		if event.is_action_pressed("mage_clear"):
			clear()
		elif event.is_action_pressed("mage_cast"):
			if chain.is_empty():
				_arcane_bolt(_aim(event.position))
			elif not prepared_spell.is_empty() and cast_spell(prepared_spell,_aim(event.position)):
				chain = ""
				prepared_spell = ""
		else:
			return
		get_viewport().set_input_as_handled()

func _aim(cursor: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var target = Plane(UP,0).intersects_ray(camera.project_ray_origin(cursor),camera.project_ray_normal(cursor))
	if target == null:
		return hero.position+Vector3.FORWARD
	var best := 32.0
	for enemy in battle.enemies:
		var feet := camera.unproject_position(enemy.body.position)
		var head := camera.unproject_position(enemy.body.position+UP*1.95)
		var distance := cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,feet,head))
		if distance < best:
			target = enemy.body.position
			best = distance
	return target

func _say(text: String) -> void:
	message = text
	message_time = 1.4

# A bare click is a free single-target attack. An incomplete recipe never fires it.
func _arcane_bolt(aim: Vector3) -> void:
	if bolt_cooldown > 0:
		return
	var start := battle.flat(hero.position)
	var target := start + battle.flat(aim-start).limit_length(10.0)
	if not battle.clear_path(start,target):
		_say("Blocked by terrain")
		return
	bolt_cooldown = 0.42
	hero.play_cast("Strike",0.38)
	var fx := SpellEffects.new()
	arena.add_child(fx)
	fx.play("Arcane Bolt",hero,target)
	casts.append({"spell":"Arcane Bolt","fx":fx,"end":target,"time":0.0,"next":fx.flight_time()})

func cast_spell(spell: String, aim: Vector3) -> bool:
	if not Catalog.SPELLS.has(spell) or arena.won or arena.life<=0 or get_tree().paused:
		return false
	var data := Catalog.stats(spell,levels)
	if not unlocked(spell):
		_say("%s unlocks at level %d" % [spell,battle.level_for(spell)])
		return false
	if spell == "Healing Waters" and arena.life >= arena.MAX_LIFE:
		_say("Already at full life")
		return false
	if ui.mana < data.mana:
		_say("Need %d mana" % data.mana)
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
	ui.mana -= data.mana
	hero.play_cast("Magic/"+spell,data.speed)
	var fx := SpellEffects.new()
	arena.add_child(fx)
	fx.play(spell,hero,target)
	_say(spell)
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
		if healed > 0:
			_say("%s   •   +%s life" % [spell,String.num(healed,2).trim_suffix(".0")])
		return true
	var impact: float = fx.flight_time() if spell=="Fireball" else data.get("delay",0.0)
	casts.append({"spell":spell,"stats":data,"fx":fx,"start":start,"end":target,"dir":dir,
		"time":0.0,"next":impact,"remaining":data.get("ticks",1),"hits":[]})
	return true

func fire_time() -> float:
	if not is_instance_valid(fire_ward) or fire_ward.is_queued_for_deletion():
		return 0.0
	return maxf(0.0,fire_ward.lifetime-fire_ward.age)

func take_hit(amount := 1.0) -> void:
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
	arena.life = maxf(0,arena.life-amount)
	arena._show_damage(hero,amount,Color.RED)
	arena._refresh()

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
	bolt_cooldown = maxf(0.0,bolt_cooldown-dt)
	message_time -= dt
	if not is_instance_valid(ward):
		blocks = 0
	for cast in casts.duplicate():
		_advance_spell(cast,dt)
	battle.advance(dt)
