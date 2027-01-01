extends Control

const Style = preload("res://scripts/MenuStyle.gd")
const RunSave = preload("res://scripts/RunSave.gd")
const SavedCharacter = preload("res://scripts/SavedCharacter.gd")
const HeroCard = preload("res://scripts/HeroCard.gd")
@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var court = arena.get_node("Court")
@onready var camera: Camera3D = arena.get_node("Camera3D")
var game_view: Transform3D
var game_fov: float
var shade: ShaderMaterial
var home := Control.new()
var selection := Panel.new()
var cards: Array[HeroCard] = []
var status: Label
var load_button: Button
var start_button: Button
var load_panel: Control
var rows: Array[SavedCharacter] = []
var load_status: Label
var delete_prompt: ColorRect
var delete_row: SavedCharacter
var naming: ColorRect
var name_input: LineEdit
var selected_card: HeroCard
var name_status: Label

func _ready() -> void:
	name = "MainMenu"
	size = Vector2(1280,720)
	arena.get_node("HUD").hide()
	_frame_portal()
	var veil := ColorRect.new()
	shade = ShaderMaterial.new()
	shade.shader = preload("res://scripts/MenuShade.gdshader")
	veil.material = shade
	Style.place(self,veil,Rect2(Vector2.ZERO,size))
	Style.place(self,home,Rect2(Vector2.ZERO,size))
	selection.add_theme_stylebox_override("panel",Style.window_box())
	Style.place(self,selection,Rect2(24,44,1232,632))
	selection.hide()
	Style.label(home,"RAKE",Rect2(35,107,516,152),124,Style.GOLD,true,9)
	Style.ornament(home,Vector2(289,271),343)
	start_button = Style.button(home,"New Game",Rect2(120,325,338,59),_select,true)
	load_button = Style.button(home,"Load Game",Rect2(120,398,338,59),_show_saves)
	Style.button(home,"Exit Game",Rect2(120,471,338,59),get_tree().quit)
	status = Style.label(home,"",Rect2(22,556,534,56),16,Style.SILVER)
	_refresh_saves()
	Style.label(selection,"Choose your character",Rect2(0,20,1232,80),48,Style.IVORY,true,1)
	Style.ornament(selection,Vector2(616,113),337)
	for hero in RunSave.CLASSES:
		var card := HeroCard.new()
		Style.place(selection,card,Rect2(32+237*cards.size(),147,220,421))
		card.setup(hero,arena.MAX_LIFE,_name_character)
		cards.append(card)
	Style.escape_button(selection,_back)

func _name_character(hero: String) -> void:
	if naming:
		return
	if RunSave.character_limit_reached():
		status.text = "Character limit reached   ·   %d / %d" % [RunSave.MAX_CHARACTERS,RunSave.MAX_CHARACTERS]
		return
	selected_card = cards[RunSave.CLASSES.keys().find(hero)]
	for button in selection.find_children("*","Button",true,false):
		button.focus_mode = Control.FOCUS_NONE
	selection.hide()
	naming = ColorRect.new()
	naming.color = Style.VEIL
	Style.place(self,naming,Rect2(Vector2.ZERO,size))
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",Style.window_box())
	Style.place(naming,frame,Rect2(388,194,504,332))
	Style.label(frame,"Create "+hero,Rect2(12,18,390,50),30,Style.IVORY,true)
	Style.ornament(frame,Vector2(252,90),236,selected_card.hue)
	var label := Style.label(frame,"Character name",Rect2(44,110,310,30),17,Style.GOLD)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var count := Style.label(frame,"",Rect2(355,110,105,30),15,Style.SILVER)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	name_status = Style.label(frame,"",Rect2(44,205,416,28),14,Style.SILVER)
	name_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_input = LineEdit.new()
	name_input.max_length = RunSave.Inventory.NAME_LENGTH
	name_input.placeholder_text = "Enter a name"
	name_input.add_theme_font_size_override("font_size",22)
	name_input.add_theme_color_override("font_color",Style.IVORY)
	name_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_input.add_theme_stylebox_override("normal",Style.box(Color("14232f"),Color("51616b")))
	name_input.add_theme_stylebox_override("focus",Style.box(Color.TRANSPARENT,Style.GOLD))
	Style.place(frame,name_input,Rect2(44,148,416,54))
	Style.escape_button(frame,_cancel_name)
	var create := Style.button(frame,"Create",Rect2(154,240,196,54),_create,true)
	name_input.text_changed.connect(func(value: String):
		_update_name_check(value,count,create)
	)
	_update_name_check("",count,create)
	name_input.text_submitted.connect(func(_value: String): _create())
	name_input.grab_focus()

