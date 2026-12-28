extends "res://scripts/ClassHUD.gd"

var skills: GDScript
var glyph_type: GDScript
var book_help := ""
var space_help := ""
var flask_help := ""
var details := {}
var notice: Label

func _stats(key: String) -> Dictionary:
	return skills.stats(key,master.ranks)

func _make_icon(key: String) -> Control:
	var icon: Control = glyph_type.new()
	var data := _stats(key)
	icon.key = data.get("id",key)
	icon.tint = Color(data.tint)
	return icon

func _glyph(parent: Control, key: String, rect: Rect2) -> Control:
	var icon := _make_icon(key)
	_place(parent,icon,rect)
	return icon

func _ready() -> void:
	book_title = "Techniques"
	_build_dock("X   Skills")
	for key in skills.BOOK:
		var data: Dictionary = skills.BOOK[key]
		_add_slot(key,data.title,Color(data.tint),_make_icon(key),master.dock_attack.bind(key))
	notice = _label(self,"",Rect2(301,527,678,44),19,GOLD,true)
	notice.add_theme_constant_override("outline_size",6)
	notice.add_theme_color_override("font_outline_color",Color("130b11"))
	_update_details()
	_refresh()

func _ability_name(key: String) -> String:
	return key+"   ·   "+_stats(key).title

func _range_label(data: Dictionary) -> String:
	return "Self" if data.reach==0 else str(data.reach).trim_suffix(".0")+" m"

func _update_details() -> void:
	_update_space_help()
	travel.tooltip_text = space_help
	for key in buttons:
		var data := _stats(key)
		details[key] = data
		titles[key].text = data.title
		icons[key].key = data.get("id",key)
		icons[key].queue_redraw()
		buttons[key].tooltip_text = skills.describe(key,data)+"\n%s   ·   %s s cooldown" % [_range_label(data),data.cooldown]

func _update_space_help() -> void:
	pass

func _price(data: Dictionary) -> String:
	return "%d MP" % data.mana if data.mana>0 else "Free"

func _can_pay(data: Dictionary) -> bool:
	return master.ui.mana>=data.mana

func _busy() -> bool:
	return master.hero.travel_time>0

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _refresh() -> void:
	_refresh_resources()
	notice.text = master.message if master.message_time>0 else ""
	for key in buttons:
		var data: Dictionary = details[key]
		var remaining: float = master.cooldowns[key]
		if not master.battle.unlocked(key):
			buttons[key].disabled = true
			buttons[key].modulate = Color("a9b0bc")
			timers[key].value = 0
			costs[key].text = "Lv %d" % master.battle.level_for(key)
			costs[key].add_theme_color_override("font_color",GOLD)
			continue
		buttons[key].modulate = Color.WHITE
		var enough := _can_pay(data)
		buttons[key].disabled = remaining>0 or not enough or _busy()
		timers[key].value = 1.0-remaining/data.cooldown
		costs[key].text = "%.1f s" % (ceilf(remaining*10)/10) if remaining>0 else _price(data)
		costs[key].add_theme_color_override("font_color",GOLD if remaining>0 else (STEEL if enough else RED))

func _book(panel: Panel) -> void:
	_label(panel,book_help,Rect2(287,51,701,34),16,MUTED)
	var i := 0
	for key in skills.BOOK:
		var data := _stats(key)
		var hue := Color(data.tint)
		var row := _panel(panel,Rect2(32+540*(i%2),107+(i/2)*126,528,115),backdrop,hue.darkened(0.55))
		_glyph(row,key,Rect2(18,13,57,57))
		_label(row,key,Rect2(13,69,67,30),18,hue,true)
		_label(row,data.title,Rect2(91,9,204,29),19,hue if master.battle.unlocked(key) else MUTED)
		_label(row,"Lv %d" % master.battle.level_for(key),Rect2(13,91,67,22),13,GOLD,true)
		var cost := _price(data)
		var numbers := "%s  ·  %s  ·  %s s" % [cost,_range_label(data),String.num(data.cooldown,2).trim_suffix(".0")]
		_label(row,numbers,Rect2(289,10,224,29),15,GOLD,true)
		_label(row,skills.describe(key,data),Rect2(91,42,427,62),16,LIGHT)
		i += 1
	_label(panel,"SPACE    ·    Lv %d     " % master.battle.level_for("Space")+space_help,Rect2(34,495,1070,35),18,GOLD)
	_label(panel,flask_help,Rect2(34,538,1080,31),16,LIGHT)

func _tree(panel: Panel) -> void:
	_label(panel,"%d unspent    ·    Earn one point per seal. Learn each branch from top to bottom." % master.points(),Rect2(273,52,715,32),16,GOLD)
	for branch in 3:
		var x := 32+branch*360
		var hue: Color = [RED,STEEL,Color("bada72")][branch]
		_label(panel,skills.TRACKS[branch],Rect2(x,100,350,34),21,hue,true)
		for tier in 3:
			var data: Array = skills.TALENTS[branch*3+tier]
			var owned: bool = master.ranks[branch]>tier
			var b := _button(panel,"",Rect2(x,145+tier*136,350,123),hue,_learn.bind(branch,tier))
			b.disabled = master.ranks[branch]!=tier or master.points()==0
			if owned:
				b.add_theme_stylebox_override("disabled",_style(Color("27372e"),MINT))
			_label(b,data[0]+("   ✓" if owned else ""),Rect2(9,11,332,31),19,hue,true)
			var line := _label(b,"",Rect2(12,43,326,64),16,LIGHT,true)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.text = data[1]
	_label(panel,"Your talents last for this run. Press X to see the updated skill values.",Rect2(34,553,1065,29),16,MUTED,true)

func _learn(branch: int, tier: int) -> void:
	if master.learn(branch,tier):
		_update_details()
		_refresh()
		close()
		toggle("Talents")
