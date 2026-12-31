extends "res://scripts/SkillHUD.gd"

var skills: GDScript
var glyph_type: GDScript
var book_help := ""
var space_help := ""
var flask_help := ""
var details := {}
var notice: Label

func _stats(key: String, _from_book := false) -> Dictionary:
	return master.skill_stats(key)

func _make_icon(key: String, from_book := false) -> Control:
	var icon: Control = glyph_type.new()
	var data := _stats(key,from_book)
	icon.key = data.get("id",key)
	icon.tint = Color(data.tint)
	return icon

func _glyph(parent: Control, key: String, rect: Rect2) -> Control:
	var icon := _make_icon(key)
	_place(parent,icon,rect)
	return icon

func _ready() -> void:
	book_title = "Techniques"
	_build_dock("Skills")
	for slot in DOCK_KEYS:
		var skill: String = master.loadout.skill_for(slot)
		var data: Dictionary = master.loadout.catalog[skill]
		_add_slot(slot,data.title,Color(data.tint),_make_icon(skill),master.dock_attack.bind(slot))
	notice = _label(self,"",Rect2(301,527,678,44),19,GOLD,true)
	notice.add_theme_constant_override("outline_size",6)
	notice.add_theme_color_override("font_outline_color",Color("130b11"))
	_update_details()
	_refresh()

func _ability_name(key: String) -> String:
	return _skill_label(key)+"   ·   "+_stats(key).title

func _range_label(data: Dictionary) -> String:
	return "Self" if data.reach==0 else str(data.reach).trim_suffix(".0")+" m"

func _description(key: String, data: Dictionary) -> String:
	var shown := data.duplicate()
	if data.has("damage"):
		shown.damage = _damage(data.damage)
		# Conditional hits double the skill's base before flat damage is added.
		shown.double_damage = _damage(data.damage*2)
	if data.has("tick"):
		shown.tick = _damage(data.tick)
	return skills.describe(key,shown)

func _update_details() -> void:
	super()
	_update_space_help()
	travel.tooltip_text = space_help
	for slot in buttons:
		var skill: String = master.loadout.skill_for(slot)
		var data := _stats(skill)
		details[slot] = data
		var tooltip: String = _description(skill,data)+"\n%s   ·   %s s cooldown" % [_range_label(data),String.num(_cooldown_seconds(data.cooldown),3)]
		_set_skill(slot,data.title,data.get("id",skill),Color(data.tint),tooltip)

func _update_space_help() -> void:
	pass

func _price(data: Dictionary) -> String:
	return master.ui.cost_label(data.mana) if data.mana>0 else "Free"

func _can_pay(data: Dictionary) -> bool:
	return master.ui.can_pay(data.mana)

func _busy() -> bool:
	return master.hero.travel_time>0

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _refresh() -> void:
	_refresh_resources()
	notice.text = master.message if master.message_time>0 else ""
	for slot in buttons:
		var skill: String = master.loadout.skill_for(slot)
		var data: Dictionary = details[slot]
		var remaining: float = master.cooldowns[skill]
		if not master.battle.unlocked(skill):
			buttons[slot].disabled = true
			buttons[slot].modulate = Color("a9b0bc")
			timers[slot].value = 0
			costs[slot].text = "Lv %d" % master.battle.level_for(skill)
			costs[slot].add_theme_color_override("font_color",GOLD)
			continue
		buttons[slot].modulate = Color.WHITE
		var enough := _can_pay(data)
		buttons[slot].disabled = remaining>0 or not enough or _busy()
		timers[slot].value = 1.0-remaining/data.cooldown
		costs[slot].text = "%.1f s" % (ceilf(_cooldown_seconds(remaining)*10)/10) if remaining>0 else _price(data)
		costs[slot].add_theme_color_override("font_color",GOLD if remaining>0 else (STEEL if enough else RED))

func _book(panel: Panel) -> void:
	var content := _book_body(panel,book_help,space_help,flask_help)
	for key in master.loadout.catalog:
		var data := _stats(key,true)
		var cost := _price(data)
		var numbers := "%s  ·  %s  ·  %s s" % [cost,_range_label(data),String.num(_cooldown_seconds(data.cooldown),3).trim_suffix(".0")]
		_book_row(content,key,_make_icon(key,true),Color(data.tint),data.title,numbers,_description(key,data))
	_refresh_book_status()
