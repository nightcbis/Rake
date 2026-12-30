extends Button

const Style = preload("res://scripts/MenuStyle.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const GearIcon = preload("res://scripts/GearIcon.gd")
const FlaskIcon = preload("res://scripts/FlaskIcon.gd")
const Flask = preload("res://scripts/Flask.gd")
const MINT := Color("87edbf")
const Catalog = Inventory.Catalog
var comparison_hero := ""
# Keep stock outside the backpack drag-and-drop group.
var comparison_bag: Inventory
var bag: Inventory
var index := -1
var kind := ""
var item := ""
var glyph: Control
var placeholder: Control
var badge: Label
var count: Label
var caption: Label
var flask_kind := -1
var tint: Color
var normal: StyleBoxFlat
var highlighted: StyleBoxFlat

signal moved(source: Button, destination: Button)

func _ready() -> void:
	# Leave descriptive button text available to accessibility and keyboard users.
	clip_text = true
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	add_theme_stylebox_override("focus",Style.box(Color.TRANSPARENT,Style.IVORY,7))
	if not kind.is_empty():
		caption = Style.label(self,kind,Rect2(-7,size.y+1,size.x+14,21),13,Style.SILVER)
		for id in Inventory.GEAR:
			if Inventory.GEAR[id].slot==kind:
				placeholder = GearIcon.new(id)
				placeholder.modulate = Color("acbfce50")
				_place_icon(placeholder,0.64)
				break
	else:
		badge = Style.label(self,"",Rect2(3,2,22,22),14,Style.SILVER)
		count = Style.label(self,"",Rect2(0,size.y-24,size.x-5,21),14,Style.IVORY)
		count.add_theme_constant_override("outline_size",4)
		count.add_theme_color_override("font_outline_color",Style.INK)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _place_icon(node: Control, ratio: float) -> void:
	var extent := Vector2.ONE*roundf(minf(size.x,size.y)*ratio)
	Style.place(self,node,Rect2((size-extent)*0.5,extent))

func _icon() -> Control:
	if flask_kind<0:
		return GearIcon.new(item)
	var vial := FlaskIcon.new()
	vial.tint = tint
	return vial

func display(id: String, flasks: Array) -> void:
	var flask := Inventory.FLASKS.find(id)
	display_item(id,flasks[flask] if flask>=0 else null,str(flask+1) if id in Inventory.HOTBAR else "")

func display_item(id: String, stack: Flask, hotkey := "") -> void:
	var occupied := not id.is_empty()
	if comparison_hero:
		tooltip_text = Catalog.tooltip(id,comparison_hero) if Catalog.ITEMS.has(id) else ""
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if occupied else CURSOR_ARROW
	focus_mode = FOCUS_ALL if occupied else FOCUS_NONE
	if item!=id:
		item = id
		if glyph:
			remove_child(glyph)
			glyph.queue_free()
			glyph = null
		if occupied:
			flask_kind = stack.kind if stack else -1
			tint = FlaskIcon.TINTS[flask_kind] if stack else Inventory.Catalog.tint(item)
			glyph = _icon()
			_place_icon(glyph,0.64 if kind.is_empty() else 0.79)
	text = ""
	if caption:
		placeholder.visible = not occupied
		caption.add_theme_color_override("font_color",Style.GOLD if occupied else Style.SILVER)
		text = kind+" (empty)"
	else:
		count.text = ""
		badge.text = ""
	if stack:
		count.text = "×%d" % stack.charges
		badge.text = hotkey
		text = stack.description()+"   "+count.text
		glyph.modulate = Color.WHITE if stack.charges>0 else Color("707983")
	elif occupied:
		text = Inventory.GEAR[id].name+"   ·   "+Inventory.Catalog.quality(id)
		if caption:
			text += " (equipped)"
	var fill := Color("0c151e") if not occupied else Color("12212d").lerp(tint,0.07)
	var edge := Color("2c3c47") if not occupied else tint.darkened(0.52)
	if caption:
		edge = MINT.darkened(0.32) if occupied else Color("53616b")
		fill = fill if occupied else Color("101e29")
	normal = Style.box(fill,edge,7)
	highlighted = Style.box(fill,Style.GOLD,7)
	set_highlight(false)
	add_theme_stylebox_override("hover",Style.box(fill.lightened(0.06),Style.GOLD,7))
	add_theme_stylebox_override("pressed",Style.box(fill.lightened(0.13),Style.IVORY,7))

func set_highlight(selected: bool) -> void:
	add_theme_stylebox_override("normal",highlighted if selected else normal)

func _get_drag_data(_at: Vector2) -> Variant:
	if item.is_empty():
		return null
	var ghost := Control.new()
	Style.place(ghost,_icon(),Rect2(-28,-28,56,56))
	set_drag_preview(ghost)
	return self

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if not data is Button or data.get_script()!=get_script() or data.bag!=bag or data==self or data.item=="":
		return false
	if not kind.is_empty():
		return data.kind=="" and item!=data.item and Inventory.GEAR.has(data.item) and Inventory.GEAR[data.item].slot==kind
	return data.kind=="" or item==""

func _drop_data(_at: Vector2, data: Variant) -> void:
	moved.emit(data,self)

func _cell(grid: GridContainer, value: String, hue: Color, right := false) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_color_override("font_color",hue)
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(label)

func _amount(id: String, key: String) -> int:
	if id.is_empty():
		return 0
	if key=="damage" and comparison_hero=="Necromancer":
		return Catalog.damage_bonus(id,10)*10
	return Catalog.ITEMS[id].mods.get(key,0)

func _make_custom_tooltip(_description: String) -> Object:
	if not comparison_hero or kind or not Catalog.ITEMS.has(item):
		return null
	var equipment := comparison_bag if comparison_bag else bag
	var data: Dictionary = Catalog.ITEMS[item]
	var current := equipment.equipped_in(data.slot)
	var panel := PanelContainer.new()
	var background := Style.box(Style.INK,Catalog.tint(item),7)
	background.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel",background)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",6)
	panel.add_child(grid)
	_cell(grid,data.slot,Style.GOLD)
	_cell(grid,"Hovered",Style.SILVER,true)
	_cell(grid,"Equipped",Style.SILVER,true)
	_cell(grid,"Change",Style.SILVER,true)
	_cell(grid,"Item",Style.SILVER)
	_cell(grid,data.name,Catalog.tint(item),true)
	_cell(grid,Catalog.ITEMS[current].name if current else "Empty",Catalog.tint(current) if current else Style.SILVER,true)
	_cell(grid,"",Style.SILVER)
	var keys: Array = data.mods.keys()
	if current:
		for key in Catalog.ITEMS[current].mods:
			if key not in keys:
				keys.append(key)
	var names := {"damage":"Damage per hit","health":"Max health","speed":"Move speed","recovery":"Health per kill","armor":"Armor","resource_reduction":"Skill cost reduction"}
	for key in keys:
		var before := _amount(current,key)
		var after := _amount(item,key)
		var delta := after-before
		var unit := "%" if key=="armor" else ""
		var title: String = names.get(key,key)
		var active := true
		if Catalog.SKILLS.has(key):
			var skill: Array = Catalog.SKILLS[key]
			active = skill[0]==comparison_hero
			title += " "+{"damage":"damage","heal":"healing","gain":"Rage"}[skill[1]]
			if not active:
				title += " (inactive)"
		var hue := Style.IVORY if active else Style.SILVER
		_cell(grid,title,hue)
		_cell(grid,str(after)+unit,hue,true)
		_cell(grid,str(before)+unit,Style.SILVER,true)
		var change := MINT if delta>0 else Color("ff9387")
		_cell(grid,("%+d" % delta)+unit if delta else "—",change if active and delta else Style.SILVER,true)
	return panel
