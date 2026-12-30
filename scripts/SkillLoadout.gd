extends RefCounted

const Bindings = preload("res://scripts/Bindings.gd")
# Only these positions have input actions. The original six skill IDs happen
# to match their default slots. Additional catalog IDs can be any skill name.
const SLOTS := ["Q","E","R","T","M1","M2"]

signal changed

var catalog: Dictionary
var _battle
var _equipped := {}

func _init(book: Dictionary, battle) -> void:
	catalog = book
	_battle = battle
	for slot in SLOTS:
		_equipped[slot] = slot
	# Classes can specify an unlock order. New entries otherwise follow it.
	for skill in catalog:
		if skill not in battle.unlocks:
			battle.unlocks.append(skill)

func skill_for(slot: String) -> String:
	return _equipped.get(slot,"")

func slot_for(skill: String) -> String:
	var slot = _equipped.find_key(skill)
	return slot if slot!=null else ""

func pressed_skill(event: InputEvent) -> String:
	return skill_for(Bindings.pressed_slot(event))

func action_for(skill: String) -> String:
	return Bindings.SLOTS.get(slot_for(skill),"")

func can_equip(skill: String) -> bool:
	return catalog.has(skill) and _battle.unlocked(skill)

func equip(skill: String, slot: String) -> bool:
	if slot not in SLOTS or not can_equip(skill) or skill_for(slot)==skill:
		return false
	var source := slot_for(skill)
	if source:
		_equipped[source] = _equipped[slot]
	_equipped[slot] = skill
	changed.emit()
	return true

func snapshot() -> Dictionary:
	return _equipped.duplicate()

func restore(saved: Variant) -> void:
	# Missing or obsolete layouts must not make a character unplayable.
	var layout := {}
	if saved is Dictionary:
		for slot in SLOTS:
			var skill = saved.get(slot)
			if not skill is String or not catalog.has(skill) or layout.find_key(skill)!=null:
				break
			layout[slot] = skill
	if layout.size()!=SLOTS.size():
		for slot in SLOTS:
			layout[slot] = slot
	_equipped = layout
	changed.emit()
