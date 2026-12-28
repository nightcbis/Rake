extends Control

const Style = preload("res://scripts/MenuStyle.gd")
const RunSave = preload("res://scripts/RunSave.gd")
const HeroCard = preload("res://scripts/HeroCard.gd")
@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var court = arena.get_node("Court")
@onready var camera: Camera3D = arena.get_node("Camera3D")
var game_view: Transform3D
var game_fov: float
var portal: MeshInstance3D
var shade: ShaderMaterial
var home := Control.new()
var selection := Control.new()
var cards: Array[HeroCard] = []
var status: Label
var load_button: Button
var start_button: Button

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
	load_button = Style.button(home,"Load Game",Rect2(120,398,338,59),_load_game)
	Style.button(home,"Exit Game",Rect2(120,471,338,59),get_tree().quit)
	status = Style.label(home,"",Rect2(22,556,534,56),16,Style.SILVER)
	var data := RunSave.read_run()
	load_button.disabled = data.is_empty()
	if data.is_empty():
		status.text = "Save unavailable" if FileAccess.file_exists(RunSave.slot) else "No saved game"
	else:
		status.text = "%s   ·   Level %d   ·   %s" % [data.hero,data.level,court.NAMES[data.map_id]]
	Style.label(selection,"Choose your character",Rect2(0,30,1280,80),48,Style.IVORY,true,1)
	Style.ornament(selection,Vector2(640,123),337)
	for hero in RunSave.CLASSES:
		var card := HeroCard.new()
		Style.place(selection,card,Rect2(56+237*cards.size(),157,220,421))
		card.setup(hero,arena.MAX_LIFE,ui.choose)
		cards.append(card)
	Style.button(selection,"Back",Rect2(531,619,218,54),_back)

func _frame_portal() -> void:
	game_view = camera.transform
	game_fov = camera.fov
	camera.position = court.exit_position+Vector3(-1.75,2.06,4.0)
	camera.rotation = Vector3.ZERO
	camera.fov = 71
	portal = MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(5.62,5.62)
	portal.mesh = face
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://scripts/MenuPortal.gdshader")
	glow.set_shader_parameter("grain",court.surface.get_shader_parameter("grain"))
	glow.set_shader_parameter("tint",Color(court.LIGHT[court.map_id]))
	portal.material_override = glow
	arena.add_child(portal)
	portal.position = court.exit_position+Vector3(0,2,0.01)

func leave() -> void:
	hide()
	camera.transform = game_view
	camera.fov = game_fov
	portal.hide()
	portal.queue_free()
	arena.get_node("HUD").show()

func _select() -> void:
	home.hide()
	selection.show()
	shade.set_shader_parameter("select_screen",true)
	for i in cards.size():
		cards[i].reveal(i)

func _back() -> void:
	selection.hide()
	home.show()
	shade.set_shader_parameter("select_screen",false)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode==KEY_ESCAPE and selection.visible:
		_back()
		get_viewport().set_input_as_handled()
	elif not get_viewport().gui_get_focus_owner() and event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_ENTER]:
		var first: Button = cards[0] if selection.visible else start_button
		first.grab_focus()
		get_viewport().set_input_as_handled()

func _load_game() -> void:
	var data := RunSave.read_run()
	if data.is_empty():
		status.text = "Could not read the saved game."
		load_button.disabled = true
		return
	get_tree().set_meta("rake_resume",data)
	if get_tree().reload_current_scene()!=OK:
		get_tree().remove_meta("rake_resume")
		status.text = "Could not open the saved cave."
