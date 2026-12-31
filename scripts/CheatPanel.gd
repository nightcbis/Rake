extends Panel

const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const Slot = preload("res://scripts/InventorySlot.gd")
const Flask = preload("res://scripts/Flask.gd")
const Court = preload("res://scripts/Court.gd")

var panels
var balance: Label
var amount := LineEdit.new()
var level: Label
var down: Button
var up: Button
var talent_hint: Label
var item_type := OptionButton.new()
var rarity := OptionButton.new()
var preview := Slot.new()
var title: Label
var detail: Label
var status: Label
var spawn_button: Button
var pool: Array[String] = []
var potion_index := -1
var map_unlock := OptionButton.new()

func _init(owner_panels) -> void:
	panels = owner_panels
	name = "Cheats"
	hide()
	add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.label(self,"Cheats",Rect2(0,14,604,54),36,Style.IVORY,true)
	Style.ornament(self,Vector2(302,77),265)
	balance = _label("Gold",Rect2(36,101,190,44),21,Style.GOLD)
	amount.name = "GoldAmount"
	amount.text = "100"
	amount.max_length = 7
	amount.select_all_on_focus = true
	amount.alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	amount.add_theme_font_size_override("font_size",19)
	amount.add_theme_stylebox_override("normal",Style.box(Color("14232f"),Color("51616b")))
	amount.add_theme_stylebox_override("focus",Style.box(Color("14232f"),Style.GOLD))
	amount.text_submitted.connect(func(_value: String): _give_gold())
	Style.place(self,amount,Rect2(235,101,143,44))
	Style.button(self,"Add gold",Rect2(392,101,176,44),_give_gold)
	level = _label("Level",Rect2(36,164,188,44),21,Style.GOLD)
	down = Style.button(self,"Level down",Rect2(235,164,160,44),_change_level.bind(-1))
	up = Style.button(self,"Level up",Rect2(408,164,160,44),_change_level.bind(1))
	talent_hint = _label("",Rect2(36,217,532,26),15,Style.SILVER)
	Style.ornament(self,Vector2(302,262),532)
	_label("Item type",Rect2(36,280,300,26),16,Style.GOLD)
	_label("Rarity",Rect2(364,280,200,26),16,Style.GOLD)
	for slot in Catalog.SPAWN_TYPES:
		for kind in Catalog.SPAWN_TYPES[slot]:
			var caption: String = Catalog.SLOT_LABELS.get(slot,slot)
			if kind!="Accessory":
				caption += " - "+kind
			item_type.add_item(caption)
			item_type.set_item_metadata(item_type.item_count-1,[slot,kind])
	for i in panels.potion_stacks.size():
		item_type.add_item(panels.potion_stacks[i].title())
		item_type.set_item_metadata(item_type.item_count-1,["Potion",i])
	for tier in Catalog.TIERS:
		rarity.add_item(tier)
	item_type.name = "ItemType"
	rarity.name = "Rarity"
	for option: OptionButton in [item_type,rarity]:
		option.add_theme_font_size_override("font_size",18)
		option.add_theme_color_override("font_color",Style.IVORY)
		var background := Style.box(Color("14232f"),Color("51616b"))
		background.content_margin_left = 12
		option.add_theme_stylebox_override("normal",background)
		var popup := option.get_popup()
		popup.max_size = Vector2i(340,272)
		popup.add_theme_stylebox_override("panel",Style.box(Color("111e29"),Color("947c50")))
		popup.add_theme_stylebox_override("hover",Style.box(Color("2c4253"),Style.GOLD))
		popup.add_theme_color_override("font_color",Style.IVORY)
		option.item_selected.connect(_choose_item)
	Style.place(self,item_type,Rect2(36,311,312,44))
	Style.place(self,rarity,Rect2(364,311,204,44))
	preview.comparison_hero = panels.ui.chosen_class
	preview.comparison_bag = panels.player.bag
	preview.disabled = true
	preview.add_theme_color_override("font_disabled_color",Color.TRANSPARENT)
	Style.place(self,preview,Rect2(36,379,74,74))
	title = _label("",Rect2(124,384,262,29),18,Style.IVORY)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail = _label("",Rect2(124,415,262,26),15,Style.SILVER)
	spawn_button = Style.button(self,"Spawn item",Rect2(392,391,176,49),_spawn)
	status = Style.label(self,"",Rect2(12,469,580,35),16,Style.SILVER)
	_label("Map unlocks",Rect2(36,458,300,26),16,Style.GOLD)
	for id in Court.COMBAT_COUNT:
		map_unlock.add_item(Court.NAMES[id])
		map_unlock.set_item_metadata(map_unlock.item_count-1,id)
	map_unlock.name = "MapUnlock"
	map_unlock.add_theme_font_size_override("font_size",17)
	map_unlock.add_theme_color_override("font_color",Style.IVORY)
	var map_background := Style.box(Color("14232f"),Color("51616b"))
	map_background.content_margin_left = 12
	map_unlock.add_theme_stylebox_override("normal",map_background)
	Style.place(self,map_unlock,Rect2(36,487,312,42))
	Style.button(self,"Unlock map",Rect2(364,487,204,42),_unlock_map)
	Style.button(self,"Unlock all maps",Rect2(36,536,532,42),_unlock_all_maps)
	status.position.y = 582
	Style.button(self,"Esc   ·   Back",Rect2(207,620,190,48),close)

