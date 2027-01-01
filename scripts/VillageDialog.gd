extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Cartographer = preload("res://assets/models/cartographer-game.glb")

const MESSAGE := "Welcome to the village of Asstown.\nWe're all pretty much assholes here.\nI hope you're not planning on staying long?\nAnyways, please use the portal to the west or north to get out of our town.\nPlease don't come back."

var panels
var on_close: Callable
var portraits: Array[SubViewport] = []

func open(owner_panels, close_callback: Callable) -> void:
	panels = owner_panels
	on_close = close_callback
	name = "VillageDialog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = Style.VEIL
	size = Vector2(1280,720)
	_build()

func _build() -> void:
	var frame := Style.window(self,Vector2(1160,590))
	frame.name = "ConversationFrame"
	Style.label(frame,"HEARTHVALE VILLAGE",Rect2(0,16,1160,38),15,Style.GOLD,true,1)
	Style.label(frame,"A warm welcome",Rect2(0,42,1160,44),32,Style.IVORY,true)
	Style.ornament(frame,Vector2(580,98),350)

	var left := _portrait(frame,"You",_hero_path(),Rect2(28,124,278,382),0.08,Color("85cfff"))
	var right := _portrait(frame,"Big Asshole",Cartographer.resource_path,Rect2(854,124,278,382),-0.08,Color("4fd5c4"))
	left.name = "PlayerFace"
	right.name = "CartographerFace"

	var message_box := Panel.new()
	message_box.name = "Message"
	message_box.add_theme_stylebox_override("panel",Style.box(Color("111e29e8"),Color("5b806f"),9))
	Style.place(frame,message_box,Rect2(326,145,508,318))
	Style.label(message_box,"Big Asshole",Rect2(20,18,468,29),16,Color("70d7c3"),true)
	var message := Style.label(message_box,MESSAGE,Rect2(26,60,456,224),21,Style.IVORY,true)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_constant_override("line_spacing",7)
	Style.label(frame,"Click Close or press Escape",Rect2(326,474,508,27),14,Style.SILVER)
	Style.button(frame,"Close",Rect2(455,516,250,48),on_close,true).name = "Close"

func _hero_path() -> String:
	var hero: String = panels.ui.chosen_class.to_lower()
	return "res://assets/models/%s-game.glb" % hero

func _portrait(frame: Panel, title: String, path: String, rect: Rect2, turn: float, hue: Color) -> TextureRect:
	var card := Panel.new()
	card.add_theme_stylebox_override("panel",Style.box(Color("0b151ef7"),hue.darkened(0.5),9))
	Style.place(frame,card,rect)
	Style.label(card,title,Rect2(0,10,rect.size.x,27),16,hue,true)
	var view := _face_view(path,turn,hue)
	portraits.append(view)
	var portrait := TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = view.get_texture()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.place(card,portrait,Rect2(8,38,rect.size.x-16,rect.size.y-46))
	return portrait

func _face_view(path: String, turn: float, hue: Color) -> SubViewport:
	var view := SubViewport.new()
	view.name = "PortraitViewport"
	view.size = Vector2i(520,700)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.86
	camera.position = Vector3(0,1.73,6)
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c2d4eb")
	camera.environment.ambient_light_energy = 0.72
	view.add_child(camera)
	camera.look_at(Vector3(0,1.64,0))
	_add_light(view,Vector3(-38,-33,0),Color("fff0d9"),1.4)
	_add_light(view,Vector3(-25,148,0),hue,1.45)
	var model := load(path).instantiate() as Node3D
	model.rotation.y = PI+turn
	view.add_child(model)
	var animator := model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if animator:
		animator.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		animator.play("Idle")
	return view

func _add_light(parent: Node, rotation: Vector3, color: Color, energy: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = rotation
	lamp.light_color = color
	lamp.light_energy = energy
	parent.add_child(lamp)
