extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const BagView = preload("res://scripts/InventoryPanel.gd")
const Slot = preload("res://scripts/InventorySlot.gd")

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
var buy: Button
var sell: Button
var selected: Slot

func open(owner_panels, on_close: Callable) -> void:
	panels = owner_panels
	name = "MarketPanel"
	size = Vector2(1280,720)
	color = Color("030910bc")
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",Style.box(Color("0b141dfc"),Color("aa905e"),10))
	Style.place(self,frame,Rect2(20,50,1240,620))
	Style.label(frame,"Inventory",Rect2(26,16,250,52),34,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	gold = Style.label(frame,"",Rect2(276,20,250,44),21,Style.GOLD,true)
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Style.label(frame,"Village Market",Rect2(562,16,400,52),34,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.button(frame,"Esc   ·   Close",Rect2(1044,21,170,42),on_close)
	bag_slots = BagView.build_backpack(frame,Vector2(26,84))
	for slot in bag_slots:
		slot.bag = panels.player.bag
		slot.comparison_hero = panels.ui.chosen_class
		slot.pressed.connect(_select.bind(slot))
		slot.moved.connect(_swap)
	var details := Panel.new()
	details.add_theme_stylebox_override("panel",Style.box(Color("111e29"),Color("374451"),7))
	Style.place(frame,details,Rect2(26,398,500,197))
	title = Style.label(details,"",Rect2(16,8,470,34),23,Style.IVORY,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stats = Style.label(details,"",Rect2(16,44,470,148),16,Style.SILVER)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	stats.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	for tier in [0,1]:
		var heading := "%s   ·   %d gold" % [Catalog.TIERS[tier],Catalog.PRICES[tier]]
		Style.label(frame,heading,Rect2(562+tier*178,70,176,24),15,Color(Catalog.COLORS[tier])).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var stock: Array[String] = panels.trade.stock
	var empty := Style.box(Color("0c151e"),Color("263542"),7)
	for i in CAPACITY:
		var cell := Rect2(562+66*(i%10),102+64*floori(i/10.0),58,56)
		if i>=stock.size():
			var space := Panel.new()
			space.add_theme_stylebox_override("panel",empty)
			Style.place(frame,space,cell)
			continue
		var slot := Slot.new()
		Style.place(frame,slot,cell)
		slot.comparison_hero = panels.ui.chosen_class
		slot.comparison_bag = panels.player.bag
		slot.display_item(stock[i],null)
		slot.pressed.connect(_select.bind(slot))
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
		slot.pressed.connect(_select.bind(slot))
		potion_slots[flask.kind] = slot
		Style.label(frame,flask.title(),Rect2(x+70,439,138,26),16,Style.IVORY).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		Style.label(frame,"%d gold" % POTION_PRICE,Rect2(x+70,465,138,26),15,Style.GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var action := Rect2(948,533,266,54)
	buy = Style.button(frame,"",action,_buy,true)
	sell = Style.button(frame,"",action,_sell,true)
	Style.label(frame,"Select a backpack item to sell it.\nNew gear arrives when you return from a map.",Rect2(562,531,380,58),15,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_refresh()
	_select(stock_slots[0])

func _refresh() -> void:
	gold.text = "Gold   %d" % panels.player.gold
	for slot in bag_slots:
		slot.display(slot.bag.slots[slot.index],panels.potion_stacks)
		slot.tooltip_text = Catalog.tooltip(slot.item,panels.ui.chosen_class) if Catalog.ITEMS.has(slot.item) else slot.text

func _swap(source: Slot, destination: Slot) -> void:
	source.bag.swap(source.index,destination.index)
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
		title.text = flask.title()
		title.add_theme_color_override("font_color",Style.IVORY)
		stats.text = "%s\nCarrying %d   ·   Trades one potion at a time" % [flask.effect(),flask.charges]
		if id==Inventory.RESERVE:
			stats.text += "\nYour class can't use this potion.\nShare it with another character through the stash."
	elif Catalog.ITEMS.has(id):
		title.text = Catalog.ITEMS[id].name
		title.add_theme_color_override("font_color",Catalog.tint(id))
		stats.text = slot.tooltip_text.substr(slot.tooltip_text.find("\n")+1)
	else:
		title.text = "Empty slot"
		title.add_theme_color_override("font_color",Style.SILVER)
		stats.text = ""
	sell.visible = slot in bag_slots and not id.is_empty()
	buy.visible = slot in stock_slots or slot in potion_slots
	if sell.visible:
		sell.disabled = flask_index>=0 and panels.potion_stacks[flask_index].charges<=0
		sell.text = "No potions left" if sell.disabled else "Sell   ·   %d gold" % _resale(id)
	if not buy.visible:
		return
	var price := _price(id)
	buy.disabled = true
	if _needs_slot(id) and not panels.player.bag.slots.has(""):
		buy.text = "Inventory full"
	elif panels.player.gold<price:
		buy.text = "Need %d more gold" % (price-panels.player.gold)
	else:
		buy.text = "Buy   ·   %d gold" % price
		buy.disabled = false

func _price(id: String) -> int:
	return POTION_PRICE if id in Inventory.FLASKS else Catalog.price(id)

func _needs_slot(id: String) -> bool:
	return Catalog.ITEMS.has(id) or not panels.player.bag.slots.has(id)

func _resale(id: String) -> int:
	return floori(_price(id)*0.5)

func _buy() -> void:
	if selected not in stock_slots and selected not in potion_slots:
		return
	var player = panels.player
	var price := _price(selected.item)
	if player.gold<price:
		return
	var flask_index := Inventory.FLASKS.find(selected.item)
	if _needs_slot(selected.item):
		var index: int = player.bag.slots.find("")
		if index<0:
			return
		player.bag.slots[index] = selected.item
	if flask_index>=0:
		panels.potion_stacks[flask_index].charges += 1
	player.gold -= price
	_refresh()
	_select(selected)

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
	else:
		selected.bag.slots[selected.index] = ""
	panels.player.gold += _resale(id)
	_refresh()
	_select(selected)
