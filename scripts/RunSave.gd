extends RefCounted

# Keep the original single save readable until that class has its own file.
static var legacy_slot := "user://rake-run.save"
const Passives = preload("res://scripts/Passives.gd")
const MAGIC := 0x52414B45
const VERSION := 1
const MAX_CHARACTERS := 25
const CLASSES := {"Mage":[100,0.2],"Necromancer":[80,0.15],"Rogue":[60,0.1],"Warrior":[0,0.0],"Druid":[90,0.18]}
const Combat = preload("res://scripts/CombatSave.gd")
const Court = preload("res://scripts/Court.gd")
const FX = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const Crafting = preload("res://scripts/CraftingCatalog.gd")
const Gems = preload("res://scripts/Gemcraft.gd")
const Stash = preload("res://scripts/Stash.gd")

static func slot_for(id: String) -> String:
	return legacy_slot.get_basename()+"-"+id.to_lower()+".save"

# The first slot keeps the old class filename. Display names never become paths.
static func character_id(hero: String, slot: int) -> String:
	return hero if slot==1 else "%s-%d" % [hero,slot]

static func run_id(data: Dictionary) -> String:
	return character_id(data.hero,data.get("slot",1))

static func normalized_character_name(value: String) -> String:
	return value.strip_edges().to_lower()

static func character_name_taken(value: String, ignore_id := "") -> bool:
	var wanted := normalized_character_name(value)
	if wanted.is_empty():
		return false
	var runs := saved_runs()
	for id in runs:
		if id==ignore_id:
			continue
		var data: Dictionary = runs[id]
		var stored: String = str(data.get("bag",{}).get("name",""))
		if normalized_character_name(stored)==wanted:
			return true
	return false

static func character_limit_reached() -> bool:
	return saved_runs().size()>=MAX_CHARACTERS

static func next_slot(hero: String) -> int:
	var runs := saved_runs()
	var slot := 1
	while runs.has(character_id(hero,slot)) or FileAccess.file_exists(slot_for(character_id(hero,slot))):
		slot += 1
	return slot

static func saved_runs() -> Dictionary:
	# Match filenames to the validated payload, ignoring incomplete writes.
	var runs := {}
	var directory := legacy_slot.get_base_dir()
	var prefix := legacy_slot.get_file().get_basename()+"-"
	for filename in DirAccess.get_files_at(directory):
		if not filename.begins_with(prefix) or not filename.ends_with(".save"):
			continue
		var data := _read_file(directory.path_join(filename))
		if not data.is_empty() and slot_for(run_id(data)).get_file()==filename:
			runs[run_id(data)] = data
	var legacy := _read_file(legacy_slot)
	if not legacy.is_empty() and not FileAccess.file_exists(slot_for(run_id(legacy))):
		runs[run_id(legacy)] = legacy
	# A transfer may have committed just before the game closed.
	var stash := read_stash()
	if stash.has("pending"):
		runs[run_id(stash.pending)] = stash.pending
	return runs

static func _is_progress_file(filename: String) -> bool:
	# Include interrupted writes and unreadable slots, which still reserve a name.
	var name := filename.trim_suffix(".tmp")
	if name==legacy_slot.get_file() or name==stash_path().get_file():
		return true
	var prefix := legacy_slot.get_file().get_basename()+"-"
	if not name.begins_with(prefix) or not name.ends_with(".save"):
		return false
	var parts := name.trim_prefix(prefix).trim_suffix(".save").split("-",true,1)
	var hero := parts[0].capitalize()
	if not CLASSES.has(hero):
		return false
	var slot := parts[1].to_int() if parts.size()==2 else 1
	return slot>=1 and slot_for(character_id(hero,slot)).get_file()==name

static func reset_progress(restart: Callable) -> Error:
	var directory := DirAccess.open(legacy_slot.get_base_dir())
	if not directory:
		return DirAccess.get_open_error()
	# Move all saves out of the loader's view together, including pending stash
	# transfers. Keep them recoverable until the menu reload has been accepted.
	var suffix := ".reset-%d" % Time.get_ticks_usec()
	var staged := PackedStringArray()
	var result := OK
	for name in directory.get_files():
		if not _is_progress_file(name):
			continue
		result = directory.rename(name,name+suffix)
		if result!=OK:
			break
		staged.append(name)
	if result==OK:
		result = restart.call()
	for name in staged:
		if result!=OK:
			if directory.rename(name+suffix,name)!=OK:
				push_error("Could not restore "+name+" after a failed reset.")
		elif directory.remove(name+suffix)!=OK:
			push_warning("Could not remove the retired save "+name+suffix)
	return result

