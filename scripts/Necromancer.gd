extends Node3D
const Battle = preload("res://scripts/NecroBattle.gd")
const SPEAR_DAMAGE := 2
const Undead = preload("res://scripts/Undead.gd")
const FX = preload("res://scripts/NecroFX.gd")
const HUD = preload("res://scripts/NecroHUD.gd")
const SPEAR_COOLDOWN := 0.2
const UP := Vector3.UP
# These are direct actions. Only the Mage owns an element chain.
const ACTIONS := {
	"necro_raise":"Q", "necro_explode":"E", "necro_storm":"R", "necro_lich":"T",
	"necro_spear":"M1", "necro_drain":"M2"
}
# Name, mana, targeting instructions. Lich Form consumes souls instead.
const BOOK := {
	"Q": ["Raise Skeleton",14,"Summon a fighter near the cursor for 45 seconds.\nNo corpse needed."],
	"E": ["Corpse Explosion",8,"Burst remains near the cursor. Each blast hits\nenemies within 4 metres."],
	"R": ["Plague Storm",18,"Send a poisonous cloud toward the cursor.\nInfected enemies spread the plague."],
	"T": ["Lich Form",0,"For 15 seconds, cast freely, double your army\ncapacity and raise nearby dead automatically."],
	"M1": ["Bone Spear",0,"Fire a piercing spear through enemies in a line.\nFree to cast. 200 ms cooldown."],
	"M2": ["Blood Drain",9,"Target an enemy to steal one life.\nAim at its head, body or feet."]
}
const BRANCHES := ["Lord of Bones", "Blood Ritualist", "Plaguebringer"]
const TRAITS := [
	["Legion", "Raise two more allies."],
	["Bone Archers", "Every second skeleton\nwields a bow."],
	["Ossuary", "Skeletons last until slain."],
	["Siphon", "Drain heals 2 life."],
	["Blood Pact", "Blood Drain restores\n1 HP to each ally."],
	["Second Heart", "Heal 1 life for every\n25 souls harvested."],
	["Contagion", "Plague spreads farther.\nStorm lasts 2s longer."],
	["Wither", "Infected enemies\nattack half as often."],
	["Rupture", "Infected enemies burst\nwhen killed, damaging\nnearby foes."]
]

var ui
var panels
var arena
var hero
var hud
var battle := Battle.new()
var pointer: Vector2
var souls := 0
var lich_time := 0.0
var lich: Node3D
var talents: Array[String] = []
var raised := 0
var harvested := 0
var spear_cooldown := 0.0
var invulnerable_time := 0.0
var shots: Array[Dictionary] = []
var fields: Array[Dictionary] = []
var message := ""
var message_time := 0.0

func _ready() -> void:
	pointer = get_viewport().get_mouse_position()
	arena = get_parent()
	arena.necromancer = self
	hero = arena.player
	for hint in arena.hints:
		hint.hide()
	add_child(battle)
	battle.start(self)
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
	return 1 + arena.total_seals() - talents.size()

func learn(index: int) -> void:
	if index < 0 or index >= TRAITS.size() or points() < 1 or knows(TRAITS[index][0]):
		return
	if index%3 != 0 and not knows(TRAITS[index-1][0]):
		return
	talents.append(TRAITS[index][0])
	if knows("Ossuary"):
		for ally in battle.allies:
			ally.expiry = -1.0

func capacity() -> int:
	return (6 if knows("Legion") else 4) * (2 if lich_time > 0 else 1)

func say(text: String) -> void:
	message = text
	message_time = 1.65

func collect(amount: int) -> void:
	souls = mini(100, souls+amount)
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

func raise_skeleton(at: Vector3) -> void:
	raised += 1
	battle.summon("Archer" if knows("Bone Archers") and raised%2 == 0 else "Skeleton", at)

func _transform_lich() -> bool:
	if get_tree().paused or arena.won or arena.life <= 0 or lich_time > 0:
		return false
	if souls < 100:
		say("Lich Form needs 100 souls")
		return false
	souls = 0
	_enter_lich(15.0)
	say("Lich Form   •   Free casting and double capacity")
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
	while battle.allies.size() > capacity():
		battle.lose_ally(battle.allies.back())
	effect("Ash", hero.position, hero.position, 0.68)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or arena.life <= 0 or arena.won:
		return
	if event is InputEventKey and event.echo:
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	for action in ACTIONS:
		if event.is_action_pressed(action):
			var key: String = ACTIONS[action]
			cast(key, _aim(pointer, key))
			get_viewport().set_input_as_handled()
			return

