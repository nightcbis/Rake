extends Button

const Style = preload("res://scripts/MenuStyle.gd")
const RunSave = preload("res://scripts/RunSave.gd")
const TINT := {"Mage":"85cfff","Necromancer":"74dfb4","Rogue":"ef8e7d","Warrior":"f1c47b","Druid":"bfdb80"}
const STANCE := {"Mage":0.22,"Necromancer":0.20,"Rogue":-0.18,"Warrior":-0.33,"Druid":-0.21}
var hue: Color
var model: Node3D
var viewport: SubViewport
var highlighted := false

func setup(hero: String, health: int, choose: Callable) -> void:
	text = hero
	name = hero+"Card"
	hue = Color(TINT[hero])
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Keep the button's name for keyboard navigation and accessibility.
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	Style.label(self,hero,Rect2(0,304,size.x,47),26,Style.IVORY,true)
	Style.ornament(self,Vector2(size.x/2,360),147,hue)
	var energy := "100 Rage" if hero=="Warrior" else "%d MP" % RunSave.CLASSES[hero][0]
	Style.label(self,"%d HP    ·    %s" % [health,energy],Rect2(0,371,size.x,33),15,Style.SILVER)
	mouse_entered.connect(_highlight)
	mouse_exited.connect(_highlight)
	focus_entered.connect(_highlight)
	focus_exited.connect(_highlight)
	pressed.connect(choose.bind(hero))

func _highlight() -> void:
	highlighted = is_hovered() or has_focus()
	queue_redraw()

func _draw() -> void:
	var edge := hue if highlighted else hue.darkened(0.52)
	draw_style_box(Style.box(Color("0b151ef7"),edge,8),Rect2(Vector2.ZERO,size))
	var center := Vector2(size.x/2,158)
	# Pools of coloured light behind the real character, and a projected floor seal.
	for i in 48:
		var r := 1.0-i/48.0
		draw_circle(center,103*r,Color(hue,0.011 if highlighted else 0.006))
	for radius in [87,94]:
		draw_arc(center,radius,PI,TAU,70,Color(hue,0.34),1,true)
		for side in [-1,1]:
			var p := center+Vector2(radius*side,0)
			draw_line(p,p+Vector2(0,100),Color(hue,0.25),1,true)
	for i in 19:
		var direction := Vector2.from_angle(PI+i*PI/18)
		draw_line(center+direction*95,center+direction*(102 if i%3==0 else 98),Color(hue,0.58),1,true)
	draw_set_transform(Vector2(size.x/2,265),0,Vector2(1,0.24))
	draw_circle(Vector2.ZERO,87,Color(hue,0.07))
	draw_circle(Vector2.ZERO,86,Color(hue,0.55),false,1.8,true)
	draw_circle(Vector2.ZERO,79,Color(hue,0.42),false,1.5,true)
	draw_circle(Vector2.ZERO,56,Color("0711188f"))
	draw_set_transform(Vector2.ZERO)
	if highlighted:
		draw_style_box(Style.box(Color.TRANSPARENT,Color(hue,0.45),5),Rect2(5,5,size.x-10,size.y-10))

func reveal(index: int) -> void:
	if viewport:
		viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		return
	viewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x)-4,292)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	var display := TextureRect.new()
	display.texture = viewport.get_texture()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.place(self,display,Rect2(2,10,size.x-4,292))
	var eye := Camera3D.new()
	viewport.add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 3.17 if text=="Druid" else (3.03 if text in ["Necromancer","Warrior"] else 2.94)
	eye.position = Vector3(0,2.1,6)
	eye.look_at(Vector3(0,eye.size*0.38,0))
	eye.environment = Environment.new()
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color("c2d4eb")
	eye.environment.ambient_light_energy = 0.66
	_light(Vector3(-38,-33,0),Color("fff0d9"),1.38)
	_light(Vector3(-25,148,0),hue,1.78)
	model = load("res://assets/models/"+text.to_lower()+"-game.glb").instantiate()
	viewport.add_child(model)
	model.rotation.y = PI+STANCE[text]
	var clip: AnimationPlayer = model.find_child("AnimationPlayer",true,false)
	clip.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	clip.play("Idle")
	clip.seek(index*0.68,true)

func _light(angle: Vector3, tint: Color, strength: float) -> void:
	var lamp := DirectionalLight3D.new()
	viewport.add_child(lamp)
	lamp.rotation_degrees = angle
	lamp.light_color = tint
	lamp.light_energy = strength

func _process(delta: float) -> void:
	if model and is_visible_in_tree():
		model.rotation.y = lerp_angle(model.rotation.y,PI+(0.0 if highlighted else STANCE[text]),minf(1,delta*6))