static func delete_run(expected: Dictionary) -> Error:
	# A slot can be reused. Only delete the character shown in the prompt.
	if _validated_run(expected).is_empty():
		return ERR_INVALID_DATA
	var id := run_id(expected)
	if saved_runs().get(id) != expected:
		return ERR_FILE_NOT_FOUND
	var stash := read_stash()
	if stash.has("pending") and run_id(stash.pending)==id:
		var result := _finish_transfer(stash)
		if result!=OK:
			return result
	# Remove any superseded copy first so it cannot reappear in the list.
	var legacy := _read_file(legacy_slot)
	if not legacy.is_empty() and run_id(legacy)==id:
		var result := DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_slot))
		if result!=OK:
			return result
	var path := slot_for(id)
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return OK

static func _read_payload(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()<16 or file.get_length()>8*1024*1024:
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
	return data if data is Dictionary else {}

static func _read_file(path: String) -> Dictionary:
	return _validated_run(_read_payload(path))

static func _valid_zone(data: Dictionary) -> bool:
	var roads = data.get("known_roads",[])
	if not roads is Array or roads.any(func(id): return not id is int or id not in range(Court.NAMES.size())):
		return false
	if not data.get("gold_drops",[]) is Array or not data.enemies is Array:
		return false
	if not data.get("map_credited",false) is bool or not data.get("boss_defeated",false) is bool or not data.get("open_chests",[]) is Array:
		return false
	if not data.get("gear_drops",[]) is Array or not data.get("gem_drops",[]) is Array:
		return false
	for drop in data.get("gem_drops",[]):
		if not drop is Array or drop.size()!=3 or not drop[0] is Vector3 or not drop[0].is_finite():
			return false
		if not Gems.COLORS.has(drop[1]) or not drop[2] is int or drop[2]<1:
			return false
	for drop in data.get("gear_drops",[]):
		if not drop is Array or drop.size()!=2 or not drop[0] is Vector3 or not drop[0].is_finite():
			return false
		if not drop[1] is String or not Inventory.Catalog.ensure_generated(drop[1]):
			return false
	for drop in data.get("gold_drops",[]):
		if not drop is Array or drop.size()!=2 or not drop[0] is Vector3 or not drop[0].is_finite():
			return false
		if not drop[1] is int or drop[1]<1 or drop[1]>(8 if data.map_id<=Court.OUTDOOR else 3):
			return false
	return true

static func _validated_run(data: Dictionary) -> Dictionary:
	if not CLASSES.has(data.get("hero")):
		return {}
	if not data.get("slot",1) is int or data.get("slot",1)<1:
		return {}
	if not data.has_all(["map_id","map_seed","layout_state","position","life","charges","level","cleared",
			"velocity","travel_time","travel_start","travel_end","travel_cooldown","facing","learned","speed",
			"boots","mana","max_mana","timer","intro","guarding","enemy_life","foe"]):
		return {}
	if not data.has_all(["enemies","actions","xp","invulnerable","guardians"]):
		return {}
	if not data.level is int or data.level<1 or not data.map_id is int:
		return {}
	var tree := Passives.new()
	if data.level>Passives.MAX_LEVEL or not data.get("passives",[]) is Array or not tree.restore(data.hero,data.level,data.get("passives",[])):
		return {}
	if not tree.gems.restore(data.get("gemcraft",{}),tree.socket_open):
		return {}
	if data.has("visited_maps") and (not data.visited_maps is Array or data.visited_maps.any(func(id): return not id is int or id not in range(Court.NAMES.size()))):
		return {}
	if data.map_id not in range(Court.NAMES.size()) or data.cleared not in range(Court.SEALS+1):
		return {}
	var zones = data.get("zones",{})
	if not zones is Dictionary or not data.get("return_map",{}) is Dictionary:
		return {}
	for id in zones:
		var zone = zones[id]
		if not id is int or id==data.map_id or id not in range(Court.NAMES.size()) or not zone is Dictionary:
			return {}
		if zone.get("map_id")!=id or not zone.has_all(["map_seed","layout_state","cleared","intro","guarding","timer","foe","enemy_life","enemies","explored"]):
			return {}
		if zone.has("zones") or zone.has("hero") or zone.cleared not in range(Court.SEALS+1):
			return {}
		if not _valid_zone(zone) or not zone.explored is PackedByteArray:
			return {}
	if not _valid_zone(data):
		return {}
	if not data.get("return_map",{}).is_empty():
		var trip: Dictionary = data.return_map
		if data.map_id!=Court.VILLAGE or not zones.has(trip.get("map_id")) or not trip.get("position") is Vector3 or not trip.position.is_finite():
			return {}
	if data.map_id == Court.VILLAGE and (data.cleared != 0 or data.guarding or data.intro):
		return {}
	if data.has("checkpoint") and (not data.checkpoint is Vector3 or not data.checkpoint.is_finite()):
		return {}
	if not data.position is Vector3 or not data.position.is_finite() or data.life<=0:
		return {}
	if not data.charges is Array or data.charges.size() not in [2,3]:
		return {}
	for amount in data.charges:
		if not amount is int or amount<0:
			return {}
	if data.has("bag"):
		if not data.bag is Dictionary:
			return {}
		Inventory.restore_moved_slots(data.bag,data.hero)
		if not Inventory.valid(data.bag):
			return {}
	var has_reserve: bool = data.has("bag") and data.bag.slots.has(Inventory.RESERVE)
	if has_reserve!=(data.charges.size()==3 and data.charges[2]>0):
		return {}
	if not data.get("gold",0) is int or data.get("gold",0)<0:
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
	var id := character_id(ui.chosen_class,ui.character_slot)
	var runs := saved_runs()
	if not runs.has(id) and runs.size()>=MAX_CHARACTERS:
		return ERR_ALREADY_EXISTS
	var nickname: String = arena.player.bag.character_name
	if not nickname.is_empty() and character_name_taken(nickname,id):
		return ERR_ALREADY_EXISTS
	if _finish_transfer(read_stash()) != OK:
		return ERR_FILE_CANT_WRITE
	var data := capture(ui)
	return _write_file(slot_for(run_id(data)),data)

static func _write_file(slot: String, data: Dictionary) -> Error:
	var payload := var_to_bytes(data)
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
	var written := _read_file(temp) if data.has("hero") else _read_payload(temp)
	if written.is_empty():
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(slot))

