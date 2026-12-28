extends RefCounted

# A single local run. Only data is stored, never scene objects or executable resources.
static var slot := "user://rake-run.save"
const MAGIC := 0x52414B45
const VERSION := 1
const CLASSES := {"Mage":[100,0.2],"Necromancer":[80,0.15],"Rogue":[60,0.1],"Warrior":[0,0.0],"Druid":[90,0.18]}
const Combat = preload("res://scripts/CombatSave.gd")
const Court = preload("res://scripts/Court.gd")
const FX = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")

static func read_run(path := slot) -> Dictionary:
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
	if data.hero!="Druid" and not data.has_all(["enemies","actions","xp","invulnerable","guardians"]):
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
		"Rogue":
			if not data.has_all(["ranks","cooldowns","poisons","spin_stats","spin_time","dash_hits"]):
				return {}
	return data

static func write_run(ui) -> Error:
	var arena = ui.get_parent()
	if arena.life<=0 or arena.won or ui.chosen_class.is_empty():
		return ERR_UNAVAILABLE
	var payload := var_to_bytes(capture(ui))
	# Keep the previous save intact until the new file can be read back.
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
	if read_run(temp).is_empty():
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(slot))

static func capture(ui) -> Dictionary:
	var arena = ui.get_parent()
	var court = arena.get_node("Court")
	var player = arena.player
	var bag = ui.panels
	var active = arena.active_controller()
	var data := {
		"hero":ui.chosen_class,"level":1,"map_id":court.map_id,"map_seed":court.map_seed,
		"layout_state":court.layout_state,"cleared":arena.cleared,"intro":arena.intro,
		"explored":ui.minimap.snapshot(),
		"guarding":arena.guarding,"foe":arena.foe.position,"enemy_life":arena.enemy_life,"timer":arena.timer,
		"position":player.position,"velocity":player.velocity,"travel_time":player.travel_time,
		"travel_start":player.travel_start,"travel_end":player.travel_end,
		"facing":player.hero_model.rotation.y,"travel_cooldown":player.travel_cooldown,
		"life":arena.life,"mana":ui.mana,"max_mana":ui.max_mana,"boots":bag.equipped,
		"charges":[bag.flasks[0].charges,bag.flasks[1].charges],"learned":bag.learned,
		"speed":player.speed,"jump":player.jump_speed
	}
	if not active:
		return data
	var battle = active.battle
	data.level = battle.level
	data.xp = battle.xp
	data.guardians = battle.guardians_defeated
	Combat.capture(active,data)
	data.enemies = []
	for unit in battle.enemies:
		data.enemies.append(_fighter(unit))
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
			data.corpses = []
			for body in battle.corpses:
				data.corpses.append(body.position)
			data.loot = []
			for drop in battle.loot:
				data.loot.append([drop.orb.position,drop.value,drop.age])
		"Rogue","Warrior":
			data.ranks = active.ranks
			data.cooldowns = active.cooldowns
			if arena.warrior:
				data.rage = active.rage
			else:
				data.poisons = []
				for entry in active.poisons:
					var index: int = battle.enemies.find(entry.target)
					if index>=0:
						data.poisons.append([index,entry.damage,entry.time,entry.remaining])
	return data

static func _fighter(unit) -> Dictionary:
	return {"kind":unit.kind,"at":unit.body.position,"yaw":unit.body.rotation.y,"hp":unit.hp,
		"delay":unit.delay,"stun":unit.stun,"alert":unit.alert,"expiry":unit.expiry,
		"plague":unit.plague,"tick":unit.plague_tick}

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
	if player.travel_time>0 and player.travel_name!="Dash":
		player.hide()
	player.hero_model.rotation.y = data.facing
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
	var active = arena.active_controller()
	if active:
		_restore_battle(active,data)
		Combat.restore(active,data)
		active.hud.shown_level = data.level
		active.hud._refresh()
	arena.enemy_life = data.enemy_life
	arena._refresh()

static func _restore_battle(active, data: Dictionary) -> void:
	var battle = active.battle
	battle.level = data.level
	battle.xp = data.xp
	battle.guardians_defeated = data.guardians
	for state in data.enemies:
		var unit
		if state.kind=="Guardian":
			battle.boss = battle._enemy(active.arena.foe,true)
			unit = battle.boss
		else:
			var body = battle.REVENANT.instantiate()
			battle.add_child(body)
			unit = battle._enemy(body)
		_apply_fighter(unit,state)
		if unit.plague>0:
			active.effect("Blight",state.at,state.at,unit.plague,unit.body)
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
				var ally = battle.summon(state.kind,state.at)
				if ally:
					_apply_fighter(ally,state)
			for at in data.corpses:
				battle._make_corpse(at)
			for item in data.loot:
				battle._make_soul(item[0],item[1])
				battle.loot.back().age = item[2]
				battle.loot.back().orb.position = item[0]
		"Rogue","Warrior":
			active.ranks.assign(data.ranks)
			active.cooldowns = data.cooldowns
			active.hud._update_details()
			if data.hero=="Warrior":
				active.rage = data.rage
			else:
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
