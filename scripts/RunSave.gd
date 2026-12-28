extends RefCounted

# Keep the original single save readable until that class has its own file.
static var legacy_slot := "user://rake-run.save"
const MAGIC := 0x52414B45
const VERSION := 1
const CLASSES := {"Mage":[100,0.2],"Necromancer":[80,0.15],"Rogue":[60,0.1],"Warrior":[0,0.0],"Druid":[90,0.18]}
const Combat = preload("res://scripts/CombatSave.gd")
const Court = preload("res://scripts/Court.gd")
const FX = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")

static func slot_for(hero: String) -> String:
	return legacy_slot.get_basename()+"-"+hero.to_lower()+".save"

static func saved_runs() -> Dictionary:
	# List in character-select order. A bad file cannot hide the other classes.
	var legacy := _read_file(legacy_slot)
	var runs := {}
	for hero in CLASSES:
		var path := slot_for(hero)
		var data := _read_file(path) if FileAccess.file_exists(path) else legacy
		if data.get("hero")==hero:
			runs[hero] = data
	return runs

static func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()<16 or file.get_length()>1048576:
		return {}
	if file.get_32()!=MAGIC or file.get_32()!=VERSION:
		return {}
	var length := file.get_32()
	var checksum := file.get_32()
	if length!=file.get_length()-16:
		return {}
	var payload := file.get_buffer(length)
	if hash(payload)!=checksum:
		return {}
	var data = bytes_to_var(payload)
	if not data is Dictionary or not CLASSES.has(data.get("hero")):
		return {}
	if not data.has_all(["map_id","map_seed","layout_state","position","life","charges","level","cleared",
			"velocity","travel_time","travel_start","travel_end","travel_cooldown","facing","learned","speed",
			"jump","boots","mana","max_mana","timer","intro","guarding","enemy_life","foe"]):
		return {}
	if not data.has_all(["enemies","actions","xp","invulnerable","guardians"]):
		return {}
	if not data.level is int or data.level<1 or not data.map_id is int:
		return {}
	if data.map_id not in range(Court.NAMES.size()) or data.cleared not in range(Court.SEALS+1):
		return {}
	if not data.position is Vector3 or not data.position.is_finite() or data.life<=0:
		return {}
	if not data.charges is Array or data.charges.size()!=2:
		return {}
	match data.hero:
		"Mage":
			if not data.has_all(["ranks","chain","fire","earth","blocks","bolt"]):
				return {}
		"Necromancer":
			if not data.has_all(["talents","souls","raised","harvested","lich","allies","corpses","loot","fields"]):
				return {}
		"Warrior":
			if not data.has_all(["ranks","cooldowns","rage","strikes"]):
				return {}
		"Druid":
			if not data.has_all(["ranks","cooldowns","wolf_form","bark_time","moons"]):
				return {}
		"Rogue":
			if not data.has_all(["ranks","cooldowns","poisons","spin_stats","spin_time","dash_hits"]):
				return {}
	return data

static func write_run(ui) -> Error:
	var arena = ui.get_parent()
	if arena.life<=0 or arena.won or not CLASSES.has(ui.chosen_class):
		return ERR_UNAVAILABLE
	var payload := var_to_bytes(capture(ui))
	# Keep the previous save intact until the new file can be read back.
	var slot := slot_for(ui.chosen_class)
	var temp := slot+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_32(MAGIC)
	file.store_32(VERSION)
	file.store_32(payload.size())
	file.store_32(hash(payload))
	file.store_buffer(payload)
	file.close()
	if _read_file(temp).get("hero")!=ui.chosen_class:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(slot))

