extends HBoxContainer

const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const GearIcon = preload("res://scripts/GearIcon.gd")
const Gems = Catalog.Gems
const GAIN := Color("87edbf")
const LOSS := Color("ff9387")
const STAT_NAMES := {
	"damage":"Damage per hit", "health":"Max health", "speed":"Move speed",
	"recovery":"Health per kill", "armor":"Armor", "resource_reduction":"Skill cost reduction"
}
const SLOT_NAMES := {"Armor":"Chest armor", "Shoes":"Boots"}

func _init() -> void:
	add_theme_constant_override("separation",12)

func gear(item: String, equipped: String, hero: String, worn: bool) -> void:
	# Use the union in the same order on both sides, including lost bonuses.
	var keys: Array = Catalog.ITEMS[item].mods.keys()
	if equipped:
		for key in Catalog.ITEMS[equipped].mods:
			if key not in keys:
				keys.append(key)
	_gear_card(item,equipped,hero,keys,worn)
	if equipped:
		_gear_card(equipped,item,hero,keys,true)

func _label(parent: Control, value: String, color: Color, pixels: int, right := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",pixels)
	label.add_theme_color_override("font_color",color)
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _card(icon: Control, title: String, subtitle: String, hue: Color, role: String, rarity: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 346
	var box := Style.box(Color("0b141d"),hue,9)
	box.set_content_margin_all(15)
	panel.add_theme_stylebox_override("panel",box)
	add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	panel.add_child(content)
	var heading := HBoxContainer.new()
	content.add_child(heading)
	_label(heading,role,Style.SILVER,12)
	_label(heading,rarity,hue,13,true)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	content.add_child(header)
	icon.custom_minimum_size = Vector2(54,54)
	header.add_child(icon)
	var details := VBoxContainer.new()
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(details)
	_label(details,title,hue,19).add_theme_font_override("font",Style.font())
	_label(details,subtitle,Style.IVORY,15)
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 1
	divider.color = Color(hue,0.35)
	content.add_child(divider)
	return content

func _gear_card(id: String, other: String, hero: String, keys: Array, worn: bool) -> void:
	var data: Dictionary = Catalog.ITEMS[id]
	var slot: String = SLOT_NAMES.get(data.slot,data.slot)
	var subtitle := slot+"   ·   "+Catalog.gear_type(id)+"   ·   Item level "+str(data.get("level",1))
	var role := "EQUIPPED" if worn else "HOVERED"
	var rarity: String = Catalog.TIERS[Catalog.tier(id)]
	var content := _card(GearIcon.new(id),data.name,subtitle,Catalog.tint(id),role,rarity)
	var grid := GridContainer.new()
	grid.columns = 3 if other else 2
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",5)
	content.add_child(grid)
	_label(grid,"Stat",Style.SILVER,13)
	_label(grid,"Value",Style.SILVER,13,true)
	if other:
		_label(grid,"vs hovered" if worn else "vs equipped",Style.SILVER,13,true)
	for key in keys:
		var title: String = STAT_NAMES.get(key,key)
		var active := true
		if Catalog.SKILLS.has(key):
			var skill: Array = Catalog.SKILLS[key]
			active = skill[0]==hero
			title += " "+Catalog.SKILL_STATS[skill[1]]
			if not active:
				title += " (inactive)"
		var hue := Style.IVORY if active else Style.SILVER
		var amount: float = data.mods.get(key,0)
		var unit := Catalog.stat_unit(key)
		_label(grid,title,hue,14)
		_label(grid,Catalog.stat_text(amount)+unit if amount else "—",hue,15,true)
		if other:
			var delta := snappedf(amount-Catalog.ITEMS[other].mods.get(key,0),0.01)
			var color := GAIN if delta>0 else LOSS
			var change := ("+" if delta>0 else "")+Catalog.stat_text(delta)+unit if delta else "—"
			_label(grid,change,color if active and delta else Style.SILVER,15,true)
	if data.has("skill_modifier"):
		var active: bool = Catalog.SKILLS[data.skill][0]==hero
		var effect := _label(content,Catalog.modifier_text(id,hero),Catalog.tint(id) if active else Style.SILVER,15)
		effect.custom_minimum_size.x = 316
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if Catalog.socket_count(id)>0:
		var slots := Catalog.gem_slots(id)
		_label(content,"Sockets   ·   %d / %d filled" % [slots.size()-slots.count(""),slots.size()],Style.GOLD,14)
		for gem in slots:
			if not gem.is_empty():
				var color := Catalog.Gems.color_of(gem)
				var text := Catalog.Gems.socket_label(gem)+"    "+Catalog.Gems.effect(color,Catalog.Gems.level_of(gem))
				_label(content,text,Catalog.Gems.tint(color),13)
		_label(content,"Drag a gem onto this item in your inventory.",Style.SILVER,13)
		_label(content,"Remove or upgrade gems at the Gem Station.",Style.SILVER,13)
	if not worn and not Catalog.can_wear(id,hero):
		_label(content,"Cannot equip as "+hero,LOSS,14)

func potion(icon: Control, title: String, description: String, hue: Color) -> void:
	var content := _card(icon,title,"Consumable",hue,"HOVERED","Potion")
	_label(content,description,Style.IVORY,15)

func stone(icon: Control, id: String) -> void:
	var kind := Gems.item_kind(id)
	var rune := kind==Gems.RUNE
	var subtitle := "Passive tree" if rune else "Equipment   ·   Level %d" % Gems.level_of(id)
	var content := _card(icon,Gems.title(kind),subtitle,Gems.tint(kind),"RUNE" if rune else "GEM","")
	_label(content,Gems.effect(kind,Gems.level_of(id)),Style.IVORY,16)
	_label(content,"Drag to reveal unlocked passive sockets." if rune else "Drag onto gear with an empty socket.",Style.SILVER,14)
