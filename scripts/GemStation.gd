extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Gems = preload("res://scripts/Gemcraft.gd")
const Icon = preload("res://scripts/GemIcon.gd")
const GearSockets = preload("res://scripts/GearSockets.gd")
const STATS := {"Green":"Vitality","Blue":"Resource reduction","Red":"Damage",
	"Gold":"Vitality & damage","Silver":"Armor",Gems.RUNE:"Cooldown reduction"}

var panels
var gems: Gems
var selected := "Green"
var amounts := {}
var rows := {}
var ranks := {}
var preview: Icon
var heading: Label
var rank_label: Label
var benefit: Label
var price: Label
var status: Label
var craft: Button
var close: Callable
var recipes := Control.new()
var sockets := GearSockets.new()
var switch_page: Button
var source_level := 0
var previous: Button
var following: Button

func open(owner_panels, on_close: Callable) -> void:
	panels = owner_panels
	gems = panels.player.passives.gems
	close = on_close
	name = "GemStation"
	var frame := Style.inventory_frame(self,"Gem Station",Vector2(1032,646))
	switch_page = Style.button(frame,"Socket gear",Rect2(30,22,186,40),_switch_page)
	switch_page.add_theme_font_size_override("font_size",18)
	Style.button(frame,"Esc   ·   Close",Rect2(856,22,146,40),close).add_theme_font_size_override("font_size",17)
	for color: String in Gems.COLORS:
		var x := 30+amounts.size()*196
		var card := Panel.new()
		card.add_theme_stylebox_override("panel",Style.box(Color("12212d"),Gems.tint(color).darkened(0.55),6))
		Style.place(frame,card,Rect2(x,96,188,57))
		Style.place(card,Icon.new(color),Rect2(10,11,35,35))
		_left(card,color,Rect2(52,5,72,25),16,Gems.tint(color))
		_left(card,"Particles",Rect2(52,26,72,23),13,Style.SILVER)
		amounts[color] = Style.label(card,"",Rect2(113,6,65,44),21,Style.IVORY,true)
	Style.place(frame,recipes,Rect2(30,173,972,383))
	Style.place(frame,sockets,Rect2(30,173,972,383))
	sockets.hide()
	sockets.setup(panels,_gear_changed)
	for item: String in STATS:
		var row := Style.button(recipes,"",Rect2(0,rows.size()*65,410,58),_select.bind(item))
		rows[item] = row
		Style.place(row,Icon.new(item),Rect2(15,7,44,44))
		_left(row,Gems.title(item),Rect2(74,3,200,30),19,Gems.tint(item))
		_left(row,STATS[item],Rect2(74,30,200,22),14,Style.SILVER)
		ranks[item] = Style.label(row,"",Rect2(268,7,128,44),15,Style.IVORY)
		ranks[item].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var detail := Panel.new()
	detail.add_theme_stylebox_override("panel",Style.box(Color("101d28"),Color("665b47"),8))
	Style.place(recipes,detail,Rect2(430,0,542,383))
	detail.draw.connect(_draw_setting.bind(detail))
	preview = Icon.new(selected)
	Style.place(detail,preview,Rect2(219,25,104,104))
	heading = Style.label(detail,"",Rect2(12,143,518,40),29,Style.IVORY,true)
	rank_label = Style.label(detail,"",Rect2(103,184,336,30),16,Style.SILVER)
	previous = Style.button(detail,"‹",Rect2(63,180,38,38),_cycle.bind(-1))
	following = Style.button(detail,"›",Rect2(441,180,38,38),_cycle.bind(1))
	benefit = Style.label(detail,"",Rect2(12,214,518,37),20,Style.IVORY)
	price = Style.label(detail,"",Rect2(12,258,518,30),16,Style.GOLD)
	craft = Style.button(detail,"",Rect2(107,305,328,52),_craft,true)
	status = _left(frame,"",Rect2(32,572,740,52),16,Style.SILVER)
	Style.button(frame,"Open Talents",Rect2(795,574,207,46),_talents)
	_select(selected)