# Only the character crosses a portal. A regular disk save also contains
# the current map, its encounters and any combat effects in flight.
static func capture_hero(ui) -> Dictionary:
	var arena = ui.get_parent()
	var player = arena.player
	var bag = ui.panels
	var active = arena.active_controller()
	var data := {
		"hero":ui.chosen_class,"maps_cleared":arena.maps_cleared,
		"level":arena.population.level,"xp":arena.population.xp,"guardians":arena.population.guardians_defeated,
		"travel_cooldown":player.travel_cooldown,"life":arena.life,"mana":ui.mana,
		"max_mana":ui.max_mana,"boots":bag.equipped,"learned":bag.learned,
		"charges":[bag.flasks[0].charges,bag.flasks[1].charges],
		"speed":player.speed,"jump":player.jump_speed
	}
	if not active:
		return data
	var battle = active.battle
	match ui.chosen_class:
		"Mage":
			data.ranks = active.levels
			data.chain = active.chain
			data.fire = active.fire_time()
			data.blocks = active.blocks
			data.earth = maxf(0,active.ward.lifetime-active.ward.age) if is_instance_valid(active.ward) else 0.0
			data.bolt = active.bolt_cooldown
		"Necromancer":
			data.talents = active.talents
			data.raised = active.raised
			data.harvested = active.harvested
			data.souls = active.souls
			data.lich = active.lich_time
			data.allies = []
			for unit in battle.allies:
				data.allies.append(_fighter(unit))
		"Rogue","Warrior","Druid":
			data.ranks = active.ranks
			data.cooldowns = active.cooldowns
			if arena.druid:
				data.wolf_form = active.wolf_form
				data.bark_time = active.bark_time
			elif arena.warrior:
				data.rage = active.rage
	return data

static func capture(ui) -> Dictionary:
	var arena = ui.get_parent()
	var court = arena.get_node("Court")
	var player = arena.player
	var data := capture_hero(ui)
	data.merge({
		"map_id":court.map_id,"map_seed":court.map_seed,"layout_state":court.layout_state,
		"cleared":arena.cleared,"intro":arena.intro,"explored":ui.minimap.snapshot(),
		"guarding":arena.guarding,"foe":arena.foe.position,"enemy_life":arena.enemy_life,"timer":arena.timer,
		"position":player.position,"velocity":player.velocity,"travel_time":player.travel_time,
		"travel_start":player.travel_start,"travel_end":player.travel_end,"facing":player.hero_model.rotation.y
	})
	var battle = arena.population
	data.patrol_state = battle.patrol_rng.state
	data.enemies = []
	for unit in battle.enemies:
		data.enemies.append(_fighter(unit))
	var active = arena.active_controller()
	if not active:
		return data
	Combat.capture(active,data)
	if arena.necromancer:
		data.corpses = []
		for body in battle.corpses:
			data.corpses.append(body.position)
		data.loot = []
		for drop in battle.loot:
			data.loot.append([drop.orb.position,drop.value,drop.age])
	elif arena.rogue:
		data.poisons = []
		for entry in active.poisons:
			var index: int = battle.enemies.find(entry.target)
			if index>=0:
				data.poisons.append([index,entry.damage,entry.time,entry.remaining])
	return data

static func _fighter(unit) -> Dictionary:
	return {"kind":unit.kind,"at":unit.body.position,"yaw":unit.body.rotation.y,"hp":unit.hp,
		"delay":unit.delay,"stun":unit.stun,"alert":unit.alert,"expiry":unit.expiry,
		"plague":unit.plague,"tick":unit.plague_tick,"seal":unit.seal,"home":unit.home,
		"destination":unit.destination,"rest":unit.rest,"elapsed":unit.elapsed}

static func _apply_fighter(unit, state: Dictionary) -> void:
	unit.body.position = state.at
	unit.body.rotation.y = state.yaw
	unit.hp = state.hp
	unit.delay = state.delay
	unit.stun = state.stun
	unit.alert = state.alert
	unit.expiry = state.expiry
	unit.plague = state.plague
	unit.plague_tick = state.tick
	unit.home = state.get("home",state.at)
	unit.destination = state.get("destination",state.at)
	unit.rest = state.get("rest",0.0)
	unit.elapsed = state.get("elapsed",0.0)
	if unit.bar:
		unit.bar.value = unit.hp

static func restore(ui, data: Dictionary) -> void:
	var arena = ui.get_parent()
	var player = arena.player
	arena.cleared = data.cleared
	for i in arena.cleared:
		arena.get_node("Court").gates[i].queue_free()
	arena.intro = data.intro
	arena.guarding = data.guarding
	arena.timer = data.timer
	arena.foe.position = data.foe
	arena.foe.visible = data.guarding
	player.position = data.position
	ui.minimap.restore(data.get("explored",PackedByteArray()))
	player.velocity = data.velocity
	player.travel_time = data.travel_time
	player.travel_start = data.travel_start
	player.travel_end = data.travel_end
	if player.travel_time>0 and player.travel_name in ["Blink","Mist Form"]:
		player.hide()
	player.hero_model.rotation.y = data.facing
	restore_hero(ui,data)
	var active = arena.active_controller()
	_restore_encounter(arena.population,data)
	if active:
		Combat.restore(active,data)
	arena.enemy_life = data.enemy_life
	arena._refresh()

