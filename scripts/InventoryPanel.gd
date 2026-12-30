extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const Crafting = preload("res://scripts/CraftingCatalog.gd")
const Slot = preload("res://scripts/InventorySlot.gd")
const HeroView = preload("res://scripts/HeroView.gd")
const COLUMNS := 5
const LEFT := 40
const CENTER := 248
const RIGHT := 526
const EQUIPMENT := {
	"Helmet":Rect2(40,18,68,64), "Weapon":Rect2(40,109,68,64),
	"Ring":Rect2(19,212,51,52), "Charm":Rect2(78,212,51,52),
	"Armor":Rect2(388,18,68,64), "Legs":Rect2(388,109,68,64), "Shoes":Rect2(388,200,68,64)
}
const WIDTH := 500
@onready var panels = get_parent()
@onready var bag: Inventory = panels.player.bag
@onready var hero: String = panels.ui.chosen_class
var frame: Panel
var preview: HeroView
var portrait: TextureRect
var level_label: Label
var name_button: Button
var editor: LineEdit
var captions: Array[Label] = []
var values: Array[Label] = []
var bars: Array[ProgressBar] = []
var gold_label: Label
var slots: Array[Slot] = []
var equipment: Dictionary[String,Slot] = {}
var selected := "sword"
var selected_index := -1
var title: Label
var effect: Label
var modifiers: Array[Label] = []
var material_values: Array[Label] = []
var action: Button

func _ready() -> void:
	color = Color("030910b8")
	size = Vector2(1280,720)
	frame = Panel.new()
	frame.add_theme_stylebox_override("panel",Style.box(Color("0b141dfb"),Color("aa905e"),10))
	Style.place(self,frame,Rect2(108,44,1064,632))
	frame.draw.connect(_backdrop)
	_build_profile()
	_build_grid()
	visibility_changed.connect(_on_visibility_changed)

func _backdrop() -> void:
	var hue := Color(HeroView.TINT[hero])
	var center := Vector2(CENTER,143)
	frame.draw_line(Vector2(488,31),Vector2(488,601),Color("675c45"),1)
	for i in 42:
		frame.draw_circle(center,134-3*i,Color(hue,0.008))
	for radius in [108,115]:
		frame.draw_arc(center,radius,0.23,PI-0.23,80,Color(hue,0.18),1,true)
		frame.draw_arc(center,radius,PI+0.23,TAU-0.23,80,Color(hue,0.37),1,true)
	for i in 36:
		var ray := Vector2.from_angle(i*TAU/36.0)
		frame.draw_line(center+ray*116,center+ray*(124 if i%3==0 else 119),Color(hue,0.5),1,true)
	frame.draw_set_transform(Vector2(CENTER,254),0,Vector2(1,0.19))
	frame.draw_circle(Vector2.ZERO,87,Color(hue,0.1))
	for radius in [81,87]:
		frame.draw_circle(Vector2.ZERO,radius,Color(hue,0.58),false,1.5,true)
	frame.draw_set_transform(Vector2.ZERO)

