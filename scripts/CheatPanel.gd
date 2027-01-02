extends Panel

const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const Slot = preload("res://scripts/InventorySlot.gd")
const Flask = preload("res://scripts/Flask.gd")
const Court = preload("res://scripts/Court.gd")
const Gems = preload("res://scripts/Gemcraft.gd")
const GemIcon = preload("res://scripts/GemIcon.gd")
const PARTICLES_PER_COLOR := 100

var panels
var balance: Label
var amount := LineEdit.new()
var level: Label
var down: Button
var up: Button
var talent_hint: Label
var item_type := OptionButton.new()
var rarity := OptionButton.new()
var preview_row := Control.new()
var preview := Slot.new()
var title: Label
var socket_count: Label
var detail: Label
var effect: Label
var status: Label
var spawn_button: Button
var randomize_button: Button
var missing_icon: Label
var pending_roll := ""
var pool: Array[String] = []
var potion_index := -1
var map_unlock := OptionButton.new()
var particles: Button
var reset_button: Button
var reset_prompt: Panel

func _init(owner_panels) -> void:
	panels = owner_panels
	name = "Cheats"
	hide()
	add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.label(self,"Cheats",Rect2(0,8,740,50),36,Style.IVORY,true)
	Style.ornament(self,Vector2(370,64),265)
	balance = _label("Gold",Rect2(36,82,280,42),21,Style.GOLD)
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
	Style.place(self,amount,Rect2(332,82,178,42))
	Style.button(self,"Add gold",Rect2(526,82,178,42),_give_gold)
	level = _label("Level",Rect2(36,136,280,42),21,Style.GOLD)
	down = Style.button(self,"Level down",Rect2(332,136,178,42),_change_level.bind(-1))
	up = Style.button(self,"Level up",Rect2(526,136,178,42),_change_level.bind(1))
	talent_hint = _label("",Rect2(36,185,668,26),15,Style.SILVER)
	Style.ornament(self,Vector2(370,224),668)
	_label("Item type",Rect2(36,236,362,26),16,Style.GOLD)
	_label("Rarity",Rect2(416,236,288,26),16,Style.GOLD)
	for slot in Catalog.SPAWN_TYPES:
		for kind in Catalog.SPAWN_TYPES[slot]:
			if not Catalog.can_wear_type(kind,panels.ui.chosen_class):
				continue
			var caption: String = Catalog.SLOT_LABELS.get(slot,slot)
			if kind!="Accessory":
				caption += " - "+kind
			item_type.add_item(caption)
			item_type.set_item_metadata(item_type.item_count-1,[slot,kind])
	for i in panels.flasks.size():
		item_type.add_item(panels.flasks[i].title())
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
	Style.place(self,item_type,Rect2(36,266,364,42))
	Style.place(self,rarity,Rect2(416,266,288,42))
	Style.place(self,preview_row,Rect2(0,320,740,100))
	preview.comparison_hero = panels.ui.chosen_class
	preview.comparison_bag = panels.player.bag
	preview.disabled = true
	preview.add_theme_color_override("font_disabled_color",Color.TRANSPARENT)
	Style.place(preview_row,preview,Rect2(36,11,80,80))
	missing_icon = Style.label(preview,"×",Rect2(0,0,80,80),58,Color("ff625e"))
	title = _label("",Rect2(130,0,384,28),18,Style.IVORY,preview_row)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	socket_count = Style.label(preview_row,"",Rect2(418,0,96,28),14,Style.GOLD)
	socket_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail = _label("",Rect2(130,28,384,72),14,Style.SILVER,preview_row)
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	randomize_button = Style.button(preview_row,"Randomize",Rect2(526,4,178,42),_randomize)
	spawn_button = Style.button(preview_row,"Spawn item",Rect2(526,56,178,42),_spawn,true)
	effect = Style.label(self,"",Rect2(36,423,668,46),15,Style.SILVER)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Style.ornament(self,Vector2(370,480),668)
	_label("Map unlocks",Rect2(36,489,300,26),16,Style.GOLD)
	for id in Court.COMBAT_COUNT:
		map_unlock.add_item(Court.NAMES[id])
		map_unlock.set_item_metadata(map_unlock.item_count-1,id)
	map_unlock.name = "MapUnlock"
	map_unlock.add_theme_font_size_override("font_size",17)
	map_unlock.add_theme_color_override("font_color",Style.IVORY)
	var map_background := Style.box(Color("14232f"),Color("51616b"))
	map_background.content_margin_left = 12
	map_unlock.add_theme_stylebox_override("normal",map_background)
	Style.place(self,map_unlock,Rect2(36,520,292,42))
	Style.button(self,"Unlock map",Rect2(342,520,158,42),_unlock_map)
	Style.button(self,"Unlock all maps",Rect2(514,520,190,42),_unlock_all_maps)
	status = Style.label(self,"",Rect2(24,566,692,30),16,Style.SILVER)
	particles = Style.button(self,"Gem particles   +%d each" % PARTICLES_PER_COLOR,Rect2(36,599,464,43),_give_particles)
	particles.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	particles.add_theme_font_size_override("font_size",19)
	for state in ["normal","pressed","hover","focus"]:
		particles.get_theme_stylebox(state).content_margin_right = 20
	for i in Gems.COLORS.size():
		Style.place(particles,GemIcon.new(Gems.COLORS.keys()[i]),Rect2(16+i*29,8,27,27))
	reset_button = Style.button(self,"Reset game",Rect2(514,599,190,43),_ask_reset)
	reset_button.name = "ResetGame"
	reset_button.add_theme_color_override("font_color",Color("ffafa1"))
	reset_button.add_theme_stylebox_override("hover",Style.box(Color("572a29"),Color("f2aa98")))
	Style.escape_button(self,close,14)

