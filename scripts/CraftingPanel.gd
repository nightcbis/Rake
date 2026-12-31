extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const Catalog = preload("res://scripts/CraftingCatalog.gd")
const Art = preload("res://scripts/CraftingIcon.gd")
const BagView = preload("res://scripts/InventoryPanel.gd")
const Slot = preload("res://scripts/InventorySlot.gd")

var panels
var slots: Array[Slot] = []
var amounts: Dictionary[String,Label] = {}
var craft_buttons: Dictionary[String,Button] = {}
var selected := -1
var salvage_mode := false
var salvage: Button
var preview: Label
var status: Label

func open(owner_panels, on_close: Callable) -> void:
	panels = owner_panels
	name = "CraftingPanel"
	var frame := Style.inventory_frame(self,"Crafting Table",Vector2(1140,646))
	var close := Style.button(frame,"Esc   ·   Close",Rect2(962,22,146,40),on_close)
	close.add_theme_font_size_override("font_size",17)
	_build_materials(frame)
	_build_backpack(frame)
	_build_recipes(frame)
	_refresh()

func _exit_tree() -> void:
	_set_salvage_cursor(false)

func _gui_input(event: InputEvent) -> void:
	if salvage_mode and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		cancel_salvage()
		get_viewport().set_input_as_handled()

func _set_salvage_cursor(active: bool) -> void:
	var cursor := Art.salvage_cursor() if active else null
	var hotspot := Art.SALVAGE_HOTSPOT if active else Vector2.ZERO
	Input.set_custom_mouse_cursor(cursor,Input.CURSOR_ARROW,hotspot)
	Input.set_custom_mouse_cursor(cursor,Input.CURSOR_POINTING_HAND,hotspot)

func cancel_salvage() -> void:
	if not salvage_mode:
		return
	salvage_mode = false
	_set_salvage_cursor(false)
	_apply_slot_cursor()
	salvage.text = "Salvage"
	status.text = "Salvage cancelled."

func _apply_slot_cursor() -> void:
	for slot in slots:
		slot.mouse_default_cursor_shape = Control.CURSOR_ARROW if salvage_mode or slot.item.is_empty() else Control.CURSOR_POINTING_HAND

func _left(parent: Control, title: String, rect: Rect2, pixels: int, tint: Color, display := false) -> Label:
	var label := Style.label(parent,title,rect,pixels,tint,display)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func _card(frame: Panel, rect: Rect2, tint: Color) -> Panel:
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",Style.box(Color("101d29").lerp(tint,0.04),Color("2a3640").lerp(tint,0.28),7))
	Style.place(frame,card,rect)
	return card

func _build_materials(frame: Panel) -> void:
	# Keep the crafting row ordered by progression, with Legendary before Unique.
	var tiers: Array = ["Common", "Uncommon", "Rare", "Legendary", "Unique"]
	var width := (1076.0-10*(tiers.size()-1))/tiers.size()
	for i in tiers.size():
		var key: String = tiers[i]+" Material"
		var hue := Catalog.color(key)
		var card := _card(frame,Rect2(32+i*(width+10),99,width,84),hue)
		card.tooltip_text = key
		Style.place(card,Art.icon(key),Rect2(9,9,66,66))
		_left(card,tiers[i],Rect2(82,9,width-86,28),17,hue)
		amounts[key] = _left(card,"",Rect2(82,35,width-86,39),26,Style.IVORY,true)