static func restore_hero(ui, data: Dictionary, arriving := false) -> void:
	var arena = ui.get_parent()
	var player = arena.player
	arena.maps_cleared = data.get("maps_cleared",0)
	player.travel_cooldown = data.travel_cooldown
	player.speed = data.speed
	player.jump_speed = data.jump
	arena.get_node("Camera3D").position = player.position+Vector3(0,9,10)
	arena.life = data.life
	ui.max_mana = data.max_mana
	ui.mana = data.mana
	ui.panels.equipped = data.boots
	ui.panels.learned.assign(data.learned)
	for i in 2:
		ui.panels.flasks[i].charges = data.charges[i]
	arena.population.level = data.level
	arena.population.xp = data.get("xp",0)
	arena.population.guardians_defeated = data.get("guardians",0)
	var active = arena.active_controller()
	if active:
		_restore_class(active,data,arriving)
		active.hud.shown_level = data.level
		active.hud._refresh()
	arena._refresh()

static func _restore_class(active, data: Dictionary, arriving: bool) -> void:
	var battle = active.battle
	match data.hero:
		"Mage":
			active.levels.assign(data.ranks)
			active.chain = data.chain
			active.prepared_spell = Catalog.for_chain(data.chain)
			active.bolt_cooldown = data.bolt
			if data.fire>0:
				active.fire_ward = _ward(active,"Fire Shield",data.fire)
			if data.earth>0 and data.blocks>0:
				active.ward = _ward(active,"Earth Shield",data.earth)
				active.blocks = data.blocks
		"Necromancer":
			active.talents.assign(data.talents)
			active.souls = data.souls
			active.raised = data.raised
			active.harvested = data.harvested
			if data.lich>0:
				active._enter_lich(data.lich)
			for state in data.allies:
				if arriving:
					var angle: float = TAU*battle.allies.size()/maxi(1,data.allies.size())
					state.at = active.hero.position+Vector3.RIGHT.rotated(Vector3.UP,angle)*1.24
				var ally = battle.summon(state.kind,state.at)
				if ally:
					_apply_fighter(ally,state)
		"Rogue","Warrior","Druid":
			active.ranks.assign(data.ranks)
			active.cooldowns = data.cooldowns
			if data.hero=="Druid":
				active.set_form(data.wolf_form,false)
				active.bark(data.bark_time)
			else:
				active.hud._update_details()
			if data.hero=="Warrior":
				active.rage = data.rage

static func _restore_encounter(battle, data: Dictionary) -> void:
	var arena = battle.arena
	var active = battle.master
	var focused: int = 0 if data.intro else data.cleared+1
	for state in data.get("enemies",[]):
		var seal: int = state.get("seal",focused if state.kind=="Guardian" else -1)
		var is_boss: bool = data.guarding and seal==focused
		var unit = battle.spawn(state.at,seal,arena.foe if is_boss else null)
		if is_boss:
			battle.boss = unit
		_apply_fighter(unit,state)
		if unit.plague>0:
			active.effect("Blight",state.at,state.at,unit.plague,unit.body)
	if data.has("patrol_state"):
		battle.patrol_rng.state = data.patrol_state
	else:
		# Older saves stored only groups that had appeared. Append the remaining
		# residents after all survivors to preserve attack and poison indices.
		var last: int = focused if data.guarding else data.cleared
		for seal in range(last+1,battle.court.SEALS+1):
			battle.spawn(battle.court.path[seal*5],seal)
			for lane in range(1,3):
				battle.spawn(battle.court.patrol_sites[(seal-1)*3+lane])
	if data.hero=="Necromancer":
		for at in data.corpses:
			battle._make_corpse(at)
		for item in data.loot:
			battle._make_soul(item[0],item[1])
			battle.loot.back().age = item[2]
			battle.loot.back().orb.position = item[0]
	elif data.hero=="Rogue":
		for item in data.poisons:
			active._poison(battle.enemies[item[0]],item[1])
			active.poisons.back().time = item[2]
			active.poisons.back().remaining = item[3]

static func _ward(active, spell: String, remaining: float) -> Node3D:
	var shield := FX.new()
	active.arena.add_child(shield)
	shield.play(spell,active.hero,active.hero.position)
	shield.age = shield.lifetime-remaining
	return shield
