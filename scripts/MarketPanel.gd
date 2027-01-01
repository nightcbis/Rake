extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const BagView = preload("res://scripts/InventoryPanel.gd")
const Slot = preload("res://scripts/InventorySlot.gd")
const HeroView = preload("res://scripts/HeroView.gd")

const Flask = preload("res://scripts/Flask.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const POTION_PRICE := 2
const CAPACITY := 50

var potion_slots: Array[Slot] = []
var panels
var bag_slots: Array[Slot]
var stock_slots: Array[Slot] = []
var gold: Label
var title: Label
var stats: Label
var gold_warning: Label
var warning_timer := Timer.new()
var buy: Button
var sell: Button
var selected: Slot
var character_view: HeroView
var character_portrait: TextureRect
var equipped_preview: Array[Slot] = []

func open(owner_panels, on_close: Callable) -> void:
	panels = owner_panels
	name = "MarketPanel"
	var frame := Style.window(self,Vector2(1240,620))
	Style.label(frame,"Inventory",Rect2(26,16,250,52),34,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	gold = Style.label(frame,"",Rect2(276,20,250,44),21,Style.GOLD,true)
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Style.label(frame,"Village Market",Rect2(562,16,400,52),34,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.escape_button(frame,on_close)
	bag_slots = BagView.build_backpack(frame,Vector2(26,84))
	for slot in bag_slots:
		slot.bag = panels.player.bag
		slot.comparison_hero = panels.ui.chosen_class
		slot.pressed.connect(_select.bind(slot))
		slot.context_pressed.connect(_right_click.bind(slot))
		slot.moved.connect(_swap)
	var details := Panel.new()
	details.add_theme_stylebox_override("panel",Style.box(Color("111e29"),Color("374451"),7))
	Style.place(frame,details,Rect2(26,398,500,197))
	_build_character_preview(details)
	for tier in [0,1]:
		var heading := "%s   ·   %d gold" % [Catalog.TIERS[tier],Catalog.PRICES[tier]]
		Style.label(frame,heading,Rect2(562+tier*178,70,176,24),15,Color(Catalog.COLORS[tier])).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var stock: Array[String] = panels.trade.stock
	var empty := Style.box(Color("0c151e"),Color("263542"),7)
	for i in CAPACITY:
		var cell := Rect2(562+66*(i%10),102+64*floori(i/10.0),58,56)
		var slot := Slot.new()
		Style.place(frame,slot,cell)
		slot.comparison_hero = panels.ui.chosen_class
		slot.comparison_bag = panels.player.bag
		slot.preparing_tooltip.connect(_show_price)
		slot.display_item(stock[i] if i<stock.size() else "",null)
		slot.pressed.connect(_select.bind(slot))
		slot.context_pressed.connect(_right_click.bind(slot))
		stock_slots.append(slot)
	potion_slots.resize(panels.potion_stacks.size())
	for i in panels.potion_stacks.size():
		var flask: Flask = panels.potion_stacks[i]
		var slot := Slot.new()
		var x: int = 562+flask.kind*222
		Style.place(frame,slot,Rect2(x,438,58,56))
		slot.display_item(Inventory.FLASKS[i],flask)
		slot.count.text = ""
		slot.glyph.modulate = Color.WHITE
		slot.tooltip_text = flask.description()
		slot.preparing_tooltip.connect(_show_price)
		slot.pressed.connect(_select.bind(slot))
		slot.context_pressed.connect(_right_click.bind(slot))
		potion_slots[flask.kind] = slot
		Style.label(frame,flask.title(),Rect2(x+70,439,138,26),16,Style.IVORY).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Style.label(frame,"%d gold" % POTION_PRICE,Rect2(x+70,465,138,26),15,Style.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var action := Rect2(948,533,266,54)
	buy = Style.button(frame,"",action,_buy,true)
	buy.gui_input.connect(_buy_input)
	sell = Style.button(frame,"",action,_sell,true)
	gold_warning = Style.interaction_hint(frame,"Not enough gold")
	gold_warning.position = Vector2(984,26)
	gold_warning.add_theme_color_override("font_color",Slot.ItemTooltip.UNMET_REQUIREMENT)
	warning_timer.one_shot = true
	warning_timer.ignore_time_scale = true
	warning_timer.timeout.connect(gold_warning.hide)
	add_child(warning_timer)
	Style.label(frame,"Select a backpack item to sell it.\nNew gear arrives when you return from a map.",Rect2(562,531,380,58),15,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_refresh()
	_select(stock_slots[0])

func _build_character_preview(details: Panel) -> void:
	var label := Style.label(details,"Equipped",Rect2(150,8,280,25),16,Style.GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	character_portrait = TextureRect.new()
	character_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	character_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.place(details,character_portrait,Rect2(12,30,118,158))
	character_view = HeroView.new()
	add_child(character_view)
	character_view.setup(panels.ui.chosen_class,Vector2i(236,316),0)
	character_portrait.texture = character_view.get_texture()
	var kinds := ["Helmet","Weapon","Armor","Legs","Shoes","Ring","Charm"]
	for i in kinds.size():
		var slot := Slot.new()
		slot.kind = kinds[i]
		slot.bag = panels.player.bag
		slot.comparison_hero = panels.ui.chosen_class
		slot.moved.connect(_move_equipment)
		var x := 150+((i%4)*86)
		var y := 34+((i/4)*76)
		Style.place(details,slot,Rect2(x,y,50,50))
		equipped_preview.append(slot)
	_refresh_character_preview()

func _refresh_character_preview() -> void:
	if not panels or equipped_preview.is_empty():
		return
	var kinds := ["Helmet","Weapon","Armor","Legs","Shoes","Ring","Charm"]
	for i in equipped_preview.size():
		equipped_preview[i].display_item(panels.player.bag.equipped_in(kinds[i]),null)

func _refresh() -> void:
	gold.text = "Gold   %d" % panels.player.gold
	_refresh_character_preview()
	var stock: Array[String] = panels.trade.stock
	for i in stock_slots.size():
		stock_slots[i].display_item(stock[i] if i<stock.size() else "",null)
	for slot in bag_slots:
		slot.display(slot.bag.slots[slot.index],panels.potion_stacks)
		slot.tooltip_text = Catalog.tooltip(slot.item,panels.ui.chosen_class) if Catalog.ITEMS.has(slot.item) else slot.text

func _swap(source: Slot, destination: Slot) -> void:
	source.bag.swap(source.index,destination.index)
	panels.ui.autosave_now()
	_refresh()
	_select(destination)

func _move_equipment(source: Slot, destination: Slot) -> void:
	if source.bag!=panels.player.bag or destination.bag!=panels.player.bag:
		return
	if source.kind.is_empty() and not destination.kind.is_empty():
		panels.toggle_gear(source.item,-1,source.index)
	elif not source.kind.is_empty() and destination.kind.is_empty():
		panels.toggle_gear(source.item,destination.index)
	else:
		return
	panels.ui.autosave_now()
	_refresh()
	_select(destination)

func _select(slot: Slot) -> void:
	if selected:
		selected.set_highlight(false)
	selected = slot
	slot.set_highlight(true)
	var id := slot.item
	var flask_index := Inventory.FLASKS.find(id)
	if flask_index>=0:
		var flask: Flask = panels.potion_stacks[flask_index]
		# The lower-left panel is reserved for the character preview.
	elif Catalog.ITEMS.has(id):
		pass
	sell.visible = slot in bag_slots and (flask_index>=0 or Catalog.ITEMS.has(id))
	buy.visible = slot in stock_slots or slot in potion_slots
	if sell.visible:
		sell.disabled = flask_index>=0 and panels.potion_stacks[flask_index].charges<=0
		sell.text = "No potions left" if sell.disabled else "Sell   ·   %d gold" % _resale(id)
		if Catalog.ITEMS.has(id) and not slot.bag.can_take_gear(id):
			sell.disabled = true
			sell.text = "Make room for gems"
	if not buy.visible:
		return
	buy.disabled = true
	if id.is_empty():
		buy.hide()
		return
	var price := _price(id)
	if _needs_slot(id) and not panels.player.bag.slots.has(""):
		buy.text = "Inventory full"
	elif panels.player.gold<price:
		buy.text = "Need %d more gold" % (price-panels.player.gold)
	else:
		buy.text = "Buy   ·   %d gold" % price
		buy.disabled = false

func _right_click(slot: Slot) -> void:
	_select(slot)
	if slot in bag_slots:
		_sell()
	elif slot in stock_slots or slot in potion_slots:
		_buy()

func _show_price(tooltip: Slot.ItemTooltip, id: String) -> void:
	tooltip.shop_price = _price(id)
	tooltip.affordable = panels.player.gold >= tooltip.shop_price

func _buy_input(event: InputEvent) -> void:
	# Disabled buttons still receive mouse input but don't emit pressed.
	if buy.disabled and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if selected.item and panels.player.gold < _price(selected.item):
			_warn_gold()

func _warn_gold() -> void:
	gold_warning.show()
	warning_timer.start(4.0)

func _price(id: String) -> int:
	return POTION_PRICE if id in Inventory.FLASKS else Catalog.price(id)

func _needs_slot(id: String) -> bool:
	return Catalog.ITEMS.has(id) or not panels.player.bag.slots.has(id)

func _resale(id: String) -> int:
	return floori(_price(id)*0.5)

func _buy() -> void:
	if selected.item.is_empty() or (selected not in stock_slots and selected not in potion_slots):
		return
	var player = panels.player
	var price := _price(selected.item)
	if player.gold<price:
		_warn_gold()
		return
	var flask_index := Inventory.FLASKS.find(selected.item)
	if _needs_slot(selected.item):
		var index: int = player.bag.slots.find("")
		if index<0:
			return
		player.bag.slots[index] = selected.item
	if flask_index>=0:
		panels.potion_stacks[flask_index].charges += 1
	elif selected in stock_slots:
		panels.trade.stock.erase(selected.item)
	player.gold -= price
	panels.ui.autosave_now()
	_refresh()
	_select(selected if selected.item.is_empty() else stock_slots[0])

func _sell() -> void:
	if selected not in bag_slots or selected.item.is_empty():
		return
	var id := selected.item
	if selected.bag.slots[selected.index]!=id:
		return
	var flask_index := Inventory.FLASKS.find(id)
	if flask_index>=0:
		var flask: Flask = panels.potion_stacks[flask_index]
		if flask.charges<=0:
			return
		flask.charges -= 1
		if id==Inventory.RESERVE and flask.charges==0:
			selected.bag.slots[selected.index] = ""
	elif Catalog.ITEMS.has(id):
		id = selected.bag.take_gear(selected.index)
		if id.is_empty():
			return
		if id not in panels.trade.stock and panels.trade.stock.size()<CAPACITY:
			panels.trade.stock.append(id)
	else:
		return
	panels.player.gold += _resale(id)
	panels.ui.autosave_now()
	_refresh()
	_select(selected)