static func stash_path() -> String:
	return legacy_slot.get_basename()+".stash"

static func read_stash() -> Dictionary:
	if not FileAccess.file_exists(stash_path()):
		return {"gold":0,"potions":[0,0,0],"slots":Stash.initial_slots([0,0,0])}
	var data := _read_payload(stash_path())
	if not data.has("slots") and not data.has("extra_tabs") and Stash.valid_potions(data.get("potions")):
		data.slots = Stash.initial_slots(data.potions)
	if not _valid_stash(data):
		return {}
	if data.has("pending") and (not data.pending is Dictionary or _validated_run(data.pending).is_empty()):
		return {}
	return data

static func _valid_stash(data: Dictionary) -> bool:
	return data.get("gold") is int and data.gold>=0 and Stash.valid_slots(data)

# Commit both inventories in one atomic rename. If interrupted while updating
# the character slot, saved_runs uses the bundled character until the next write.
static func _finish_transfer(stash: Dictionary) -> Error:
	if not stash.has("pending"):
		return OK
	var result := _write_file(slot_for(run_id(stash.pending)),stash.pending)
	if result != OK:
		return result
	stash.erase("pending")
	return _write_file(stash_path(),stash)

static func save_transfer(ui, before: Dictionary, after: Dictionary, backpack: Array = []) -> Error:
	var arena = ui.get_parent()
	if arena.life<=0 or arena.won or arena.get_node("Court").map_id!=Court.VILLAGE:
		return ERR_UNAVAILABLE
	var current := read_stash()
	if current.is_empty() or current != before or _finish_transfer(current)!=OK:
		return ERR_FILE_CANT_WRITE
	if not _valid_stash(after):
		return ERR_INVALID_DATA
	var price := Stash.tab_cost(current,after)
	if price<0:
		return ERR_INVALID_DATA
	var data := capture(ui)
	if not backpack.is_empty():
		data.bag.slots = backpack.duplicate()
	if Stash.gear_counts(current,arena.player.bag.slots)!=Stash.gear_counts(after,data.bag.slots):
		return ERR_INVALID_DATA
	data.gold += current.gold-after.gold-price
	if data.gold<0:
		return ERR_INVALID_DATA
	var potions := Stash.potion_totals(current)
	var new_potions := Stash.potion_totals(after)
	for i in ui.panels.potion_stacks.size():
		var kind: int = ui.panels.potion_stacks[i].kind
		if i>=Inventory.HOTBAR.size() and new_potions[kind]<potions[kind]:
			return ERR_INVALID_DATA
		data.charges[i] += potions[kind]-new_potions[kind]
		potions[kind] = new_potions[kind]
		if data.charges[i]<0:
			return ERR_INVALID_DATA
	if potions!=new_potions or _validated_run(data).is_empty():
		return ERR_INVALID_DATA
	var transaction := {"gold":after.gold,"potions":after.potions,"slots":after.slots,"pending":data}
	if after.has("extra_tabs"):
		transaction.extra_tabs = after.extra_tabs
	var result := _write_file(stash_path(),transaction)
	if result != OK:
		return result
	_finish_transfer(transaction)
	arena.player.gold = data.gold
	arena.player.bag.slots.assign(data.bag.slots)
	for i in ui.panels.potion_stacks.size():
		ui.panels.potion_stacks[i].charges = data.charges[i]
	arena.active_controller().hud._refresh()
	return OK

