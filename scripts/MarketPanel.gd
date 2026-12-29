extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const BagView = preload("res://scripts/InventoryPanel.gd")
const Slot = preload("res://scripts/InventorySlot.gd")

var panels
var bag_slots: Array[Slot]
var stock_slots: Array[Slot] = []
var gold: Label
var title: Label
var stats: Label
var buy: Button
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
	var stock := Catalog.stock()
	stock.shuffle()
	for tier in Catalog.TIERS.size():
		var y := 84+tier*87
		var heading := "%s   ·   %d gold" % [Catalog.TIERS[tier],Catalog.PRICES[tier]]
		Style.label(frame,heading,Rect2(562,y-4,650,24),15,Color(Catalog.COLORS[tier])).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		for id in stock:
			if Catalog.tier(id)!=tier:
				continue
			var slot := Slot.new()
			Style.place(frame,slot,Rect2(562+66*(stock_slots.size()%10),y+22,58,56))
			slot.display_item(id,null)
			slot.tooltip_text = Catalog.tooltip(id,panels.ui.chosen_class)
			slot.pressed.connect(_select.bind(slot))
			stock_slots.append(slot)
	Style.label(frame,"Select an item to inspect it.",Rect2(562,535,350,54),17,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	buy = Style.button(frame,"",Rect2(912,535,302,54),_buy,true)
	_refresh()
	_select(stock_slots[0])

func _refresh() -> void:
	gold.text = "Gold   %d" % panels.player.gold
	for slot in bag_slots:
		slot.display(slot.bag.slots[slot.index],panels.flasks)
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
	var gear := Catalog.ITEMS.has(id)
	title.text = Catalog.ITEMS[id].name if gear else (slot.text if id else "Empty slot")
	title.add_theme_color_override("font_color",Catalog.tint(id) if gear else Style.IVORY)
	stats.text = "" if not gear else slot.tooltip_text.substr(slot.tooltip_text.find("\n")+1)
	buy.visible = slot in stock_slots
	if not buy.visible:
		return
	var price := Catalog.price(id)
	buy.disabled = true
	if not panels.player.bag.slots.has(""):
		buy.text = "Inventory full"
	elif panels.player.gold<price:
		buy.text = "Need %d more gold" % (price-panels.player.gold)
	else:
		buy.text = "Buy   ·   %d gold" % price
		buy.disabled = false

func _buy() -> void:
	if selected not in stock_slots:
		return
	var player = panels.player
	var index: int = player.bag.slots.find("")
	var price := Catalog.price(selected.item)
	if index<0 or player.gold<price:
		return
	player.gold -= price
	player.bag.slots[index] = selected.item
	_refresh()
	_select(selected)