func _label(value: String, rect: Rect2, pixels: int, hue: Color, parent: Control = self) -> Label:
	var label := Style.label(parent,value,rect,pixels,hue)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func open() -> void:
	panels.pause_frame.hide()
	show()
	_choose_item()

func close() -> void:
	if reset_prompt:
		_cancel_reset()
		return
	_discard_roll()
	hide()
	panels.pause_frame.show()

func _ask_reset() -> void:
	if reset_prompt:
		return
	hide()
	reset_prompt = Panel.new()
	reset_prompt.name = "ResetGameConfirmation"
	reset_prompt.add_theme_stylebox_override("panel",Style.window_box())
	Style.place(panels.pause_panel,reset_prompt,Rect2(340,188,600,344))
	Style.label(reset_prompt,"Reset game?",Rect2(0,16,600,50),34,Style.IVORY,true)
	Style.ornament(reset_prompt,Vector2(300,78),260)
	Style.label(reset_prompt,"This permanently deletes every character and all progress,\nincluding the shared stash, its gold and all extra tabs.",Rect2(16,93,568,58),17,Style.IVORY)
	Style.label(reset_prompt,"Camera and crosshair settings will reset.\nYour controls and graphics settings will stay the same.",Rect2(16,159,568,54),16,Style.SILVER)
	Style.label(reset_prompt,"This cannot be undone.",Rect2(16,220,568,26),16,Color("ffafa1"))
	var cancel := Style.button(reset_prompt,"Cancel",Rect2(48,266,205,50),_cancel_reset)
	var confirm := Style.button(reset_prompt,"Delete all progress",Rect2(269,266,283,50),_confirm_reset)
	confirm.name = "ConfirmResetGame"
	confirm.add_theme_stylebox_override("normal",Style.box(Color("442424"),Color("bc7568")))
	confirm.add_theme_stylebox_override("hover",Style.box(Color("672d2a"),Color("f2aa98")))
	cancel.grab_focus()

func _cancel_reset() -> void:
	reset_prompt.hide()
	reset_prompt.queue_free()
	reset_prompt = null
	show()
	reset_button.grab_focus()

func _confirm_reset() -> void:
	if not reset_prompt:
		return
	if panels.ui.reset_game()!=OK:
		_cancel_reset()
		status.text = "Reset failed. Check your save folder and try again."
		return
	_discard_roll()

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
	randomize_button.disabled = potion_index>=0 or (rarity.selected==Catalog.TIERS.find("Unique") and pool.size()<=1)
	var can_stack: bool = potion_index>=0 and player.bag.slots.has(Inventory.FLASKS[potion_index])
	spawn_button.disabled = preview.item.is_empty() or (not player.bag.slots.has("") and not can_stack)

func _give_gold() -> void:
	var value := amount.text.strip_edges()
	if not value.is_valid_int() or value.to_int()<=0:
		status.text = "Enter a positive whole number."
		return
	panels.player.gold += value.to_int()
	panels.ui.request_autosave()
	status.text = "Added %d gold." % value.to_int()
	_refresh()

func _give_particles() -> void:
	var materials: Dictionary = panels.player.get_meta("crafting_resources",{})
	for color: String in Gems.COLORS:
		var key := Gems.particle(color)
		materials[key] = materials.get(key,0)+PARTICLES_PER_COLOR
	panels.player.set_meta("crafting_resources",materials)
	status.text = "Added %d gem particles of each color." % PARTICLES_PER_COLOR
	if panels.ui.autosave_now()!=OK:
		status.text = "Particles added. Autosave failed. Check storage."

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
	var talents = panels.player.passives
	# Selection order is a valid path, so keeping a prefix preserves connectivity.
	var excess := maxi(0,-talents.points(target))
	if excess and not talents.trim_to_level(target):
		status.text = "Free space in your backpack for the returned runes."
		return
	battle.level = target
	battle.xp = 0 if target==battle.MAX_LEVEL else mini(battle.xp,battle.xp_per_level-1)
	if excess:
		talents.sync_training(active)
		panels.arena.life = minf(panels.arena.life,panels.arena.max_life)
	active.hud.shown_level = target
	active.hud.hint_level = 0
	active.hud.unlock_time = 0
	active.hud._refresh()
	panels.arena._refresh()
	panels.ui.request_autosave()
	_choose_item()
	status.text = "Level set to %d." % target
	if excess:
		status.text += " Removed the most recent talent."