func _left(parent: Control, title: String, rect: Rect2, pixels: int, tint: Color) -> Label:
	var label := Style.label(parent,title,rect,pixels,tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func _draw_setting(panel: Panel) -> void:
	var hue := Gems.tint(selected)
	var center := Vector2(271,77)
	for i in 18:
		panel.draw_circle(center,72-i*3,Color(hue,0.013))
	for r in [57,63]:
		panel.draw_arc(center,r,0,TAU,80,Color(hue,0.46),1.2,true)
	for i in 24:
		var dir := Vector2.UP.rotated(i*TAU/24)
		panel.draw_line(center+dir*60,center+dir*(69 if i%6==0 else 64),Style.GOLD,1.3,true)

func _select(item: String) -> void:
	selected = item
	source_level = _levels().back()
	status.text = "Use Socket gear to fit a gem into equipment. Only worn gear grants bonuses."
	if selected==Gems.RUNE:
		status.text = "Learn the talent next to a hexagonal socket, then insert a rune in Talents."
	_refresh()

func _levels() -> Array[int]:
	var result: Array[int] = [0]
	for level in range(1,Gems.COSTS.size()+1):
		if gems.loose.has(Gems.gem_key(selected,level)):
			result.append(level)
	return result

func _cycle(step: int) -> void:
	var levels := _levels()
	source_level = levels[posmod(levels.find(source_level)+step,levels.size())]
	_refresh()

func _switch_page() -> void:
	sockets.visible = not sockets.visible
	recipes.visible = not sockets.visible
	switch_page.text = "Craft gems" if sockets.visible else "Socket gear"
	if sockets.visible:
		status.text = "Choose gear and a socket. Removing gems is free."
		sockets.refresh()
	else:
		_select(selected)

func _gear_changed(message: String) -> void:
	status.text = message
	_update_counts()
	if panels.refresh_equipment()!=OK:
		status.text = "Autosave failed. Save your character before leaving."

func _update_counts() -> void:
	var materials: Dictionary = panels.player.get_meta("crafting_resources",{})
	for color in amounts:
		amounts[color].text = str(materials.get(Gems.particle(color),0))

func _refresh() -> void:
	var materials: Dictionary = panels.player.get_meta("crafting_resources",{})
	_update_counts()
	for item in rows:
		var hue := Gems.tint(item)
		var active: bool = selected==item
		var bg := Color("101e29").lerp(hue,0.13 if active else 0.0)
		rows[item].add_theme_stylebox_override("normal",Style.box(bg,hue if active else Color("374451"),6))
		rows[item].add_theme_stylebox_override("hover",Style.box(bg.lightened(0.07),hue,6))
		ranks[item].text = "%d available" % gems.available(item)
	preview.item = selected
	preview.queue_redraw()
	preview.get_parent().queue_redraw()
	heading.text = Gems.title(selected)
	heading.add_theme_color_override("font_color",Gems.tint(selected))
	var level := source_level
	var recipe := gems.cost(selected,level)
	previous.visible = _levels().size()>1
	following.visible = previous.visible
	var next := mini(level+1,Gems.COSTS.size())
	benefit.text = Gems.effect(selected,next)
	if selected==Gems.RUNE:
		rank_label.text = "%d owned   ·   %d socketed" % [gems.runes,gems.runes-gems.available(selected)]
		price.text = "Cost   ·   %d particles of each color" % Gems.RUNE_COST
		craft.text = "Craft rune"
	else:
		rank_label.text = "New gem   ·   Level 1 of %d" % Gems.COSTS.size()
		if level>0:
			var amount: int = gems.loose[Gems.gem_key(selected,level)]
			rank_label.text = "%d × Level %d" % [amount,level]
			if not recipe.is_empty():
				rank_label.text += "   →   Level %d" % next
		price.text = "Cost   ·   %d %s particles" % [recipe.get(Gems.particle(selected),0),selected]
		craft.text = "Upgrade gem" if level else "Craft gem"
	craft.disabled = not gems.can_craft(selected,materials,level)
	if recipe.is_empty():
		price.text = "One rune per socket" if selected==Gems.RUNE else "Fully upgraded"
		craft.text = "Maximum reached"
	elif level==0 and not gems.backpack.has(""):
		craft.text = "Backpack full"
	elif craft.disabled:
		craft.text = "Need more particles"

func _craft() -> void:
	var materials: Dictionary = panels.player.get_meta("crafting_resources",{})
	if not gems.craft(selected,materials,source_level):
		return
	panels.player.set_meta("crafting_resources",materials)
	if selected==Gems.RUNE:
		status.text = "Crafted a Rune of Haste. Open Talents to insert it."
	else:
		source_level += 1
		status.text = "Level %d %s ready. Use Socket gear to insert it." % [source_level,Gems.title(selected)]
	if panels.ui.autosave_now()!=OK:
		status.text = "Autosave failed. Save your character before leaving."
	_refresh()

func _talents() -> void:
	close.call()
	panels.arena.active_controller().hud.toggle("Talents")