func _update_name_check(value: String, count: Label, create: Button) -> void:
	var clean := value.strip_edges()
	count.text = "%d / %d" % [value.length(),name_input.max_length]
	var duplicate := RunSave.character_name_taken(clean)
	var full := RunSave.character_limit_reached()
	if full:
		name_status.text = "Character limit reached"
		name_status.add_theme_color_override("font_color",Color("ffaa96"))
	elif clean.is_empty():
		name_status.text = "Enter a unique name"
		name_status.add_theme_color_override("font_color",Style.SILVER)
	elif duplicate:
		name_status.text = "That name is already in use"
		name_status.add_theme_color_override("font_color",Color("ffaa96"))
	else:
		name_status.text = "Name available"
		name_status.add_theme_color_override("font_color",Color("8ce5b5"))
	create.disabled = clean.is_empty() or duplicate or full

func _cancel_name() -> void:
	naming.hide()
	naming.queue_free()
	naming = null
	selection.show()
	for button in selection.find_children("*","Button",true,false):
		button.focus_mode = Control.FOCUS_ALL
	selected_card.grab_focus()

func _create() -> void:
	if not naming:
		return
	var clean := name_input.text.strip_edges()
	if clean.is_empty() or RunSave.character_limit_reached() or RunSave.character_name_taken(clean):
		return
	arena.player.bag.character_name = clean
	ui.choose(selected_card.text)

func _frame_portal() -> void:
	game_view = camera.transform
	game_fov = camera.fov
	camera.position = court.exit_position+Vector3(-1.75,2.06,4.0)
	camera.rotation = Vector3.ZERO
	camera.fov = 71
	court.portal.show()

func leave() -> void:
	hide()
	camera.transform = game_view
	camera.fov = game_fov
	court.portal.visible = arena.portal_open()
	arena.get_node("HUD").show()

func _select() -> void:
	home.hide()
	selection.show()
	shade.set_shader_parameter("select_screen",true)
	for i in cards.size():
		cards[i].reveal(i)

func _back() -> void:
	if load_panel:
		load_panel.hide()
		load_panel.queue_free()
		load_panel = null
		rows.clear()
		_refresh_saves()
	selection.hide()
	home.show()
	shade.set_shader_parameter("select_screen",false)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if delete_prompt:
		if event.keycode==KEY_ESCAPE:
			_cancel_delete()
			get_viewport().set_input_as_handled()
		return
	if naming:
		if event.keycode==KEY_ESCAPE:
			_cancel_name()
			get_viewport().set_input_as_handled()
		return
	if event.keycode==KEY_ESCAPE and (selection.visible or load_panel):
		_back()
		get_viewport().set_input_as_handled()
	elif not get_viewport().gui_get_focus_owner() and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_ENTER]:
		var first: Button = cards[0] if selection.visible else start_button
		if load_panel:
			first = rows[0]
		first.grab_focus()
		get_viewport().set_input_as_handled()

func _refresh_saves() -> Dictionary:
	var runs := RunSave.saved_runs()
	load_button.disabled = runs.is_empty()
	if runs.size()>=RunSave.MAX_CHARACTERS:
		status.text = "%d / %d characters   ·   character limit reached" % [runs.size(),RunSave.MAX_CHARACTERS]
		start_button.disabled = true
	else:
		start_button.disabled = false
		match runs.size():
			0: status.text = "No saved characters"
			1: status.text = "1 saved character"
			_: status.text = "%d saved characters" % runs.size()
	return runs

