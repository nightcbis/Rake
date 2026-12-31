extends CanvasLayer

const Bindings = preload("res://scripts/Bindings.gd")
const Flask = preload("res://scripts/Flask.gd")
const FlaskIcon = preload("res://scripts/FlaskIcon.gd")
const RESOURCE_COLORS := FlaskIcon.TINTS
const GOLD := Color("efd293")
const MINT := Color("86f3be")
const LIGHT := Color("f5efdf")
const MUTED := Color("b0c2c3")
const PANEL := Color("10181ff7")
const EDGE := Color("48605e")
const DOCK_KEYS := preload("res://scripts/SkillLoadout.gd").SLOTS
var backdrop := Color("1b1116f7")
var trim := Color("ae7950")
var key_color := Color("301b21")
var mouse_color := Color("22212b")
const RED := Color("ff9387")
const STEEL := Color("b1ddec")
const HUD_BASE_SIZE := Vector2(1280,720)
const TOP_ANCHOR_Y := 18.0
const BOTTOM_ANCHOR_Y := 704.0
var buttons := {}
var costs := {}
var timers := {}
var titles := {}
var icons := {}
var shortcut_labels := {}
var menu_buttons: Array[Button] = []
var book_caption: String
var travel_key: Label
var flask_keys: Array[Label] = []
var master
var dock: Control
var overlay: Control
var page := ""
var bars: Array[ProgressBar] = []
var stats: Array[Label] = []
var flask_buttons: Array[Button] = []
var flask_counts: Array[Label] = []
var travel: Panel
var xp_bar: ProgressBar
var xp_label: Label
var unlock_hint: Label
var shown_level := 1
var unlock_time := 0.0
var hint_level := 0
var travel_status: Label
var travel_bar: ProgressBar
var school := ""
var book_title := "Grimoire"
var top_layer: Control
var bottom_layer: Control