func _build_backpack(frame: Panel) -> void:
	_left(frame,"Backpack",Rect2(32,197,225,38),25,Style.GOLD,true)
	var hint := Style.label(frame,"Choose Salvage, then click gear",Rect2(234,197,298,38),15,Style.SILVER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slots = BagView.build_backpack(frame,Vector2(32,244))
	for slot in slots:
		slot.bag = panels.player.bag
		slot.comparison_hero = panels.ui.chosen_class
		slot.pressed.connect(_select.bind(slot.index))
		slot.context_pressed.connect(cancel_salvage)
	preview = _left(frame,"",Rect2(32,556,360,29),17,Style.IVORY)
	preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status = _left(frame,"",Rect2(32,585,366,28),15,Style.SILVER)
	salvage = Style.button(frame,"Salvage",Rect2(404,563,128,45),_begin_salvage,true)

func _build_recipes(frame: Panel) -> void:
	_left(frame,"Relics",Rect2(572,197,215,38),25,Style.GOLD,true)
	var hint := Style.label(frame,"Stored here  ·  Cannot be equipped",Rect2(788,197,320,38),15,Style.SILVER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var y := 244
	for id: String in Catalog.ITEMS:
		var recipe: Dictionary = Catalog.ITEMS[id]
		var card := _card(frame,Rect2(572,y,536,116),Catalog.color(id))
		card.tooltip_text = recipe.description
		Style.place(card,Art.icon(id),Rect2(12,14,88,88))
		_left(card,recipe.name,Rect2(115,13,204,36),23,Style.IVORY,true)
		amounts[id] = _left(card,"",Rect2(321,14,90,35),16,Style.SILVER)
		var x := 115
		for key: String in recipe.cost:
			var cost := _left(card,"%d %s" % [recipe.cost[key],key.trim_suffix(" Material")],
				Rect2(x,60,0,31),15,Catalog.color(key))
			x += ceili(cost.get_minimum_size().x)+17
		var button := Style.button(card,"Craft",Rect2(414,36,105,44),_craft.bind(id),true)
		button.add_theme_font_size_override("font_size",19)
		craft_buttons[id] = button
		y += 128

func _refresh() -> void:
	for slot in slots:
		slot.display(slot.bag.slots[slot.index],panels.potion_stacks)
	var counts: Dictionary = panels.player.get_meta("crafting_resources",{})
	for key in amounts:
		var total: int = counts.get(key,0)
		if Catalog.ITEMS.has(key):
			total = panels.player.bag.slots.count(key)+panels.player.bag.worn.count(key)
		amounts[key].text = "Owned %d" % total if Catalog.ITEMS.has(key) else str(total)
	for id in craft_buttons:
		craft_buttons[id].disabled = not Catalog.can_craft(id,counts)
	if salvage_mode:
		_apply_slot_cursor()
		return
	_select(selected)

func _select(index: int) -> void:
	if index<0 or index>=panels.player.bag.slots.size():
		return
	if salvage_mode:
		if Inventory.GEAR.has(panels.player.bag.slots[index]):
			_destroy(index)
		else:
			status.text = "Only gear can be salvaged."
		return
	selected = index
	for slot in slots:
		slot.set_highlight(slot.index==index)
	var id: String = panels.player.bag.slots[index] if index>=0 else ""
	salvage.disabled = false
	if not Inventory.GEAR.has(id):
		preview.text = "Potions cannot be salvaged" if id in Inventory.FLASKS else "Select gear to preview its material"
		preview.add_theme_color_override("font_color",Style.IVORY)
		status.text = "Salvaging permanently destroys the item."
	else:
		preview.text = Inventory.GEAR[id].name
		preview.add_theme_color_override("font_color",Inventory.Catalog.tint(id))
		status.text = "Salvage for 1 "+Catalog.material_key(id)

func _begin_salvage() -> void:
	salvage_mode = not salvage_mode
	_set_salvage_cursor(salvage_mode)
	_apply_slot_cursor()
	salvage.text = "Cancel axe" if salvage_mode else "Salvage"
	status.text = "Click gear to salvage. Right-click or Esc cancels." if salvage_mode else "Salvage cancelled."

func _destroy(index: int) -> void:
	var bag: Inventory = panels.player.bag
	var id := bag.slots[index]
	if not Inventory.GEAR.has(id) or slots[index].item!=id:
		return
	if not bag.can_take_gear(id):
		status.text = "Free a slot for the returned gems."
		return
	var counts: Dictionary = panels.player.get_meta("crafting_resources",{})
	var key := Catalog.material_key(id)
	counts[key] = counts.get(key,0)+1
	panels.player.set_meta("crafting_resources",counts)
	bag.take_gear(index)
	panels.ui.autosave_now()
	selected = -1
	_refresh()
	_apply_slot_cursor()
	preview.text = "+1 "+key
	preview.add_theme_color_override("font_color",Catalog.color(key))
	status.text = "Salvaged %s. Click another gear or cancel." % Inventory.GEAR[id].name

func _craft(id: String) -> void:
	var counts: Dictionary = panels.player.get_meta("crafting_resources",{})
	var destination: int = panels.player.bag.slots.find("")
	if destination<0:
		status.text = "Inventory full. Make room before crafting."
		return
	if not Catalog.craft(id,counts):
		return
	# Move the crafted relic from the ledger into a real backpack slot.
	counts[id] = counts.get(id,0)-1
	if counts[id]<=0:
		counts.erase(id)
	panels.player.bag.slots[destination] = id
	panels.player.set_meta("crafting_resources",counts)
	panels.ui.autosave_now()
	selected = -1
	_refresh()
	preview.text = "Crafted "+Catalog.ITEMS[id].name
	preview.add_theme_color_override("font_color",Catalog.color(id))
	status.text = "Added to your relics."
