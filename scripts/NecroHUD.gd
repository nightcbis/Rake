extends CanvasLayer

const GOLD := Color("efd293")
const MINT := Color("86f3be")
const LIGHT := Color("f5efdf")
const MUTED := Color("b0c2c3")
const PANEL := Color("10181ff7")
const EDGE := Color("48605e")
const HUES := [Color("f6dbab"),Color("ff8097"),Color("bded72"),Color("74f1d0")]
var master
var dock: Control
var overlay: Control
var page := ""
var buttons: Array[Button] = []
var bars: Array[ProgressBar] = []
var stats: Array[Label] = []
var prompt: Label
var costs: Array[Label] = []
var secondary: Label
var notice: Label

func _style(bg: Color, edge: Color, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func _place(parent: Node, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size

func _panel(parent: Node, rect: Rect2, color := PANEL, edge := EDGE) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",_style(color,edge,10))
	_place(parent,panel,rect)
	return panel

func _label(parent: Node, text: String, rect: Rect2, size := 16, color := LIGHT, center := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(parent,label,rect)
	return label

func _button(parent: Node, text: String, rect: Rect2, color: Color, pressed: Callable, size := 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",size)
	b.add_theme_color_override("font_color",color)
	b.add_theme_color_override("font_disabled_color",color.darkened(0.25))
	b.add_theme_stylebox_override("normal",_style(Color("1d2b33"),color.darkened(0.6)))
	b.add_theme_stylebox_override("hover",_style(Color("293e43"),color))
	b.add_theme_stylebox_override("pressed",_style(Color("32464a"),GOLD))
	b.add_theme_stylebox_override("disabled",_style(Color("111c24"),Color("303b40")))
	b.pressed.connect(pressed)
	_place(parent,b,rect)
	return b

func _meter(x: int, y: int, width: int, tint: Color) -> void:
	stats.append(_label(dock,"",Rect2(x,y,width,21),15,tint))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",_style(Color("060b11"),Color("344249"),3))
	bar.add_theme_stylebox_override("fill",_style(tint.darkened(0.23),tint,3))
	_place(dock,bar,Rect2(x,y+24,width,8))
	bars.append(bar)

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	dock = _panel(self, Rect2(48,579,1184,125))
	_meter(22,16,188,Color("ff8396"))
	_meter(22,66,188,Color("78c9ff"))
	for i in 4:
		var key := "QERT".substr(i,1)
		var spell: Array = master.BOOK[key]
		var b := _button(dock,"",Rect2(235+i*179,14,170,66),HUES[i],master.dock_cast.bind(key))
		b.tooltip_text = spell[2]
		_label(b,key,Rect2(13,2,34,29),20,HUES[i])
		costs.append(_label(b,"",Rect2(63,4,103,24),14,MUTED,true))
		_label(b,spell[0],Rect2(3,30,164,29),16,LIGHT,true)
		buttons.append(b)
	_label(dock,"MOUSE 1     Bone Spear",Rect2(237,84,310,31),15,HUES[0],true)
	secondary = _label(dock,"MOUSE 2     Blood Drain   ·   9 MP",Rect2(565,84,374,31),15,HUES[1],true)
	_meter(971,16,189,MINT)
	notice = _label(dock,"",Rect2(971,59,189,42),16,GOLD)
	prompt = _label(self,"",Rect2(315,530,650,40),18,LIGHT,true)
	prompt.add_theme_constant_override("outline_size",7)
	prompt.add_theme_color_override("font_outline_color",Color("071218"))
	for i in 3:
		_button(self,["X   Spells","K   Talents","I   Bag"][i],Rect2(894+115*i,25,109,38),LIGHT,toggle.bind(["Spells","Talents","Bag"][i]),15)
	_refresh()

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _refresh() -> void:
	var ui = master.ui
	var values := [master.arena.life, int(ui.mana), master.souls]
	var caps := [5, ui.max_mana, 100]
	for i in 3:
		stats[i].text = "%s     %d / %d" % [["Life","Mana","Souls"][i],values[i],caps[i]]
		bars[i].max_value = caps[i]
		bars[i].value = values[i]
	notice.text = "Skeletons     %d / %d" % [master.battle.allies.size(),master.capacity()]
	secondary.text = "MOUSE 2     Blood Drain   ·   %d MP" % (0 if master.lich_time > 0 else master.BOOK["M2"][1])
	prompt.text = master.message if master.message_time > 0 else ""
	for i in 4:
		var key := "QERT".substr(i,1)
		var mana: int = master.BOOK[key][1] if master.lich_time <= 0 else 0
		if key == "T":
			costs[i].text = "%.1f s" % master.lich_time if master.lich_time>0 else ("Ready" if master.souls==100 else "100 souls")
			buttons[i].disabled = master.souls < 100 or master.lich_time > 0
		else:
			costs[i].text = "%d MP" % mana
			buttons[i].disabled = ui.mana < mana or (key=="Q" and master.battle.allies.size()>=master.capacity())
		buttons[i].modulate = Color("acb3bc") if buttons[i].disabled else Color.WHITE

func handle_menu(event: InputEventKey) -> void:
	if event.is_action_pressed("necro_grimoire"):
		toggle("Spells")
	elif event.keycode == KEY_K:
		toggle("Talents")
	elif event.keycode == KEY_I:
		toggle("Bag")
	elif event.keycode == KEY_ESCAPE:
		if get_tree().paused:
			close()
		else:
			toggle("Pause")
	else:
		return
	get_viewport().set_input_as_handled()

func close() -> void:
	if is_instance_valid(overlay):
		overlay.hide()
		overlay.queue_free()
		overlay = null
	master.panels.close_all_panels()
	page = ""

func toggle(which: String) -> void:
	if which != "Pause" and (master.arena.won or master.arena.life <= 0):
		return
	var repeat := page == which and get_tree().paused
	close()
	if repeat:
		return
	page = which
	if which == "Bag":
		master.panels.toggle_inventory()
	elif which == "Pause":
		master.panels.toggle_pause_menu()
	else:
		get_tree().paused = true
		overlay = ColorRect.new()
		overlay.color = Color("050b13aa")
		_place(self,overlay,Rect2(0,0,1280,720))
		var panel := _panel(overlay,Rect2(73,58,1134,604),PANEL,Color("958768"))
		_label(panel,"NECROMANCER",Rect2(34,21,250,27),15,MINT)
		_label(panel,"Grimoire" if page=="Spells" else "Talents",Rect2(33,46,440,47),33,LIGHT)
		_button(panel,"Close   ×",Rect2(995,28,102,39),GOLD,close)
		if page == "Spells":
			_book(panel)
		else:
			_tree(panel)

func _book(panel: Panel) -> void:
	_label(panel,"Aim with the cursor. Each key or mouse button casts immediately.",Rect2(307,55,760,28),16,MUTED)
	var i := 0
	for key in master.BOOK:
		var info: Array = master.BOOK[key]
		var cost := "100 souls" if key=="T" else ("%d MP" % info[1] if info[1] else "Free")
		var row := _panel(panel,Rect2(32+540*(i%2),109+(i/2)*126,528,115),Color("19262e"),Color("2d3e42"))
		var hue: Color = HUES[i] if i<4 else HUES[i-4]
		var badge := _panel(row,Rect2(17,26,62,62),hue.darkened(0.82),hue.darkened(0.4))
		_label(badge,key,Rect2(0,0,62,62),22,hue,true)
		_label(row,info[0],Rect2(98,12,270,33),20,LIGHT)
		_label(row,cost,Rect2(391,13,129,30),16,GOLD,true)
		_label(row,info[2],Rect2(98,47,425,55),15,MUTED)
		i += 1
	_label(panel,"M1    Left click          M2    Right click",Rect2(34,499,880,33),18,MINT)
	_label(panel,"Pick up green souls and wound guardians to charge Lich Form. Press K to spend talent points.",Rect2(34,541,1090,28),16,LIGHT)

func _tree(panel: Panel) -> void:
	_label(panel,"%d unspent    •    Start with one point and earn one per seal." % master.points(),Rect2(297,55,673,30),17,GOLD)
	for branch in 3:
		var x := 34+branch*359
		var hue: Color = [HUES[0],HUES[1],HUES[2]][branch]
		_label(panel,master.BRANCHES[branch],Rect2(x,96,342,46),22,hue,true)
		for tier in 3:
			var idx := branch*3+tier
			var data: Array = master.TRAITS[idx]
			var owned: bool = master.knows(data[0])
			var locked: bool = tier > 0 and not master.knows(master.TRAITS[idx-1][0])
			var y := 148+tier*136
			var b := _button(panel,"",Rect2(x,y,342,121),hue,_learn.bind(idx))
			b.disabled = locked or owned or master.points() == 0
			if owned:
				b.add_theme_stylebox_override("disabled",_style(Color("1d3935"),MINT))
			var title: String = data[0] + ("   ✓" if owned else "")
			_label(b,title,Rect2(4,8,334,30),19,hue if not locked else MUTED,true)
			_label(b,data[1],Rect2(5,37,332,76),16,LIGHT if not locked else MUTED,true)
	_label(panel,"Learn talents from top to bottom. Your choices last for this run.",Rect2(34,553,1066,28),16,MUTED,true)

func _learn(index: int) -> void:
	master.learn(index)
	close()
	toggle("Talents")