func _show_saves() -> void:
	var runs := _refresh_saves()
	if runs.is_empty():
		return
	home.hide()
	shade.set_shader_parameter("select_screen",true)
	load_panel = Panel.new()
	load_panel.add_theme_stylebox_override("panel",Style.window_box())
	load_panel.name = "SavedCharacters"
	var width := SavedCharacter.WIDTH
	var stride := SavedCharacter.HEIGHT+9
	var height := 210+stride*mini(5,runs.size())
	Style.place(self,load_panel,Rect2((1280-width)/2.0-32,(720-height)/2.0-12,width+64,height+24))
	Style.label(load_panel,"Load Game",Rect2(32,10,width,66),48,Style.IVORY,true,1)
	Style.ornament(load_panel,Vector2(width/2.0+32,85),302)
	var heading := Style.label(load_panel,"CHARACTER",Rect2(32+SavedCharacter.HERO_X,90,200,40),15,Style.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(load_panel,"LEVEL",Rect2(32+SavedCharacter.LEVEL_X-48,90,96,40),15,Style.GOLD)
	heading = Style.label(load_panel,"CURRENT MAP",Rect2(32+SavedCharacter.MAP_X,90,200,40),15,Style.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	Style.place(load_panel,scroll,Rect2(32,134,width+24,height-210))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",9)
	scroll.add_child(list)
	var ids := runs.keys()
	ids.sort_custom(func(a,b): return a.naturalnocasecmp_to(b)<0)
	for id in ids:
		var index := RunSave.CLASSES.keys().find(runs[id].hero)
		var card := cards[index]
		card.reveal(index)
		var row := SavedCharacter.new()
		row.custom_minimum_size = Vector2(width,SavedCharacter.HEIGHT)
		list.add_child(row)
		row.setup(card,runs[id],_resume,_ask_delete)
		rows.append(row)
	Style.escape_button(load_panel,_back)
	load_status = Style.label(load_panel,status.text,Rect2(185,height-54,width-185,50),16,Style.SILVER)
	load_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _ask_delete(data: Dictionary, row: SavedCharacter) -> void:
	if delete_prompt:
		return
	delete_row = row
	for button in load_panel.find_children("*","Button",true,false):
		button.focus_mode = Control.FOCUS_NONE
	load_panel.hide()
	delete_prompt = ColorRect.new()
	add_child(delete_prompt)
	var frame := Style.inventory_frame(delete_prompt,"Delete character?",Vector2(556,342))
	var nickname: String = data.get("bag",{}).get("name","")
	var hero: String = data.hero
	if data.get("slot",1)>1:
		hero += " #%d" % data.slot
	var title := Style.label(frame,nickname if nickname else hero,Rect2(24,93,508,44),27,Style.GOLD,true)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Style.label(frame,"%s   ·   Level %d" % [hero,data.level],Rect2(20,137,516,28),17,Style.SILVER)
	Style.label(frame,"This permanently deletes the character and their inventory.\nYour shared stash will be kept.",Rect2(12,178,532,62),16,Style.IVORY)
	var no := Style.escape_button(frame,_cancel_delete)
	var yes := Style.button(frame,"Delete character",Rect2(171,260,214,52),_confirm_delete.bind(data))
	yes.add_theme_stylebox_override("hover",Style.box(Color("572a29"),Color("f2aa98")))
	no.grab_focus()

func _cancel_delete() -> void:
	for button in load_panel.find_children("*","Button",true,false):
		button.focus_mode = Control.FOCUS_ALL
	delete_prompt.hide()
	delete_prompt.queue_free()
	delete_prompt = null
	load_panel.show()
	delete_row.grab_focus()
	delete_row = null

func _confirm_delete(data: Dictionary) -> void:
	if not delete_prompt:
		return
	var result := RunSave.delete_run(data)
	_cancel_delete()
	if result!=OK:
		load_status.text = "Could not delete the character. Reopen Load Game and try again."
		return
	_back()
	_show_saves()

func _resume(id: String) -> void:
	if delete_prompt:
		return
	var data: Dictionary = RunSave.saved_runs().get(id,{})
	if data.is_empty():
		load_status.text = "Could not read the selected save."
		return
	get_tree().set_meta("rake_resume",data)
	if get_tree().reload_current_scene()!=OK:
		get_tree().remove_meta("rake_resume")
		load_status.text = "Could not open the saved map."