func _discard_roll() -> void:
	# A rejected random preview has no owner. Spawned items must stay in the catalog.
	if pending_roll:
		Catalog.ITEMS.erase(pending_roll)
		pending_roll = ""

func _choose_item(_index := 0) -> void:
	var choice: Array = item_type.get_selected_metadata()
	potion_index = choice[1] if choice[0]=="Potion" else -1
	rarity.disabled = potion_index>=0
	rarity.text = "Not applicable" if rarity.disabled else Catalog.TIERS[rarity.selected]
	pool.clear()
	if potion_index<0 and rarity.selected==Catalog.TIERS.find("Unique"):
		pool = Catalog.spawn_pool(choice[0],choice[1],rarity.selected)
		for i in pool.size():
			pool[i] = Catalog.unique_at_level(pool[i],panels.arena.population.level)
		# Shared equipment can have variants for several classes. Show the active skill first.
		var preferred := pool.find_custom(func(id): return Catalog.SKILLS[Catalog.ITEMS[id].skill][0]==panels.ui.chosen_class)
		if preferred>0:
			pool.push_front(pool.pop_at(preferred))
	_show_preview()

func _randomize() -> void:
	if randomize_button.disabled:
		return
	if pool.size()>1:
		# Fixed Uniques can only change to another design for this same item type.
		pool.push_front(pool.pop_at(randi_range(1,pool.size()-1)))
	_show_preview()

func _show_preview() -> void:
	_discard_roll()
	status.text = ""
	effect.text = ""
	if potion_index>=0:
		var stack: Flask = panels.flasks[potion_index]
		preview.display_item(Inventory.FLASKS[potion_index],stack)
		preview.count.text = ""
		preview.glyph.modulate = Color.WHITE
		title.text = stack.title()
		detail.text = stack.effect()
	else:
		var id := ""
		if rarity.selected==Catalog.TIERS.find("Unique"):
			if not pool.is_empty():
				id = pool.front()
		else:
			var choice: Array = item_type.get_selected_metadata()
			pending_roll = Catalog.random_item_for(choice[0],choice[1],rarity.selected,panels.arena.population.level)
			id = pending_roll
		preview.display_item(id,null)
		title.text = Catalog.ITEMS[id].name if id else "No uniques exist for this slot"
		detail.text = _preview_stats(id) if id else ""
		if id and Catalog.ITEMS[id].has("skill_modifier"):
			var hero: String = panels.ui.chosen_class
			var active: bool = Catalog.SKILLS[Catalog.ITEMS[id].skill][0]==hero
			effect.text = Catalog.modifier_text(id,hero)
			effect.add_theme_color_override("font_color",preview.tint if active else Style.SILVER)
	effect.visible = not effect.text.is_empty()
	preview_row.position.y = 320 if effect.visible else 344
	missing_icon.visible = preview.item.is_empty()
	var rows := 0 if detail.text.is_empty() else detail.text.count("\n")+1
	title.position.y = 36-12*rows
	var sockets := Catalog.socket_count(preview.item)
	socket_count.position.y = title.position.y
	socket_count.text = ("%d socket%s" % [sockets,"s" if sockets>1 else ""]) if sockets else ""
	title.size.x = 284 if sockets else 384
	detail.position.y = title.position.y+28
	title.add_theme_color_override("font_color",Color("ff8580") if missing_icon.visible else preview.tint)
	preview.add_theme_stylebox_override("disabled",preview.normal)
	_refresh()
	if spawn_button.disabled and preview.item:
		status.text = "Backpack full. Free a slot to spawn this item."

func _preview_stats(id: String) -> String:
	# Keep the roll visible while the pointer stays on Randomize.
	var stats := PackedStringArray()
	var skill := ""
	for key in Catalog.ITEMS[id].mods:
		var line := Catalog.describe(id,key,panels.ui.chosen_class)
		if Catalog.SKILLS.has(key):
			skill = line
		else:
			stats.append(line)
	var lines := PackedStringArray()
	for i in range(0,stats.size(),2):
		lines.append("   ·   ".join(stats.slice(i,i+2)))
	if skill:
		lines.append(skill)
	return "\n".join(lines)

func _spawn() -> void:
	var bag: Inventory = panels.player.bag
	var id := preview.item
	if id.is_empty():
		return
	if potion_index<0 or not bag.slots.has(id):
		var index := bag.slots.find("")
		if index<0:
			status.text = "Backpack full. Free a slot to spawn this item."
			return
		bag.slots[index] = id
	var added := title.text
	pending_roll = ""
	if potion_index>=0:
		panels.flasks[potion_index].charges += 1
		panels.arena.active_controller().hud._refresh()
	else:
		_randomize()
	panels.ui.request_autosave()
	_refresh()
	status.text = "Added %s to your backpack." % added
	if spawn_button.disabled:
		status.text = "Added %s. Your backpack is now full." % added