func _build_profile() -> void:
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.mouse_default_cursor_shape = CURSOR_HSIZE
	portrait.tooltip_text = "Drag to turn your character"
	portrait.gui_input.connect(_turn)
	Style.place(frame,portrait,Rect2(CENTER-154,3,308,280))
	for kind in EQUIPMENT:
		var slot := Slot.new()
		slot.kind = kind
		slot.name = kind+"Slot"
		_wire_slot(slot)
		Style.place(frame,slot,EQUIPMENT[kind])
		equipment[kind] = slot
	level_label = Style.label(frame,"",Rect2(40,282,416,26),14,Style.GOLD)
	name_button = Style.button(frame,"",Rect2(CENTER-145,307,290,43),_rename)
	name_button.add_theme_font_size_override("font_size",29)
	name_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	for state in ["normal","hover","pressed"]:
		var style := name_button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = 29
		style.content_margin_right = 29
		name_button.add_theme_stylebox_override(state,style)
	name_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_button.tooltip_text = "Click to rename your character"
	Style.label(name_button,"✎",Rect2(263,5,26,32),18,Style.GOLD)
	editor = LineEdit.new()
	editor.max_length = Inventory.NAME_LENGTH
	editor.placeholder_text = hero
	editor.alignment = HORIZONTAL_ALIGNMENT_CENTER
	editor.add_theme_font_size_override("font_size",22)
	editor.text_submitted.connect(_save_name)
	editor.focus_exited.connect(_finish_edit)
	Style.place(frame,editor,Rect2(CENTER-145,307,290,43))
	editor.hide()
	Style.ornament(frame,Vector2(CENTER,359),416)
	var names := ["Health","Rage" if hero=="Warrior" else "Mana","Damage","Armor","Move speed","Skill cost reduction"]
	var colors := [Color("de6269"),Color("f6ae57" if hero=="Warrior" else "61b5ef")]
	for i in names.size():
		var y: int = [373,425,474,508,542,576][i]
		var label := Style.label(frame,names[i],Rect2(LEFT,y,217,30),16,Style.SILVER)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		captions.append(label)
		var value := Style.label(frame,"",Rect2(305,y,151,30),17,Style.IVORY)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		values.append(value)
		if i<2:
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.add_theme_stylebox_override("background",Style.box(Color("24313e"),Color("24313e"),3))
			bar.add_theme_stylebox_override("fill",Style.box(colors[i],colors[i],3))
			Style.place(frame,bar,Rect2(LEFT,y+33,416,6))
			bars.append(bar)

func _wire_slot(slot: Slot) -> void:
	slot.bag = bag
	slot.comparison_hero = hero
	slot.mouse_entered.connect(_select.bind(slot))
	slot.focus_entered.connect(_select.bind(slot))
	slot.pressed.connect(_click.bind(slot))
	slot.context_pressed.connect(_right_click.bind(slot))
	slot.moved.connect(_move)