func _aim(cursor: Vector2, key: String) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var point = Plane(UP,0).intersects_ray(camera.project_ray_origin(cursor),camera.project_ray_normal(cursor))
	if point == null:
		return hero.position + Vector3.FORWARD
	if key in ["M1","M2","R"]:
		# Map points on a creature to its feet instead of the floor behind it.
		var closest := 34.0
		for enemy in battle.enemies:
			var foot := camera.unproject_position(enemy.body.position)
			var head := camera.unproject_position(enemy.body.position+UP*1.95)
			var distance := cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor,foot,head))
			if distance < closest:
				point = enemy.body.position
				closest = distance
	return point

# Clicking the dock casts too, with a nearby target since the pointer is over UI.
func dock_cast(key: String) -> void:
	var point: Vector3 = hero.position+Vector3.FORWARD*2
	var enemy := battle.nearest(hero.position,10.0)
	if enemy:
		point = enemy.body.position
	if key == "E":
		var best := 10.0
		for corpse in battle.corpses:
			var distance := corpse.position.distance_to(hero.position)
			if distance < best and battle.clear_path(hero.position,corpse.position):
				best = distance
				point = corpse.position
	cast(key,point)

func spear_damage() -> int:
	return SPEAR_DAMAGE+int(hero.bag.skill_bonus("Necromancer","Bone Spear")/battle.hp_scale)

func drain_healing() -> int:
	return (2 if knows("Siphon") else 1)+hero.bag.skill_bonus("Necromancer","Blood Drain")

func cast(key: String, aim: Vector3) -> bool:
	if not BOOK.has(key) or arena.life <= 0 or arena.won or get_tree().paused:
		return false
	if not battle.unlocked(key):
		say("%s unlocks at level %d" % [BOOK[key][0],battle.level_for(key)])
		return false
	if key == "T":
		return _transform_lich()
	var data: Array = BOOK[key]
	var mana: int = 0 if lich_time > 0 else data[1]
	if ui.mana < mana:
		say("Need %d mana" % mana)
		return false
	var start: Vector3 = battle.flat(hero.position)
	var offset := battle.flat(aim-start)
	var dir := offset.normalized() if offset.length_squared() > 0.001 else Vector3.FORWARD
	var point := start+offset.limit_length(10.0)
	var muzzle: Vector3 = hero.position+UP*1.28+dir*0.36
	match key:
		"M1":
			if spear_cooldown>0:
				return false
			spear_cooldown = SPEAR_COOLDOWN
			var end := start+dir*12.0+UP
			var seconds := end.distance_to(muzzle)/21.0
			var visual := effect("Spear", muzzle, end, seconds)
			shots.append({"visual":visual, "from":muzzle, "to":end, "at":muzzle, "t":0.0, "duration":seconds, "hits":[]})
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
			var duration := 5.2 if knows("Contagion") else 3.2
			var cloud := effect("Storm",start,start,duration)
			fields.append({"p":start, "velocity":dir*3.1, "time":duration, "tick":0.0, "fx":cloud})
		"Q":
			if battle.allies.size() >= capacity():
				say("Army at capacity")
				return false
			raise_skeleton(start+offset.limit_length(2.5))
		"E":
			var used := false
			for corpse in battle.corpses.duplicate():
				if corpse.position.distance_to(point) > 3.7 or not battle.clear_path(start,corpse.position):
					continue
				used = true
				effect("Burst",corpse.position,corpse.position,0.78)
				for enemy in battle.nearby(corpse.position,4.0):
					battle.hurt(enemy,5)
				battle.consume(corpse)
			if not used:
				say("Aim at a fallen enemy")
				return false
	ui.mana -= mana
	var clip := "Consume" if key=="M2" else ("Strike" if key=="M1" else "Channel")
	hero.play_cast(clip, 0.62)
	if lich_time > 0:
		lich.swing = 0.43
	say(data[0])
	return true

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
			for enemy in battle.nearby(field.p,2.67):
				battle.infect(enemy,2.3)
				battle.hurt(enemy,1)
		if field.time <= 0.0:
			fields.erase(field)

func _physics_process(dt: float) -> void:
	if arena.life <= 0 or arena.won:
		return
	message_time -= dt
	invulnerable_time -= dt
	spear_cooldown = move_toward(spear_cooldown,0.0,dt)
	if is_zero_approx(spear_cooldown):
		spear_cooldown = 0.0
	if lich_time > 0:
		lich.rotation.y = hero.hero_model.rotation.y
		lich_time -= dt
		if lich_time <= 0:
			_revert()
	_projectiles(dt)
	_poison(dt)
	battle.advance(dt)
