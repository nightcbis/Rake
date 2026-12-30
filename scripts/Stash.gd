extends RefCounted

const Inventory = preload("res://scripts/Inventory.gd")
const Flask = preload("res://scripts/Flask.gd")
const CAPACITY := 50
const POTIONS := ["health","mana","rage"]

# All changes live here until both halves of the transfer can be saved together.
var original: Dictionary
var staged: Dictionary
var backpack: Array[String]
var carried: Array[Flask] = []
var stored: Array[Flask] = []
var starting_slots: Array[String]
var total_gold: int
var hero: String

func _init(panels, data: Dictionary) -> void:
	original = data
	hero = panels.ui.chosen_class
	staged = data.duplicate(true)
	starting_slots = panels.player.bag.slots.duplicate()
	backpack = starting_slots.duplicate()
	total_gold = panels.player.gold+data.gold
	for flask in panels.potion_stacks:
		carried.append(Flask.new(flask.kind,flask.amount,flask.charges,flask.percentage))
	for i in POTIONS.size():
		stored.append(Flask.new(i,Flask.STRENGTH[i],data.potions[i]))

static func initial_slots(potions: Array) -> Array[String]:
	var slots: Array[String] = []
	slots.resize(CAPACITY)
	slots.fill("")
	for i in POTIONS.size():
		if potions[i]>0:
			slots[slots.find("")] = POTIONS[i]
	return slots

static func valid_slots(data: Dictionary) -> bool:
	if not data.get("slots") is Array or data.slots.size()!=CAPACITY:
		return false
	for id in data.slots:
		if not id is String or (id!="" and not POTIONS.has(id) and not Inventory.Catalog.ensure_generated(id)):
			return false
	for i in POTIONS.size():
		if data.slots.count(POTIONS[i])!=(1 if data.potions[i]>0 else 0):
			return false
	return true

static func same_gear(before: Array, after: Array) -> bool:
	for id in Inventory.GEAR:
		if before.count(id)!=after.count(id):
			return false
	return true

func changed() -> bool:
	return staged!=original or backpack!=starting_slots

func gold(in_stash: bool) -> int:
	return staged.gold if in_stash else total_gold-staged.gold

func transfer_gold(from_stash: bool, amount: int) -> bool:
	if amount<=0 or amount>gold(from_stash):
		return false
	staged.gold += -amount if from_stash else amount
	return true

func slots(in_stash: bool) -> Array:
	return staged.slots if in_stash else backpack

func stack(in_stash: bool, index: int) -> Flask:
	var id: String = slots(in_stash)[index]
	var pos := POTIONS.find(id) if in_stash else Inventory.FLASKS.find(id)
	if pos<0:
		return null
	return stored[pos] if in_stash else carried[pos]

func _potion_slot(from_stash: bool, kind: int) -> int:
	if not from_stash:
		return staged.slots.find(POTIONS[kind])
	for i in Inventory.HOTBAR.size():
		if carried[i].kind==kind:
			return backpack.find(Inventory.FLASKS[i])
	return -1

func can_drop(from_stash: bool, source: int, to_stash: bool, target: int) -> bool:
	var id: String = slots(from_stash)[source]
	if id=="":
		return false
	if from_stash==to_stash:
		return source!=target
	var other: String = slots(to_stash)[target]
	var flask := stack(from_stash,source)
	if not flask:
		if not Inventory.GEAR.has(id):
			return false
		return other=="" or Inventory.GEAR.has(other)
	var existing := _potion_slot(from_stash,flask.kind)
	if from_stash and existing<0:
		return false
	return flask.charges>0 and (other=="" or target==existing)

# A click chooses a free cell or an existing stack. Dragging specifies a cell.
func transfer(from_stash: bool, source: int, all: bool) -> String:
	var flask := stack(from_stash,source)
	var target := -1
	if flask:
		if flask.charges==0:
			return "This potion stack is empty."
		target = _potion_slot(from_stash,flask.kind)
		if from_stash and target<0:
			return "This character cannot use "+flask.title()+"s."
	if target<0:
		target = slots(not from_stash).find("")
	if target<0:
		return "Your backpack is full." if from_stash else "The shared stash is full."
	move(from_stash,source,not from_stash,target,all)
	return ""

func move(from_stash: bool, source: int, to_stash: bool, target: int, all := true) -> void:
	if not can_drop(from_stash,source,to_stash,target):
		return
	var a := slots(from_stash)
	var b := slots(to_stash)
	var flask := stack(from_stash,source)
	if from_stash==to_stash or not flask:
		var id: String = a[source]
		a[source] = b[target]
		b[target] = id
		return
	# Each character has two hotbar flasks, even when a stack is depleted.
	# Stash potions use their actual type so Warriors never inherit mana as Rage.
	var pos := _potion_slot(from_stash,flask.kind)
	var binding: String = b[pos] if from_stash else a[source]
	if pos>=0 and target!=pos:
		b[pos] = ""
	var index := Inventory.FLASKS.find(binding)
	var amount := flask.charges if all else 1
	var change := -amount if from_stash else amount
	carried[index].charges -= change
	stored[flask.kind].charges += change
	staged.potions[flask.kind] = stored[flask.kind].charges
	b[target] = binding if from_stash else POTIONS[flask.kind]
	if flask.charges==0 and (from_stash or binding==Inventory.RESERVE):
		a[source] = ""
