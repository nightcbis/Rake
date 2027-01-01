extends Control

const Style = preload("res://scripts/MenuStyle.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const Catalog = Inventory.Catalog
const Gems = Inventory.Gemcraft
const GearIcon = preload("res://scripts/GearIcon.gd")
const GemIcon = preload("res://scripts/GemIcon.gd")

class GearRow extends Button:
	var id: String
	var panels
	var worn: bool

	func _make_custom_tooltip(_description: String) -> Object:
		var tooltip := preload("res://scripts/ItemTooltip.gd").new()
		tooltip.player_level = panels.arena.population.level
		tooltip.gear(id,"",panels.ui.chosen_class,worn)
		return tooltip

var panels
var bag: Inventory
var changed: Callable
var gear: VBoxContainer
var detail: Panel
var locations: Array[Vector2i] = []
var selected := 0
var socket := 0
var slots: Array[Button] = []
var choices := {}
var remove: Button
var upgrade: Button

func setup(owner_panels, on_change: Callable) -> void:
	panels = owner_panels
	bag = panels.player.bag
	changed = on_change
	gear = _list(self,Rect2(0,0,410,383),388)
	detail = Panel.new()
	detail.add_theme_stylebox_override("panel",Style.box(Color("101d28"),Color("665b47"),8))
	Style.place(self,detail,Rect2(430,0,542,383))

func _list(parent: Control, rect: Rect2, width: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	Style.place(parent,scroll,rect)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = width
	list.add_theme_constant_override("separation",7)
	scroll.add_child(list)
	return list

func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _left(parent: Control, text: String, rect: Rect2, pixels: int, color: Color) -> void:
	var line := Style.label(parent,text,rect,pixels,color)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _highlight(button: Button, active: bool) -> void:
	var edge := Style.GOLD if active else Color("374451")
	button.add_theme_stylebox_override("normal",Style.box(Color("223342" if active else "101e29"),edge,6))

func refresh() -> void:
	_clear(gear)
	locations.clear()
	for worn in [true,false]:
		var items := bag.worn if worn else bag.slots
		for i in items.size():
			var id := items[i]
			var contents := Catalog.gem_slots(id)
			if contents.is_empty():
				continue
			var row := GearRow.new()
			row.id = id
			row.panels = panels
			row.worn = worn
			Style.button(gear,"",Rect2(),_select_gear.bind(locations.size()),false,row)
			row.custom_minimum_size.y = 58
			row.tooltip_text = Catalog.tooltip(id,panels.ui.chosen_class)
			locations.append(Vector2i(int(worn),i))
			Style.place(row,GearIcon.new(id),Rect2(9,7,44,44))
			var data: Dictionary = Catalog.ITEMS[id]
			_left(row,data.name,Rect2(65,3,308,28),17,Catalog.tint(id))
			var info := "%s  ·  Lv %d  ·  %s  ·  %d/%d filled" % ["Equipped" if worn else "Backpack",
				data.get("level",1),Catalog.SLOT_LABELS.get(data.slot,data.slot),contents.size()-contents.count(""),contents.size()]
			_left(row,info,Rect2(65,28,308,24),14,Style.SILVER)
	if locations.is_empty():
		_clear(detail)
		Style.label(detail,"No gear with sockets",Rect2(0,83,542,45),26,Style.IVORY,true)
		Style.label(detail,"Look for Rare, Unique or Legendary gear.",Rect2(0,143,542,32),17,Style.GOLD)
		Style.label(detail,"Weapons and chest armor hold up to two gems.\nHelmets and rings hold one.",Rect2(0,201,542,64),16,Style.SILVER)
		return
	selected = mini(selected,locations.size()-1)
	_select_socket(socket)

func _select_gear(index: int) -> void:
	selected = index
	_select_socket(0)

func _select_socket(index: int) -> void:
	for i in locations.size():
		_highlight(gear.get_child(i),i==selected)
	_clear(detail)
	slots.clear()
	choices.clear()
	var location := locations[selected]
	var id := bag.worn[location.y] if location.x else bag.slots[location.y]
	var contents := Catalog.gem_slots(id)
	socket = mini(index,contents.size()-1)
	Style.label(detail,Catalog.ITEMS[id].name,Rect2(10,11,522,39),23,Catalog.tint(id),true)
	for i in contents.size():
		var gem := contents[i]
		var x := 151 if contents.size()==1 else 24+i*254
		var button := Style.button(detail,"",Rect2(x,62,240,64),_select_socket.bind(i))
		slots.append(button)
		_highlight(button,i==socket)
		var hue := Style.SILVER
		if gem:
			hue = Gems.tint(Gems.color_of(gem))
			Style.place(button,GemIcon.new(Gems.color_of(gem)),Rect2(11,12,40,40))
		else:
			Style.label(button,"◇",Rect2(11,8,40,46),29,Style.GOLD)
		_left(button,"Socket %d" % (i+1),Rect2(62,6,168,23),14,Style.SILVER)
		_left(button,Gems.socket_label(gem),Rect2(62,28,172,29),16,hue)
	if contents[socket].is_empty():
		_show_loose()
	else:
		_show_fitted(contents[socket])

func _show_loose() -> void:
	var loose := bag.gems.loose
	if loose.is_empty():
		Style.label(detail,"No loose gems",Rect2(20,190,502,40),23,Style.IVORY,true)
		Style.label(detail,"Craft a gem or remove one from another item.",Rect2(20,234,502,40),16,Style.SILVER)
		return
	Style.label(detail,"Choose a gem to insert",Rect2(20,136,502,30),16,Style.GOLD)
	var list := _list(detail,Rect2(24,174,498,192),474)
	for color: String in Gems.COLORS:
		for level in range(Gems.COSTS.size(),0,-1):
			var key := Gems.gem_key(color,level)
			if not loose.has(key):
				continue
			var row := Style.button(list,"",Rect2(),_fit.bind(key))
			row.custom_minimum_size.y = 54
			choices[key] = row
			Style.place(row,GemIcon.new(color),Rect2(10,8,38,38))
			_left(row,Gems.socket_label(key),Rect2(60,3,280,24),16,Gems.tint(color))
			_left(row,Gems.effect(color,level),Rect2(60,26,330,23),14,Style.SILVER)
			Style.label(row,"×%d" % loose[key],Rect2(332,4,50,24),14,Style.SILVER)
			Style.label(row,"Insert",Rect2(390,8,75,38),17,Style.GOLD,true)

func _show_fitted(key: String) -> void:
	var color := Gems.color_of(key)
	var level := Gems.level_of(key)
	Style.label(detail,Gems.effect(color,level),Rect2(8,153,526,38),20,Gems.tint(color))
	var maxed := level==Gems.COSTS.size()
	var next := "Fully upgraded" if maxed else "Next level   ·   "+Gems.effect(color,level+1)
	Style.label(detail,next,Rect2(10,196,522,34),16,Style.SILVER)
	if not maxed:
		Style.label(detail,"Cost   ·   %d %s particles" % [Gems.COSTS[level],color],Rect2(10,238,522,30),16,Style.GOLD)
	remove = Style.button(detail,"Remove gem",Rect2(24,298,238,52),_fit.bind(""))
	if not bag.slots.has(""):
		remove.disabled = true
		remove.text = "Backpack full"
	upgrade = Style.button(detail,"Upgrade gem",Rect2(280,298,238,52),_upgrade,true)
	upgrade.disabled = not bag.gems.can_craft(color,panels.player.get_meta("crafting_resources",{}),level)
	if upgrade.disabled:
		upgrade.text = "Max level" if maxed else "Need more particles"
		upgrade.add_theme_font_size_override("font_size",17)

func _fit(gem: String) -> void:
	var location := locations[selected]
	if bag.set_gem(bool(location.x),location.y,socket,gem):
		var message := "Gem inserted. Bonus active." if location.x else "Gem inserted. Equip the item to use its bonus."
		changed.call("Gem returned to your backpack." if gem.is_empty() else message)
		refresh()

func _upgrade() -> void:
	var location := locations[selected]
	if bag.upgrade_gem(bool(location.x),location.y,socket,panels.player.get_meta("crafting_resources",{})):
		changed.call("Gem upgraded in its socket.")
		refresh()
