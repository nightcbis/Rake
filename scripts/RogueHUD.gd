extends "res://scripts/ClassHUD.gd"

const Skills = preload("res://scripts/RogueSkills.gd")
const Glyph = preload("res://scripts/RogueGlyph.gd")
const LEATHER := Color("1b1116f7")
const COPPER := Color("ae7950")
const RED := Color("ff9387")
const STEEL := Color("b1ddec")
var buttons := {}
var costs := {}
var timers := {}
var details := {}
var notice: Label

func _glyph(parent: Control, key: String, rect: Rect2) -> void:
	var icon := Glyph.new()
	icon.key = key
	icon.tint = Color(Skills.BOOK[key].tint)
	_place(parent,icon,rect)

func _ready() -> void:
	layer = 15
	school = "ROGUE"
	book_action = "rogue_skills"
	book_title = "Techniques"
	process_mode = Node.PROCESS_MODE_ALWAYS
	dock = _panel(self,Rect2(48,579,1184,125),LEATHER,COPPER)
	_resources()
	travel.add_theme_stylebox_override("panel",_style(LEATHER,COPPER,7))
	travel_bar.add_theme_stylebox_override("fill",_style(GOLD,GOLD,2))
	travel_status.add_theme_color_override("font_color",GOLD)
	for i in 2:
		var b := flask_buttons[i]
		b.add_theme_stylebox_override("normal",_style(Color("38242a"),COPPER,5))
		b.add_theme_stylebox_override("disabled",_style(Color("251b21"),Color("61413a"),5))
	var i := 0
	for key in Skills.BOOK:
		var data: Dictionary = Skills.BOOK[key]
		var hue := Color(data.tint)
		var x := 236+i*155+(8 if i>=4 else 0)
		var b := _button(dock,"",Rect2(x,12,146,101),hue,master.dock_attack.bind(key))
		var bg := Color("301b21") if i<4 else Color("22212b")
		b.add_theme_stylebox_override("normal",_style(bg,hue.darkened(0.48),5))
		b.add_theme_stylebox_override("disabled",_style(bg.darkened(0.35),Color("513738"),5))
		b.add_theme_stylebox_override("hover",_style(bg.lightened(0.1),hue,5))
		buttons[key] = b
		var cap := _panel(b,Rect2(7,7,34,25),Color("180f14"),hue.darkened(0.54))
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label(cap,key,Rect2(0,0,34,24),15,hue,true)
		var icon := Rect2(46,8,54,54)
		_glyph(b,key,icon)
		costs[key] = _label(b,"",Rect2(93,7,50,24),12,STEEL,true)
		_label(b,data.title,Rect2(0,60,146,28),16,LIGHT,true)
		var line := ProgressBar.new()
		line.show_percentage = false
		line.max_value = 1.0
		line.step = 0.005
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_stylebox_override("background",_style(Color("120c0e"),Color("120c0e"),2))
		line.add_theme_stylebox_override("fill",_style(hue,hue,2))
		_place(b,line,Rect2(10,91,126,3))
		timers[key] = line
		i += 1
	notice = _label(self,"",Rect2(301,527,678,44),19,GOLD,true)
	notice.add_theme_constant_override("outline_size",6)
	notice.add_theme_color_override("font_outline_color",Color("130b11"))
	for j in 3:
		var menu := _button(self,["X   Skills","K   Talents","I   Bag"][j],Rect2(894+115*j,25,109,38),
			LIGHT,toggle.bind(["Spells","Talents","Bag"][j]),15)
		menu.add_theme_stylebox_override("normal",_style(LEATHER,COPPER,6))
	_update_details()
	_refresh()

func _update_details() -> void:
	travel.tooltip_text = "Dash up to 4 m. Deal %d damage once to each enemy you pass. Recharges in 2 seconds." % master.dash_damage()
	for key in buttons:
		var data := Skills.stats(key,master.ranks)
		details[key] = data
		buttons[key].tooltip_text = Skills.describe(key,data)+"\n%s m   ·   %s s cooldown" % [data.reach,data.cooldown]

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _refresh() -> void:
	_refresh_resources()
	notice.text = master.message if master.message_time>0 else ""
	for key in buttons:
		var data: Dictionary = details[key]
		var remaining: float = master.cooldowns[key]
		var enough: bool = master.ui.mana>=data.mana
		buttons[key].disabled = remaining>0 or not enough or master.hero.travel_time>0
		timers[key].value = 1.0-remaining/data.cooldown
		costs[key].text = "%.1f s" % (ceilf(remaining*10)/10) if remaining>0 else ("%d MP" % data.mana if data.mana>0 else "Free")
		costs[key].add_theme_color_override("font_color",GOLD if remaining>0 else (STEEL if enough else RED))

func _book(panel: Panel) -> void:
	_label(panel,"Aim with the cursor. Each attack fires directly. Both mouse attacks are free.",Rect2(287,51,701,34),16,MUTED)
	var i := 0
	for key in Skills.BOOK:
		var data := Skills.stats(key,master.ranks)
		var hue := Color(data.tint)
		var row := _panel(panel,Rect2(32+540*(i%2),107+(i/2)*126,528,115),LEATHER,hue.darkened(0.55))
		_glyph(row,key,Rect2(18,13,57,57))
		_label(row,key,Rect2(13,69,67,30),18,hue,true)
		_label(row,data.title,Rect2(91,9,204,29),19,hue)
		var cost := "%d MP" % data.mana if data.mana>0 else "Free"
		var numbers := "%s  ·  %s m  ·  %s s" % [cost,str(data.reach).trim_suffix(".0"),String.num(data.cooldown,2).trim_suffix(".0")]
		_label(row,numbers,Rect2(289,10,224,29),15,GOLD,true)
		_label(row,Skills.describe(key,data),Rect2(91,42,427,62),16,LIGHT)
		i += 1
	_label(panel,"SPACE    Dash     ·     4 m     ·     2 s cooldown     ·     %d damage per enemy passed" % master.dash_damage(),Rect2(34,495,1070,35),18,GOLD)
	_label(panel,"Dash with WASD or aim while standing still. Use 1 for health and 2 for mana. Each flask restores 25%.",Rect2(34,538,1080,31),16,LIGHT)

func _tree(panel: Panel) -> void:
	_label(panel,"%d unspent    ·    Earn one point per seal. Learn each branch from top to bottom." % master.points(),Rect2(273,52,715,32),16,GOLD)
	for branch in 3:
		var x := 32+branch*360
		var hue: Color = [RED,STEEL,Color("bada72")][branch]
		_label(panel,Skills.TRACKS[branch],Rect2(x,100,350,34),21,hue,true)
		for tier in 3:
			var data: Array = Skills.TALENTS[branch*3+tier]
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
