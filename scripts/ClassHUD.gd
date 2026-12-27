extends CanvasLayer

const Flask = preload("res://scripts/Flask.gd")
const FlaskIcon = preload("res://scripts/FlaskIcon.gd")
const RESOURCE_COLORS := [Color("ff8396"),Color("78c9ff")]
const GOLD := Color("efd293")
const MINT := Color("86f3be")
const LIGHT := Color("f5efdf")
const MUTED := Color("b0c2c3")
const PANEL := Color("10181ff7")
const EDGE := Color("48605e")
var master
var dock: Control
var overlay: Control
var page := ""
var bars: Array[ProgressBar] = []
var stats: Array[Label] = []
var flask_buttons: Array[Button] = []
var flask_counts: Array[Label] = []
var travel: Panel
var travel_status: Label
var travel_bar: ProgressBar
var school := ""
var book_action := ""
var book_title := "Grimoire"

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

func _resources() -> void:
	travel = _panel(self,Rect2(48,526,232,46))
	travel.tooltip_text = "Press Space to travel up to %d m. Use WASD or aim with the mouse. Recharges in %d seconds." % [master.hero.TRAVEL_RANGE,master.hero.TRAVEL_COOLDOWN]
	_label(travel,"SPACE",Rect2(12,2,63,38),14,GOLD)
	_label(travel,master.hero.travel_name,Rect2(78,2,91,38),16,LIGHT)
	travel_status = _label(travel,"",Rect2(167,2,57,38),14,MINT,true)
	travel_bar = ProgressBar.new()
	travel_bar.show_percentage = false
	travel_bar.max_value = master.hero.TRAVEL_COOLDOWN
	travel_bar.step = 0.01
	travel_bar.add_theme_stylebox_override("background",_style(Color("0b121a"),Color("0b121a"),2))
	travel_bar.add_theme_stylebox_override("fill",_style(MINT,MINT,2))
	_place(travel,travel_bar,Rect2(12,37,208,3))
	for i in 2:
		var flask: Flask = master.panels.flasks[i]
		var hue: Color = RESOURCE_COLORS[flask.kind]
		var b := _button(dock,"",Rect2(14,13+53*i,74,45),hue,master.panels.use_flask.bind(i))
		b.tooltip_text = flask.description()
		flask_buttons.append(b)
		_label(b,str(i+1),Rect2(4,0,17,45),16,GOLD,true)
		var bottle := FlaskIcon.new()
		bottle.tint = hue
		_place(b,bottle,Rect2(19,5,34,34))
		flask_counts.append(_label(b,"",Rect2(48,0,25,45),15,LIGHT,true))
		_meter(99,17+53*i,119,RESOURCE_COLORS[i])
		bars[i].step = 0.01

func _refresh_resources() -> void:
	var remaining: float = master.hero.travel_cooldown
	travel_bar.value = travel_bar.max_value-remaining
	travel_status.text = "Ready" if remaining<=0 else "%.1f s" % (ceilf(remaining*10)/10.0)
	var arena = master.arena
	var ui = master.ui
	var values := [arena.life,int(ui.mana)]
	var caps := [arena.MAX_LIFE,ui.max_mana]
	for i in 2:
		stats[i].text = "%s   %s / %d" % [["Life","Mana"][i],String.num(values[i],2).trim_suffix(".0"),caps[i]]
		bars[i].max_value = caps[i]
		bars[i].value = values[i]
		var flask: Flask = master.panels.flasks[i]
		flask_counts[i].text = str(flask.charges)
		flask_buttons[i].disabled = not flask.can_use(arena,ui)
		flask_buttons[i].modulate = Color("80878e") if flask.charges==0 else Color.WHITE

func handle_menu(event: InputEventKey) -> void:
	if event.is_action_pressed(book_action):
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
		_label(panel,school,Rect2(34,21,250,27),15,MINT)
		_label(panel,book_title if page=="Spells" else "Talents",Rect2(33,46,440,47),33,LIGHT)
		_button(panel,"Close   ×",Rect2(995,28,102,39),GOLD,close)
		if page == "Spells":
			_book(panel)
		else:
			_tree(panel)

func _book(_panel_node: Panel) -> void:
	pass

func _tree(_panel_node: Panel) -> void:
	pass