# Only the character crosses a portal. A regular disk save also contains
# the current map, its encounters and any combat effects in flight.
static func capture_hero(ui) -> Dictionary:
	var arena = ui.get_parent()
	var player = arena.player
	var bag = ui.panels
	var active = arena.active_controller()
	var data := {
		"hero":ui.chosen_class,"slot":ui.character_slot,"maps_cleared":arena.maps_cleared,
		"visited_maps":arena.visited_maps.duplicate(),
		"gold":player.gold,"passives":player.passives.chosen.duplicate(),
		"gemcraft":player.passives.gems.snapshot(),
		"crafting_resources":player.get_meta("crafting_resources",{}).duplicate(),
		"bag":player.bag.snapshot(),
		"level":arena.population.level,"xp":arena.population.xp,"guardians":arena.population.guardians_defeated,
		"travel_cooldown":player.travel_cooldown,"life":arena.life,"mana":ui.mana,
		"max_mana":ui.max_mana,"boots":bag.equipped,"learned":bag.learned,
		"charges":bag.potion_stacks.map(func(flask): return flask.charges),
		"speed":player.speed,"base_speed":player.base_speed
	}
	if not active:
		return data
	var battle = active.battle
	if ui.chosen_class!="Mage":
		data.skill_slots = active.loadout.snapshot()
		data.cooldowns = active.cooldowns.duplicate()
	match ui.chosen_class:
		"Mage":
			data.ranks = active.levels
			data.chain = active.chain
			if active.chain.length()==1:
				data.previous_spell = active.prepared_spell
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
				var ally := _fighter(unit)
				ally.raise_bonus = unit.raise_bonus
				data.allies.append(ally)
		"Rogue","Warrior","Druid":
			data.ranks = active.ranks
			if arena.druid:
				data.wolf_form = active.wolf_form
				data.bark_time = active.bark_time
			elif arena.warrior:
				data.rage = active.rage
	return data

static func capture(ui) -> Dictionary:
	var arena = ui.get_parent()
	var player = arena.player
	var data := capture_hero(ui)
	data.merge(capture_zone(ui))
	data.zones = arena.zones.duplicate()
	data.last_map = arena.last_map
	data.checkpoint = arena.checkpoint
	data.return_map = ui.town_portal.return_map.duplicate()
	if ui.panels.trade:
		data.market_stock = ui.panels.trade.stock.duplicate()
	elif ui.town_portal.visit_stock is Array:
		data.visit_stock = ui.town_portal.visit_stock.duplicate()
	data.merge({
		"position":player.position,"velocity":player.velocity,"travel_time":player.travel_time,
		"travel_start":player.travel_start,"travel_end":player.travel_end,"facing":player.hero_model.rotation.y
	})
	var active = arena.active_controller()
	if active:
		Combat.capture(active,data)
	return data

