extends Button

const Style = preload("res://scripts/MenuStyle.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const GearIcon = preload("res://scripts/GearIcon.gd")
const ItemTooltip = preload("res://scripts/ItemTooltip.gd")
const FlaskIcon = preload("res://scripts/FlaskIcon.gd")
const Flask = preload("res://scripts/Flask.gd")
const CraftingIcon = preload("res://scripts/CraftingIcon.gd")
const Crafting = preload("res://scripts/CraftingCatalog.gd")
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
signal context_pressed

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

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		context_pressed.emit()
		accept_event()

func _place_icon(node: Control, ratio: float) -> void:
	var extent := Vector2.ONE*roundf(minf(size.x,size.y)*ratio)
	Style.place(self,node,Rect2((size-extent)*0.5,extent))

func _icon() -> Control:
	if flask_kind<0:
		if Crafting.ITEMS.has(item):
			return CraftingIcon.icon(item)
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
		if Catalog.ITEMS.has(id):
			tooltip_text = Catalog.tooltip(id,comparison_hero)
		elif Crafting.ITEMS.has(id):
			tooltip_text = Crafting.ITEMS[id].description
		else:
			tooltip_text = ""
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
			if stack:
				tint = FlaskIcon.TINTS[flask_kind]
				glyph = _icon()
			elif Crafting.ITEMS.has(item):
				tint = Crafting.color(item)
				glyph = CraftingIcon.icon(item)
			else:
				tint = Inventory.Catalog.tint(item)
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
		tooltip_text = text
		glyph.modulate = Color.WHITE if stack.charges>0 else Color("707983")
	elif occupied:
		if Crafting.ITEMS.has(id):
			text = Crafting.ITEMS[id].name+"   ·   Relic"
		else:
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

func _make_custom_tooltip(description: String) -> Object:
	if item.is_empty():
		return null
	if flask_kind>=0:
		var title: String = Flask.TITLES[flask_kind]
		var tooltip := ItemTooltip.new()
		tooltip.potion(_icon(),title,description.trim_prefix(title+"   ·   "),tint)
		return tooltip
	if not comparison_hero or not Catalog.ITEMS.has(item):
		return null
	var equipment := comparison_bag if comparison_bag else bag
	var worn := not kind.is_empty()
	var current := equipment.equipped_in(Catalog.ITEMS[item].slot) if equipment and not worn else ""
	var tooltip := ItemTooltip.new()
	tooltip.gear(item,current,comparison_hero,worn)
	return tooltip
