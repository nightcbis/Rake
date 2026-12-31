extends RefCounted

const Inventory = preload("res://scripts/Inventory.gd")
const Flask = preload("res://scripts/Flask.gd")
const CAPACITY := 50
const MAX_TABS := 10
const TAB_PRICE := 100
const POTIONS := ["health","mana","rage"]

# All changes live here until both halves of the transfer can be saved together.
var original: Dictionary
var staged: Dictionary
var backpack: Array[String]
var carried: Array[Flask] = []
var active_tab := 0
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

# The original grid stays in place as tab one, including on older saves.
# Gold belongs to the whole stash. Each grid has its own potion stacks.
static func tab_count(data: Dictionary) -> int:
	return 1+data.get("extra_tabs",[]).size()

static func tab_cost(before: Dictionary, after: Dictionary) -> int:
	return (tab_count(after)-tab_count(before))*TAB_PRICE

func tab(index: int) -> Dictionary:
	return staged if index==0 else staged.extra_tabs[index-1]

func select_tab(index: int) -> bool:
	if index<0 or index>=tab_count(staged):
		return false
	active_tab = index
	return true

func buy_tab() -> bool:
	if tab_count(staged)>=MAX_TABS or gold(false)<TAB_PRICE:
		return false
	if not staged.has("extra_tabs"):
		staged.extra_tabs = []
	var potions := [0,0,0]
	staged.extra_tabs.append({"slots":initial_slots(potions),"potions":potions})
	active_tab = tab_count(staged)-1
	return true

static func initial_slots(potions: Array) -> Array[String]:
	var slots: Array[String] = []
	slots.resize(CAPACITY)
	slots.fill("")
	for i in POTIONS.size():
		if potions[i]>0:
			slots[slots.find("")] = POTIONS[i]
	return slots

static func valid_potions(potions: Variant) -> bool:
	if not potions is Array or potions.size()!=POTIONS.size():
		return false
	for amount in potions:
		if not amount is int or amount<0:
			return false
	return true

static func valid_slots(data: Dictionary) -> bool:
	var extra = data.get("extra_tabs",[])
	if not extra is Array or extra.size()>=MAX_TABS:
		return false
	for page in [data]+extra:
		if not page is Dictionary or not _valid_tab(page):
			return false
	return true

static func _valid_tab(data: Dictionary) -> bool:
	if not valid_potions(data.get("potions")) or not data.get("slots") is Array or data.slots.size()!=CAPACITY:
		return false
	for id in data.slots:
		if not id is String or (id!="" and not POTIONS.has(id) and not Inventory.Gemcraft.is_item(id) and not Inventory.Catalog.ensure_generated(id)):
			return false
	for i in POTIONS.size():
		if data.slots.count(POTIONS[i])!=(1 if data.potions[i]>0 else 0):
			return false
	return true

# Validate the whole transfer, including tabs that are no longer on screen.
static func gear_counts(data: Dictionary, bag: Array) -> Dictionary:
	var counts := {}
	var grids := [bag,data.slots]
	for page in data.get("extra_tabs",[]):
		grids.append(page.slots)
	for grid in grids:
		for id in grid:
			if _transferable(id):
				counts[id] = counts.get(id,0)+1
	return counts

static func potion_totals(data: Dictionary) -> Array:
	var totals: Array = data.potions.duplicate()
	for page in data.get("extra_tabs",[]):
		for i in POTIONS.size():
			totals[i] += page.potions[i]
	return totals

static func _transferable(id: String) -> bool:
	return Inventory.GEAR.has(id) or Inventory.Gemcraft.is_item(id)

func changed() -> bool:
	return staged!=original or backpack!=starting_slots

func gold(in_stash: bool) -> int:
	return staged.gold if in_stash else total_gold-staged.gold-tab_cost(original,staged)

func transfer_gold(from_stash: bool, amount: int) -> bool:
	if amount<=0 or amount>gold(from_stash):
		return false
	staged.gold += -amount if from_stash else amount
	return true

func slots(in_stash: bool) -> Array:
	return tab(active_tab).slots if in_stash else backpack

func stack(in_stash: bool, index: int) -> Flask:
	var id: String = slots(in_stash)[index]
	var pos := POTIONS.find(id) if in_stash else Inventory.FLASKS.find(id)
	if pos<0:
		return null
	return Flask.new(pos,Flask.STRENGTH[pos],tab(active_tab).potions[pos]) if in_stash else carried[pos]

# Dropping on a tab number moves a whole stack, even with no free bag cells.
func tab_target(from_stash: bool, source: int, index: int) -> int:
	if index<0 or index>=tab_count(staged) or (from_stash and index==active_tab):
		return -1
	var dest: Array = tab(index).slots
	var flask := stack(from_stash,source)
	if flask:
		if flask.charges==0:
			return -1
		var existing := dest.find(POTIONS[flask.kind])
		if existing>=0:
			return existing
	elif not _transferable(slots(from_stash)[source]):
		return -1
	return dest.find("")

func move_to_tab(from_stash: bool, source: int, index: int) -> bool:
	var target := tab_target(from_stash,source,index)
	if target<0:
		return false
	if from_stash:
		var origin := tab(active_tab)
		var dest := tab(index)
		var kind := POTIONS.find(origin.slots[source])
		if kind>=0:
			dest.potions[kind] += origin.potions[kind]
			origin.potions[kind] = 0
		dest.slots[target] = origin.slots[source]
		origin.slots[source] = ""
		active_tab = index
	else:
		active_tab = index
		move(false,source,true,target)
	return true

func _potion_slot(from_stash: bool, kind: int) -> int:
	if not from_stash:
		return slots(true).find(POTIONS[kind])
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
		return _transferable(id) and (other=="" or _transferable(other))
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
		return "Your backpack is full." if from_stash else "This stash tab is full."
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
	tab(active_tab).potions[flask.kind] += change
	b[target] = binding if from_stash else POTIONS[flask.kind]
	if (from_stash and tab(active_tab).potions[flask.kind]==0) or (binding==Inventory.RESERVE and flask.charges==0):
		a[source] = ""
