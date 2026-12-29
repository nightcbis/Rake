extends SubViewport

const TINT := {"Mage":"85cfff","Necromancer":"74dfb4","Rogue":"ef8e7d","Warrior":"f1c47b","Druid":"bfdb80"}
const STANCE := {"Mage":0.22,"Necromancer":0.20,"Rogue":-0.18,"Warrior":-0.33,"Druid":-0.21}
var model: Node3D

func setup(hero: String, dimensions: Vector2i, index := 0, form := "") -> void:
	size = dimensions
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var hue := Color(TINT[hero])
	var eye := Camera3D.new()
	add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 3.17 if hero=="Druid" else (3.03 if hero in ["Necromancer","Warrior"] else 2.94)
	eye.position = Vector3(0,2.1,6)
	eye.look_at(Vector3(0,eye.size*0.38,0))
	eye.environment = Environment.new()
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color("c2d4eb")
	eye.environment.ambient_light_energy = 0.66
	_light(Vector3(-38,-33,0),Color("fff0d9"),1.38)
	_light(Vector3(-25,148,0),hue,1.78)
	if form=="Lich":
		# The crown and staff float well above the humanoid camera framing.
		eye.size = 3.65
		eye.look_at(Vector3(0,1.66,0))
		var lich := preload("res://scripts/Undead.gd").new()
		add_child(lich)
		lich.build("Lich")
		model = lich
		model.rotation.y = PI+STANCE[hero]
		return
	if form=="Wolf":
		model = preload("res://scripts/WolfModel.gd").instantiate()
		eye.size = 2.45
		eye.look_at(Vector3(0,1.01,0))
	else:
		model = load("res://assets/models/"+hero.to_lower()+"-game.glb").instantiate()
	add_child(model)
	model.rotation.y = PI+(0.72 if form=="Wolf" else STANCE[hero])
	var clip: AnimationPlayer = model.find_child("AnimationPlayer",true,false)
	clip.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
	clip.play("Idle")
	clip.seek(index*0.68,true)

func _light(angle: Vector3, tint: Color, strength: float) -> void:
	var lamp := DirectionalLight3D.new()
	add_child(lamp)
	lamp.rotation_degrees = angle
	lamp.light_color = tint
	lamp.light_energy = strength