func _label(value: String, rect: Rect2, pixels: int, hue: Color) -> Label:
	var label := Style.label(self,value,rect,pixels,hue)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func open() -> void:
	panels.pause_frame.hide()
	show()
	_choose_item()

func close() -> void:
	hide()
	panels.pause_frame.show()

func _refresh() -> void:
	var player = panels.player
	var battle = panels.arena.population
	balance.text = "Gold   %d" % player.gold
	level.text = "Level   %d / %d" % [battle.level,battle.MAX_LEVEL]
	down.disabled = battle.level<=1
	up.disabled = battle.level>=battle.MAX_LEVEL
	talent_hint.text = "Unspent talent points   ·   %d" % player.passives.points(battle.level)
	if not down.disabled and player.passives.points(battle.level-1)<0:
		talent_hint.text = "Level down will remove the most recently learned talent."
	spawn_button.disabled = not player.bag.slots.has("") and not (potion_index>=0 and player.bag.slots.has(Inventory.FLASKS[potion_index]))

func _give_gold() -> void:
	var value := amount.text.strip_edges()
	if not value.is_valid_int() or value.to_int()<=0:
		status.text = "Enter a positive whole number."
		return
	panels.player.gold += value.to_int()
	status.text = "Added %d gold." % value.to_int()
	_refresh()

func _unlock_map() -> void:
	var id: int = int(map_unlock.get_selected_metadata())
	panels.arena.unlock_map(id)
	status.text = "Unlocked %s." % Court.NAMES[id]

func _unlock_all_maps() -> void:
	panels.arena.unlock_all_maps()
	status.text = "Unlocked all maps."

func _change_level(step: int) -> void:
	var battle = panels.arena.population
	var active = panels.arena.active_controller()
	var target := clampi(battle.level+step,1,battle.MAX_LEVEL)
	if target==battle.level:
		return
	battle.level = target
	battle.xp = 0 if target==battle.MAX_LEVEL else mini(battle.xp,battle.xp_per_level-1)
	var talents = panels.player.passives
	# Selection order is a valid path, so keeping a prefix preserves connectivity.
	var excess := maxi(0,-talents.points(target))
	if excess:
		talents.restore(panels.ui.chosen_class,target,talents.chosen.slice(0,talents.chosen.size()-excess))
		talents.sync_training(active)
		panels.arena.life = minf(panels.arena.life,panels.arena.max_life)
	active.hud.shown_level = target
	active.hud.hint_level = 0
	active.hud.unlock_time = 0
	active.hud._refresh()
	panels.arena._refresh()
	status.text = "Level set to %d." % target
	if excess:
		status.text += " Removed the most recent talent."
	_refresh()

func _choose_item(_index := 0) -> void:
	var choice: Array = item_type.get_selected_metadata()
	potion_index = choice[1] if choice[0]=="Potion" else -1
	rarity.disabled = potion_index>=0
	rarity.text = "Not applicable" if rarity.disabled else Catalog.TIERS[rarity.selected]
	status.text = ""
	if potion_index>=0:
		var stack: Flask = panels.potion_stacks[potion_index]
		preview.display_item(Inventory.FLASKS[potion_index],stack)
		preview.count.text = ""
		preview.glyph.modulate = Color.WHITE
		title.text = stack.title()
		detail.text = stack.effect()
	else:
		pool = Catalog.spawn_pool(choice[0],choice[1],rarity.selected)
		_preview_gear()
	preview.add_theme_stylebox_override("disabled",preview.normal)
	title.add_theme_color_override("font_color",preview.tint)
	_refresh()
	if spawn_button.disabled:
		status.text = "Backpack full. Free a slot to spawn this item."

func _preview_gear() -> void:
	preview.display_item(pool.front(),null)
	title.text = Catalog.ITEMS[preview.item].name
	detail.text = "Ready to equip" if Catalog.can_wear(preview.item,panels.ui.chosen_class) else "Requires another class"
	if pool.size()>1:
		detail.text += "   ·   %d variants" % pool.size()

func _spawn() -> void:
	var bag: Inventory = panels.player.bag
	var id := preview.item
	if potion_index<0 and (rarity.selected<=Catalog.TIERS.find("Rare") or rarity.selected==Catalog.TIERS.find("Legendary")):
		var choice: Array = item_type.get_selected_metadata()
		id = Catalog.random_item_for(choice[0],choice[1],rarity.selected)
		preview.display_item(id,null)
		title.text = Catalog.ITEMS[id].name
		detail.text = "Ready to equip" if Catalog.can_wear(id,panels.ui.chosen_class) else "Requires another class"
	if potion_index<0 or not bag.slots.has(id):
		var index := bag.slots.find("")
		if index<0:
			status.text = "Backpack full. Free a slot to spawn this item."
			return
		bag.slots[index] = id
	var added := title.text
	status.text = "Added %s to your backpack." % added
	if potion_index>=0:
		panels.potion_stacks[potion_index].charges += 1
		panels.arena.active_controller().hud._refresh()
	elif pool.size()>1:
		pool.append(pool.pop_front())
		_preview_gear()
	_refresh()
	if spawn_button.disabled:
		status.text = "Added %s. Your backpack is now full." % added