# Inactive zones never contain another zone or a stale copy of the character.
static func capture_zone(ui) -> Dictionary:
	var arena = ui.get_parent()
	var court = arena.get_node("Court")
	var data := {
		"map_id":court.map_id,"map_credited":arena.map_credited,"map_seed":court.map_seed,"layout_state":court.layout_state,
		"cleared":arena.cleared,"intro":arena.intro,"explored":ui.minimap.snapshot(),
		"known_roads":court.known_roads.duplicate(),
		"guarding":arena.guarding,"foe":arena.foe.position,"enemy_life":arena.enemy_life,"timer":arena.timer
	}
	var battle = arena.population
	if battle.court.dungeon:
		data.open_chests = []
		for i in battle.court.dungeon.chests.size():
			if not battle.court.dungeon.chests[i].visible:
				data.open_chests.append(i)
		data.boss_defeated = battle.court.dungeon.boss_defeated
	data.gold_drops = []
	for drop in battle.gold_drops:
		data.gold_drops.append([drop.position,drop.amount])
	data.gem_drops = []
	for drop in battle.gem_drops:
		data.gem_drops.append([drop.position,drop.color,drop.amount])
	data.gear_drops = []
	for drop in battle.gear_drops:
		data.gear_drops.append([drop.position,drop.item])
	data.patrol_state = battle.patrol_rng.state
	data.enemy_attacks = []
	for attack in battle.attacks:
		data.enemy_attacks.append(attack.capture())
	data.enemies = []
	for unit in battle.enemies:
		data.enemies.append(_fighter(unit))
	var active = arena.active_controller()
	if not active:
		return data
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
	var state := {"kind":unit.kind,"at":unit.body.position,"yaw":unit.body.rotation.y,"hp":unit.hp,
		"delay":unit.delay,"stun":unit.stun,"alert":unit.alert,
		"plague":unit.plague,"tick":unit.plague_tick,"seal":unit.seal,"home":unit.home,
		"destination":unit.destination,"rest":unit.rest,"elapsed":unit.elapsed}
	state.maximum = unit.maximum
	unit.capture_action(state)
	return state

static func _apply_fighter(unit, state: Dictionary) -> void:
	unit.body.position = state.at
	unit.body.rotation.y = state.yaw
	unit.hp = state.hp
	unit.delay = state.delay
	unit.stun = state.stun
	unit.alert = state.alert
	unit.plague = state.plague
	unit.plague_tick = state.tick
	unit.home = state.get("home",state.at)
	unit.destination = state.get("destination",state.at)
	unit.rest = state.get("rest",0.0)
	unit.elapsed = state.get("elapsed",0.0)
	unit.restore_action(state)
	if unit.bar:
		unit.bar.value = unit.hp

static func restore(ui, data: Dictionary) -> void:
	var arena = ui.get_parent()
	var player = arena.player
	arena.cleared = data.cleared
	var court = arena.get_node("Court")
	if court.dungeon:
		court.dungeon.boss_defeated = data.get("boss_defeated",false)
		for index in data.get("open_chests",[]):
			if index in range(court.dungeon.chests.size()):
				court.dungeon.chests[index].hide()
	else:
		for i in arena.cleared:
			court.gates[i].queue_free()
	arena.intro = data.intro
	arena.guarding = data.guarding
	arena.timer = data.timer
	arena.foe.position = data.foe
	arena.foe.visible = data.guarding
	var arriving: bool = not arena.destination.is_empty()
	if not arriving:
		player.position = data.position
		player.velocity = data.velocity
		player.travel_time = data.travel_time
		player.travel_start = data.travel_start
		player.travel_end = data.travel_end
		if player.travel_time>0 and player.travel_name in ["Blink","Mist Form"]:
			player.hide()
		player.hero_model.rotation.y = data.facing
	court.known_roads.assign(data.get("known_roads",[]))
	ui.minimap.restore(data.get("explored",PackedByteArray()))
	restore_hero(ui,data,arriving)
	var active = arena.active_controller()
	_restore_encounter(arena.population,data)
	if active and not arriving:
		Combat.restore(active,data)
	arena.enemy_life = roundi(arena.population.boss.hp) if arena.population.boss else data.enemy_life
	if court.map_id!=Court.VILLAGE and arena.portal_open():
		# Older saves deferred the award until travel. Never credit a restored kill twice.
		arena.map_credited = data.get("map_credited",false)
		arena.map_completed()
	arena._refresh()