func _style(bg: Color, edge: Color, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func _place(parent: Node, child: Control, rect: Rect2) -> void:
	var destination := parent
	if parent==self and is_instance_valid(top_layer) and child!=top_layer and child!=bottom_layer and child!=overlay:
		destination = top_layer if rect.position.y<300 else bottom_layer
	destination.add_child(child)
	child.position = rect.position
	child.size = rect.size

func _build_edge_layers() -> void:
	top_layer = Control.new()
	bottom_layer = Control.new()
	for layer_control in [top_layer,bottom_layer]:
		layer_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer_control.clip_contents = false
		_place(self,layer_control,Rect2(Vector2.ZERO,HUD_BASE_SIZE))

func set_edge_scale(percent: int, viewport_size: Vector2) -> void:
	if not is_instance_valid(top_layer) or not is_instance_valid(bottom_layer):
		return
	var factor := clampf(float(percent)/100.0,0.5,1.5)
	var horizontal_offset := (viewport_size.x-HUD_BASE_SIZE.x*factor)*0.5
	var size := Vector2(factor,factor)
	top_layer.scale = size
	bottom_layer.scale = size
	# Keep the shortcut buttons at their original top margin while they scale.
	top_layer.position = Vector2(horizontal_offset,TOP_ANCHOR_Y*(1.0-factor))
	# The dock ends at y=704, leaving its original 16 px bottom margin intact.
	bottom_layer.position = Vector2(horizontal_offset,BOTTOM_ANCHOR_Y*(1.0-factor))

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

func _shortcut_rect(index: int) -> Rect2:
	return Rect2(694+115*index,18,109,38)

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

func _set_key(label: Label, action: String, pixels: int) -> void:
	var text := Bindings.label(action)
	label.clip_text = true
	label.text = text
	label.tooltip_text = text
	var font := label.get_theme_font("font")
	while pixels>9 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > label.size.x:
		pixels -= 1
	label.add_theme_font_size_override("font_size",pixels)

func _build_dock(shortcut: String) -> void:
	book_caption = shortcut
	master.ui.bindings_changed.connect(refresh_controls)
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_edge_layers()
	dock = _panel(self,Rect2(48,579,1184,125),backdrop,trim)
	_resources()
	travel.add_theme_stylebox_override("panel",_style(backdrop,trim,7))
	travel_bar.add_theme_stylebox_override("fill",_style(GOLD,GOLD,2))
	travel_status.add_theme_color_override("font_color",GOLD)
	for i in 2:
		var b := flask_buttons[i]
		b.add_theme_stylebox_override("normal",_style(key_color,trim,5))
		b.add_theme_stylebox_override("disabled",_style(key_color.darkened(0.25),trim.darkened(0.45),5))
	for j in 3:
		var menu := _button(self,"",_shortcut_rect(j),LIGHT,toggle.bind(["Spells","Talents","Bag"][j]),15)
		menu.clip_text = true
		menu_buttons.append(menu)
		menu.add_theme_stylebox_override("normal",_style(backdrop,trim,6))
	_refresh_shortcuts()

# All classes share the same six positions, regardless of skill unlocks or form.
func _add_slot(key: String, title: String, hue: Color, icon: Control, pressed: Callable) -> void:
	var i := DOCK_KEYS.find(key)
	var x := 236+i*155+(8 if i>=4 else 0)
	var b := _button(dock,"",Rect2(x,12,146,101),hue,pressed)
	buttons[key] = b
	b.name = key
	var cap := _panel(b,Rect2(7,7,34,25),backdrop,hue.darkened(0.54))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shortcut_labels[key] = _label(cap,"",Rect2(0,0,34,24),14,hue,true)
	_refresh_slot(key)
	var rect := Rect2(50,16,46,46) if school=="WARRIOR" else Rect2(46,8,54,54)
	icons[key] = icon
	_place(b,icon,rect)
	costs[key] = _label(b,"",Rect2(87,7,58,24),12,STEEL,true)
	titles[key] = _label(b,title,Rect2(0,60,146,28),16,LIGHT,true)
	var line := ProgressBar.new()
	line.show_percentage = false
	line.max_value = 1.0
	line.step = 0.005
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_stylebox_override("background",_style(backdrop,Color("120c0e"),2))
	_place(b,line,Rect2(10,91,126,3))
	timers[key] = line
	_tint_slot(key,hue)

func _tint_slot(slot: String, hue: Color) -> void:
	var b: Button = buttons[slot]
	var bg := mouse_color if slot in ["M1","M2"] else key_color
	b.add_theme_stylebox_override("normal",_style(bg,hue.darkened(0.48),5))
	b.add_theme_stylebox_override("disabled",_style(bg.darkened(0.35),trim.darkened(0.51),5))
	b.add_theme_stylebox_override("hover",_style(bg.lightened(0.1),hue,5))
	shortcut_labels[slot].add_theme_color_override("font_color",hue)
	shortcut_labels[slot].get_parent().add_theme_stylebox_override("panel",_style(backdrop,hue.darkened(0.54),10))
	timers[slot].add_theme_stylebox_override("fill",_style(hue,hue,2))

func _meter(x: int, y: int, width: int, tint: Color, parent: Control = dock) -> void:
	stats.append(_label(parent,"",Rect2(x,y,width,21),15,tint))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",_style(Color("060b11"),Color("344249"),3))
	bar.add_theme_stylebox_override("fill",_style(tint.darkened(0.23),tint,3))
	_place(parent,bar,Rect2(x,y+24,width,8))
	bars.append(bar)

func _build_space() -> void:
	travel = _panel(self,Rect2(48,526,232,46))
	travel_key = _label(travel,"",Rect2(12,2,63,38),14,GOLD)
	_label(travel,"Shield" if master.arena.warrior else master.hero.travel_name,Rect2(78,2,91,38),16,LIGHT)
	travel_status = _label(travel,"",Rect2(167,2,57,38),14,MINT,true)
	travel_bar = ProgressBar.new()
	travel_bar.show_percentage = false
	travel_bar.max_value = master.hero.travel_recharge()
	travel_bar.step = 0.01
	travel_bar.add_theme_stylebox_override("background",_style(Color("0b121a"),Color("0b121a"),2))
	travel_bar.add_theme_stylebox_override("fill",_style(MINT,MINT,2))
	_place(travel,travel_bar,Rect2(12,37,208,3))

func _refresh_slot(key: String) -> void:
	var action: String = Bindings.SLOTS[key]
	_set_key(shortcut_labels[key],action,14)
	var event := InputMap.action_get_events(action)[0]
	buttons[key].button_mask = MOUSE_BUTTON_MASK_LEFT
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		buttons[key].button_mask |= MOUSE_BUTTON_MASK_RIGHT

func _refresh_shortcuts() -> void:
	for i in menu_buttons.size():
		var action: String = ["spellbook","talents","inventory"][i]
		var menu := menu_buttons[i]
		var text: String = Bindings.label(action)+"   "+[book_caption,"Talents","Bag"][i]
		menu.text = text
		menu.tooltip_text = text
		var pixels := 15
		while pixels>10 and menu.get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x>100:
			pixels -= 1
		menu.add_theme_font_size_override("font_size",pixels)
	_set_key(travel_key,"special_ability",14)
	_travel_details()
	for i in flask_keys.size():
		_set_key(flask_keys[i],"flask_%d" % (i+1),15)

func refresh_controls() -> void:
	for key in shortcut_labels:
		_refresh_slot(key)
	_refresh_shortcuts()
	_update_details()
	hint_level = 0
	unlock_time = 0
	_refresh_progress()

func _travel_details() -> void:
	travel_bar.max_value = master.hero.travel_recharge()
	travel.tooltip_text = "Press %s to travel up to %d m. Move or aim with the mouse. Recharges in %s seconds." % [travel_key.text,master.hero.TRAVEL_RANGE,travel_bar.max_value]

func _update_details() -> void:
	_travel_details()

# Quick Hands speeds the running timer. Rune reduction is already included
# in the duration assigned when casting.
func _cooldown_seconds(duration: float) -> float:
	return duration/master.hero.passives.rate("haste",0.05)

func _damage(base: float) -> int:
	return master.hero.bag.displayed_damage(base,master.battle.hp_scale)

func _build_xp() -> void:
	var fill := Color("327f79")
	match school:
		"ROGUE": fill = Color("97413b")
		"WARRIOR": fill = Color("315984")
		"NECROMANCER": fill = Color("337054")
	var frame := _panel(self,Rect2(872,526,360,46),PANEL,GOLD.darkened(0.35))
	xp_bar = ProgressBar.new()
	xp_bar.name = "XPBar"
	xp_bar.show_percentage = false
	xp_bar.tooltip_text = xp_tooltip(master.battle)
	xp_bar.add_theme_stylebox_override("background",_style(Color("0b121a"),EDGE,4))
	xp_bar.add_theme_stylebox_override("fill",_style(fill,fill.lightened(0.24),4))
	_place(frame,xp_bar,Rect2(7,7,346,32))
	xp_label = _label(xp_bar,"",Rect2(0,0,346,32),15,LIGHT,true)
	xp_label.add_theme_constant_override("outline_size",4)
	xp_label.add_theme_color_override("font_outline_color",Color("081118"))

	unlock_hint = _label(self,"",Rect2(872,491,360,33),16,GOLD,true)
	unlock_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_hint.add_theme_constant_override("outline_size",6)
	unlock_hint.add_theme_color_override("font_outline_color",Color("081118"))

func _ability_name(key: String) -> String:
	return key

func _unlock_text(key: String) -> String:
	if key == "Space":
		return Bindings.label("special_ability")+"   ·   "+("Shield Block" if master.arena.warrior else master.hero.travel_name)
	return _ability_name(key)

static func xp_tooltip(battle) -> String:
	return "Defeat an enemy for %d XP or a guardian for %d XP." % [battle.ENEMY_XP,battle.GUARDIAN_XP]

static func update_xp(bar: ProgressBar, label: Label, battle) -> void:
	var full: bool = battle.level >= battle.MAX_LEVEL
	bar.max_value = battle.xp_per_level
	bar.value = bar.max_value if full else battle.xp
	label.text = "Level %d         •         " % battle.level + ("MAX" if full else "%d / %d XP" % [battle.xp,battle.xp_per_level])

func _refresh_progress() -> void:
	var battle = master.battle
	var full: bool = battle.level >= battle.MAX_LEVEL
	update_xp(xp_bar,xp_label,battle)
	# Queue announcements so a group kill cannot hide an intervening unlock.
	if unlock_time > 0:
		unlock_time -= get_process_delta_time()
		if unlock_time > 0:
			return
	elif hint_level == battle.level:
		return
	hint_level = battle.level
	if shown_level < battle.level:
		var ability := _unlock_text(battle.unlocks[shown_level]) if shown_level<battle.unlocks.size() else ""
		shown_level += 1
		if shown_level>=10:
			ability += ("   ·   " if ability else "")+"+1 talent point   [%s]" % Bindings.label("talents")
		unlock_hint.text = ("Unlocked   ·   "+ability) if ability else "Level %d" % shown_level
		unlock_hint.add_theme_color_override("font_color",MINT)
		unlock_time = 2.4
	elif battle.level<battle.unlocks.size():
		unlock_hint.text = "Lv %d   ·   %s" % [battle.level+1,_unlock_text(battle.unlocks[battle.level])]
		unlock_hint.add_theme_color_override("font_color",GOLD)
	else:
		unlock_hint.text = "Talents at level 10" if battle.level<10 else ("Maximum level" if full else "Lv %d   ·   +1 talent point" % (battle.level+1))

func _resources() -> void:
	_build_space()
	_build_xp()
	for i in 2:
		var flask: Flask = master.panels.flasks[i]
		var hue: Color = RESOURCE_COLORS[flask.kind]
		var b := _button(dock,"",Rect2(14,13+53*i,74,45),hue,master.panels.use_flask.bind(i))
		b.tooltip_text = flask.description()
		flask_buttons.append(b)
		flask_keys.append(_label(b,"",Rect2(2,0,26,45),15,GOLD,true))
		var bottle := FlaskIcon.new()
		bottle.tint = hue
		_place(b,bottle,Rect2(26,9,26,26))
		flask_counts.append(_label(b,"",Rect2(48,0,25,45),15,LIGHT,true))
		_meter(99,17+53*i,119,hue)
		bars[i].step = 0.01

func _refresh_space() -> void:
	var remaining: float = master.hero.travel_cooldown
	travel_bar.value = travel_bar.max_value-remaining
	travel_status.text = "Ready" if remaining<=0 else "%.1f s" % (ceilf(remaining*10)/10.0)

func _refresh_resources() -> void:
	_refresh_progress()
	if master.battle.unlocked("Space"):
		travel.modulate = Color.WHITE
		_refresh_space()
	else:
		travel.modulate = Color("acb3bc")
		travel_bar.value = 0
		travel_status.text = "Lv %d" % master.battle.level_for("Space")
	var arena = master.arena
	var ui = master.ui
	var values := [arena.life,master.rage if arena.warrior else int(ui.mana)]
	var caps := [arena.max_life,master.MAX_RAGE if arena.warrior else ui.max_mana]
	for i in 2:
		stats[i].text = "%s   %s / %d" % [["Life","Rage" if arena.warrior else "Mana"][i],String.num(values[i],2).trim_suffix(".0"),caps[i]]
		bars[i].max_value = caps[i]
		bars[i].value = values[i]
		var flask: Flask = master.panels.flasks[i]
		flask_counts[i].text = str(flask.charges)
		flask_buttons[i].disabled = not flask.can_use(arena,ui)
		flask_buttons[i].modulate = Color("80878e") if flask.charges==0 else Color.WHITE

func handle_menu(event: InputEvent) -> void:
	if event.is_action_pressed("spellbook"):
		toggle("Spells")
	elif event.is_action_pressed("talents"):
		toggle("Talents")
	elif event.is_action_pressed("inventory"):
		toggle("Bag")
	elif event.is_action_pressed("ui_cancel"):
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
		if which=="Talents":
			var tree := preload("res://scripts/TalentMap.gd").new()
			_place(overlay,tree,Rect2(0,0,1280,720))
			tree.setup(master,close)
			return
		_open_book()

func _open_book() -> void:
	var panel := _panel(overlay,Rect2(73,58,1134,604),PANEL,Color("958768"))
	_label(panel,school,Rect2(34,21,250,27),15,MINT)
	_label(panel,book_title,Rect2(33,46,440,47),33,LIGHT)
	_button(panel,"Close   ×",Rect2(995,28,102,39),GOLD,close)
	_book(panel)

func _book(_panel_node: Panel) -> void:
	pass
