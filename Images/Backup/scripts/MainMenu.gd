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
var selection := Control.new()
var cards: Array[HeroCard] = []
var status: Label
var load_button: Button
var start_button: Button
var destination := OptionButton.new()
var load_panel: Control
var rows: Array[SavedCharacter] = []
var load_status: Label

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
	Style.place(self,selection,Rect2(Vector2.ZERO,size))
	selection.hide()
	Style.label(home,"RAKE",Rect2(35,107,516,152),124,Style.GOLD,true,9)
	Style.ornament(home,Vector2(289,271),343)
	start_button = Style.button(home,"New Game",Rect2(120,325,338,59),_select,true)
	load_button = Style.button(home,"Load Game",Rect2(120,398,338,59),_show_saves)
	Style.button(home,"Exit Game",Rect2(120,471,338,59),get_tree().quit)
	status = Style.label(home,"",Rect2(22,556,534,56),16,Style.SILVER)
	_refresh_saves()
	Style.label(selection,"Choose your character",Rect2(0,30,1280,80),48,Style.IVORY,true,1)
	Style.ornament(selection,Vector2(640,123),337)
	for hero in RunSave.CLASSES:
		var card := HeroCard.new()
		Style.place(selection,card,Rect2(56+237*cards.size(),157,220,421))
		card.setup(hero,arena.MAX_LIFE,_begin)
		cards.append(card)
	Style.button(selection,"Back",Rect2(56,619,170,54),_back)
	Style.label(selection,"Starting map",Rect2(731,619,165,54),19,Style.SILVER)
	destination.name = "Destination"
	destination.add_item("Random map")
	for title in court.NAMES:
		destination.add_item(title)
	destination.add_theme_font_size_override("font_size",19)
	destination.add_theme_color_override("font_color",Style.IVORY)
	destination.add_theme_stylebox_override("normal",Style.box(Color("101e29"),Color("94805b")))
	destination.add_theme_stylebox_override("hover",Style.box(Color("1d3040"),Style.GOLD))
	destination.get_popup().add_theme_font_size_override("font_size",18)
	destination.get_popup().add_theme_constant_override("v_separation",16)
	destination.get_popup().add_theme_stylebox_override("panel",Style.box(Style.INK,Style.GOLD))
	destination.alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.place(selection,destination,Rect2(908,619,316,54))

func _begin(hero: String) -> void:
	var id := destination.selected-1
	if id<0 or id==court.map_id:
		ui.choose(hero)
		return
	# Court constructs the collision geometry before the character spawns.
	get_tree().set_meta("rake_destination",{"id":id,"hero":hero})
	if get_tree().reload_current_scene()!=OK:
		get_tree().remove_meta("rake_destination")
		_back()
		status.text = "Could not open the selected map."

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
	court.portal.hide()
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
	load_panel = Control.new()
	load_panel.name = "SavedCharacters"
	var width := SavedCharacter.WIDTH
	var stride := SavedCharacter.HEIGHT+9
	var height := 210+stride*runs.size()
	Style.place(self,load_panel,Rect2((1280-width)/2.0,(720-height)/2.0,width,height))
	Style.label(load_panel,"Load Game",Rect2(0,0,width,66),48,Style.IVORY,true,1)
	Style.ornament(load_panel,Vector2(width/2.0,80),302)
	var heading := Style.label(load_panel,"CHARACTER",Rect2(SavedCharacter.HERO_X,90,200,40),15,Style.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(load_panel,"LEVEL",Rect2(SavedCharacter.LEVEL_X-48,90,96,40),15,Style.GOLD)
	heading = Style.label(load_panel,"CURRENT MAP",Rect2(SavedCharacter.MAP_X,90,200,40),15,Style.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in cards.size():
		var card := cards[i]
		if not runs.has(card.text):
			continue
		card.reveal(i)
		var row := SavedCharacter.new()
		Style.place(load_panel,row,Rect2(0,134+stride*rows.size(),width,SavedCharacter.HEIGHT))
		row.setup(card,runs[card.text],_resume)
		rows.append(row)
	Style.button(load_panel,"Back",Rect2(0,height-54,164,50),_back)
	load_status = Style.label(load_panel,"One save per class",Rect2(185,height-54,width-185,50),16,Style.SILVER)
	load_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _resume(hero: String) -> void:
	var data: Dictionary = RunSave.saved_runs().get(hero,{})
	if data.is_empty():
		load_status.text = "Could not read the %s save." % hero
		return
	get_tree().set_meta("rake_resume",data)
	if get_tree().reload_current_scene()!=OK:
		get_tree().remove_meta("rake_resume")
		load_status.text = "Could not open the saved map."