static func restore_hero(ui, data: Dictionary, arriving := false) -> void:
	ui.character_slot = data.get("slot",1)
	var arena = ui.get_parent()
	var player = arena.player
	arena.maps_cleared = data.get("maps_cleared",0)
	arena.visited_maps.assign(data.get("visited_maps",[Court.VILLAGE]))
	if Court.VILLAGE not in arena.visited_maps:
		arena.visited_maps.append(Court.VILLAGE)
	player.gold = data.get("gold",0)
	player.set_meta("crafting_resources",Crafting.restore(data.get("crafting_resources",{})))
	player.passives.restore(data.hero,data.level,data.get("passives",[]))
	player.travel_cooldown = data.travel_cooldown
	ui.get_node("Crosshair")._follow()
	arena.life = data.life
	ui.max_mana = data.max_mana
	ui.mana = data.mana
	player.bag.restore(data.get("bag",{}),data.boots)
	player.passives.gems.restore(data.get("gemcraft",{}),player.passives.socket_open)
	player.base_speed = data.get("base_speed",data.speed)
	if not data.has("base_speed"):
		# Older saves included exactly one speed per equipped speed affix.
		for id in player.bag.worn:
			if Inventory.GEAR[id].mods.has("speed"):
				player.base_speed -= 1.0
	# Move relics made by an older build from the crafting ledger into the bag.
	var resources: Dictionary = player.get_meta("crafting_resources",{})
	for relic in Crafting.ITEMS:
		var remaining: int = int(resources.get(relic,0))
		while remaining>0:
			var destination: int = player.bag.slots.find("")
			if destination<0:
				break
			player.bag.slots[destination] = relic
			remaining -= 1
		if remaining>0:
			resources[relic] = remaining
		else:
			resources.erase(relic)
	player.set_meta("crafting_resources",resources)
	ui.panels.learned.assign(data.learned)
	for i in data.charges.size():
		ui.panels.potion_stacks[i].charges = data.charges[i]
	arena.population.level = data.level
	arena.population.xp = data.get("xp",0)
	arena.population.guardians_defeated = data.get("guardians",0)
	var active = arena.active_controller()
	if active:
		_restore_class(active,data,arriving)
		active.hud.shown_level = data.level
		if data.hero!="Mage":
			active.loadout.restore(data.get("skill_slots"))
		active.hud._update_details()
		active.hud._refresh()
	arena._refresh()

static func _restore_class(active, data: Dictionary, arriving: bool) -> void:
	var battle = active.battle
	if data.hero!="Mage":
		# Newly introduced skills start ready, including on older characters.
		var saved: Dictionary = data.get("cooldowns",{})
		for skill in active.cooldowns:
			active.cooldowns[skill] = saved.get(skill,0.0)
	match data.hero:
		"Mage":
			active.levels.assign(data.ranks)
			active.chain = data.chain
			active.prepared_spell = Catalog.for_chain(data.chain)
			if data.chain.length()==1 and Catalog.SPELLS.has(data.get("previous_spell","")):
				active.prepared_spell = data.previous_spell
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
				var ally = battle.summon(state.kind,state.at,state.get("raise_bonus",0))
				if ally:
					_apply_fighter(ally,state)
		"Rogue","Warrior","Druid":
			active.ranks.assign(data.ranks)
			if data.hero=="Druid":
				active.set_form(data.wolf_form,false)
				active.bark(data.bark_time)
			if data.hero=="Warrior":
				active.rage = data.rage

static func _restore_encounter(battle, data: Dictionary) -> void:
	var arena = battle.arena
	var active = battle.master
	var focused: int = 0 if data.intro else data.cleared+1
	if battle.court.dungeon:
		focused = 0
	for state in data.get("enemies",[]):
		var seal: int = state.get("seal",focused if state.kind=="Guardian" else -1)
		var is_boss: bool = data.guarding and seal==focused
		# Survivors may have walked into a portal's spawn exclusion area.
		var unit = battle._place_enemy(state.at, seal, arena.foe if is_boss else null, state.kind)
		if is_boss:
			battle.boss = unit
			battle.focus_health(unit)
		unit.home = state.get("home",state.at)
		battle.configure_resident(unit)
		_apply_fighter(unit,state)
		if state.get("maximum",0)>0 and state.maximum!=unit.maximum and state.hp>0:
			unit.hp = maxi(1,roundi(unit.maximum*state.hp/state.maximum))
			unit.bar.value = unit.hp
		if unit.plague>0:
			active.effect("Blight",state.at,state.at,unit.plague,unit.body)
	for attack in data.get("enemy_attacks", []):
		battle.restore_attack(attack)
	for drop in data.get("gold_drops",[]):
		battle.drop_gold(drop[0],drop[1])
	for drop in data.get("gem_drops",[]):
		battle.drop_particles(drop[0],drop[1],drop[2])
	for drop in data.get("gear_drops",[]):
		battle.drop_gear(drop[0],drop[1])
	if data.has("patrol_state"):
		battle.patrol_rng.state = data.patrol_state
	elif not battle.court.dungeon:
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