func _build_grid() -> void:
	Style.label(frame,"Inventory",Rect2(RIGHT,17,210,56),36,Style.IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	gold_label = Style.label(frame,"",Rect2(RIGHT+212,24,219,42),21,Style.GOLD,true)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Style.button(frame,"×",Rect2(RIGHT+460,25,40,40),panels._close_pause)
	slots = build_backpack(frame,Vector2(RIGHT,84))
	for slot in slots:
		_wire_slot(slot)
	var details := Panel.new()
	details.add_theme_stylebox_override("panel",Style.box(Color("111e29"),Color("374451"),7))
	Style.place(frame,details,Rect2(RIGHT,396,WIDTH,179))
	title = Style.label(details,"",Rect2(18,6,333,31),23,Style.IVORY,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	effect = Style.label(details,"",Rect2(18,34,338,24),15,Style.SILVER)
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in 6:
		var line := Style.label(details,"",Rect2(18,58+i*19,310,19),14,Style.IVORY)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		modifiers.append(line)
	action = Style.button(details,"",Rect2(361,12,122,41),_activate,true)
	action.add_theme_font_size_override("font_size",18)
	Style.label(details,"Crafting materials",Rect2(340,55,143,22),13,Style.GOLD,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for tier in ["Common","Uncommon","Rare","Legendary","Unique"]:
		var material: String = tier+" Material"
		var line := Style.label(details,"",Rect2(340,78+material_values.size()*19,143,19),13,Crafting.color(material))
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		material_values.append(line)
	Style.label(frame,"Drag gear to its slot   ·   Click to equip, remove or use",Rect2(RIGHT,583,WIDTH,30),15,Style.SILVER)

func _on_visibility_changed() -> void:
	if not visible:
		cancel_name()
		if preview:
			portrait.texture = null
			preview.queue_free()
			preview = null
		return
	var active = panels.arena.active_controller()
	var form := ""
	if hero=="Druid" and active.wolf_form:
		form = "Wolf"
	elif hero=="Necromancer" and active.lich_time>0:
		form = "Lich"
	preview = HeroView.new()
	add_child(preview)
	preview.setup(hero,Vector2i(portrait.size*2),0,form)
	portrait.texture = preview.get_texture()

func _turn(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		preview.model.rotate_y(event.relative.x*0.012)

func _rename() -> void:
	editor.text = name_button.text
	name_button.hide()
	editor.show()
	editor.grab_focus()
	editor.select_all()

func _finish_edit() -> void:
	if editor.visible:
		_save_name(editor.text)

func _save_name(value: String) -> void:
	bag.character_name = value.strip_edges()
	name_button.text = bag.character_name if bag.character_name else hero
	cancel_name()
	_progress()

func cancel_name() -> void:
	editor.hide()
	name_button.show()

func _progress() -> void:
	var battle = panels.arena.population
	var xp := "MAX" if battle.level==battle.MAX_LEVEL else "%d / %d XP" % [battle.xp,battle.xp_per_level]
	var prefix := hero.to_upper()+"   ·   " if bag.character_name else ""
	level_label.text = "%sLEVEL %d   ·   %s" % [prefix,battle.level,xp]

func _attack(active) -> Dictionary:
	match hero:
		"Mage":
			return {"title":"Fireball","damage":active.spell_stats("Fireball").damage}
		"Necromancer":
			return {"title":"Bone Spear","damage":active.spear_damage()}
		"Druid":
			return active.skill_stats("M1",active.wolf_form)
		_:
			return active.skill_stats("M1")

func refresh() -> void:
	var arena = panels.arena
	var active = arena.active_controller()
	gold_label.text = "Gold   %d" % panels.player.gold
	var resources: Dictionary = panels.player.get_meta("crafting_resources",{})
	for i in material_values.size():
		var tier: String = ["Common","Uncommon","Rare","Legendary","Unique"][i]
		var key: String = tier+" Material"
		material_values[i].text = "%s  %d" % [tier,resources.get(key,0)]
	name_button.text = bag.character_name if bag.character_name else hero
	_progress()
	var amounts := [arena.life,active.rage if arena.warrior else int(panels.ui.mana)]
	var caps := [arena.max_life,active.MAX_RAGE if arena.warrior else panels.ui.max_mana]
	for i in 2:
		bars[i].max_value = caps[i]
		bars[i].value = amounts[i]
		values[i].text = "%s / %d" % [String.num(amounts[i],2).trim_suffix(".0"),caps[i]]
	var skill := _attack(active)
	var scale: int = active.battle.hp_scale
	captions[2].text = "Damage  ·  "+skill.title
	values[2].text = str(bag.hit_damage(skill.damage,scale)*scale)
	values[3].text = "%s%%" % String.num(arena.armor_rating(),1).trim_suffix(".0")
	values[4].text = String.num(panels.player.movement_speed(),2).trim_suffix(".0")
	var resource := "Rage" if arena.warrior else ("HP" if panels.ui.blood_magic() else "MP")
	values[5].text = "%d %s" % [bag.resource_reduction(),resource]
	for i in slots.size():
		slots[i].display(bag.slots[i],panels.potion_stacks)
	for kind in equipment:
		equipment[kind].display(bag.equipped_in(kind),panels.potion_stacks)
	if not bag.slots.has(selected) and not bag.worn.has(selected):
		selected = bag.slots[bag.slots.find_custom(func(id): return id!="")]
	if selected_index<0 or bag.slots[selected_index]!=selected:
		selected_index = -1 if bag.worn.has(selected) else bag.slots.find(selected)
	_details()

func _details() -> void:
	for slot in slots:
		slot.set_highlight(slot.index==selected_index)
	for kind in equipment:
		equipment[kind].set_highlight(Inventory.GEAR.has(selected) and Inventory.GEAR[selected].slot==kind)
	for line in modifiers:
		line.text = ""
	var flask := Inventory.FLASKS.find(selected)
	if flask>=0:
		var stack = panels.potion_stacks[flask]
		title.text = stack.title()+"   ×%d" % stack.charges
		title.add_theme_color_override("font_color",slots[bag.slots.find(selected)].tint)
		effect.text = stack.effect()
		if selected==Inventory.RESERVE:
			modifiers[0].text = "Transfer to another class via the shared stash."
			modifiers[0].add_theme_color_override("font_color",Style.SILVER)
			action.disabled = true
			action.text = "Other class"
			return
		action.disabled = not stack.can_use(panels.arena,panels.ui)
		action.text = "Empty" if stack.charges==0 else ("Full" if action.disabled else "Use")
		return
	if Crafting.ITEMS.has(selected):
		title.text = Crafting.ITEMS[selected].name
		title.add_theme_color_override("font_color",Crafting.color(selected))
		effect.text = "Crafting relic   ·   Cannot be equipped"
		modifiers[0].text = Crafting.ITEMS[selected].description
		modifiers[0].add_theme_color_override("font_color",Style.IVORY)
		action.disabled = true
		action.text = "Relic"
		return
	var data: Dictionary = Inventory.GEAR[selected]
	title.text = data.name
	title.add_theme_color_override("font_color",Catalog.tint(selected))
	effect.text = Catalog.gear_type(selected)+"   ·   "+Catalog.quality(selected)
	var spare := selected_index>=0 and bag.worn.has(selected)
	var full := selected_index<0 and not bag.slots.has("")
	var usable := Catalog.can_wear_at_level(selected,hero,panels.arena.population.level)
	action.disabled = spare or full or not usable
	if spare:
		action.text = "Equipped"
	elif full:
		action.text = "Bag full"
	elif not usable:
		action.text = "Class cannot use"
	elif selected_index<0:
		action.text = "Unequip"
	else:
		action.text = "Swap" if bag.equipped_in(data.slot) else "Equip"
	var i := 0
	for key in data.mods:
		var line := modifiers[i]
		line.text = Catalog.describe(selected,key,hero)
		var hue := Style.IVORY
		if Catalog.SKILLS.has(key):
			hue = Style.GOLD if Catalog.SKILLS[key][0]==hero else Style.SILVER
		line.add_theme_color_override("font_color",hue)
		i += 1

func _select(slot: Slot) -> void:
	if slot.item!="" and (slot.item!=selected or slot.index!=selected_index) and not get_viewport().gui_is_dragging():
		selected = slot.item
		selected_index = slot.index
		_details()

func _activate() -> void:
	var flask := Inventory.FLASKS.find(selected)
	if flask>=0:
		panels.use_flask(flask,true)
	else:
		panels.toggle_gear(selected,-1,selected_index)

func _click(slot: Slot) -> void:
	if slot.item!="":
		_select(slot)

func _right_click(slot: Slot) -> void:
	if slot.item.is_empty():
		return
	if slot.kind.is_empty():
		if Inventory.GEAR.has(slot.item):
			panels.toggle_gear(slot.item,-1,slot.index)
	elif Inventory.GEAR.has(slot.item):
		panels.toggle_gear(slot.item,bag.slots.find(""))

func _move(source: Slot, destination: Slot) -> void:
	selected = source.item
	selected_index = destination.index
	if source.kind!="" or destination.kind!="":
		panels.toggle_gear(selected,destination.index,source.index)
	else:
		bag.swap(source.index,destination.index)
		refresh()

static func build_backpack(parent: Control, origin: Vector2) -> Array[Slot]:
	var cells: Array[Slot] = []
	var grid := Control.new()
	Style.place(parent,grid,Rect2(origin,Vector2(WIDTH,296)))
	for i in Inventory.CAPACITY:
		var slot := Slot.new()
		slot.index = i
		slot.name = "Slot%d" % (i+1)
		Style.place(grid,slot,Rect2((i%COLUMNS)*102,floori(float(i)/COLUMNS)*76,92,68))
		cells.append(slot)
	return cells
