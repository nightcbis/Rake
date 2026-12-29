extends SubViewportContainer
const FX = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")
const MODEL = preload("res://assets/models/mage-game.glb")
var stage: SubViewport
var caster: Node3D
var clip: AnimationPlayer
var spell: String
var wait := 0.0

func show_cast(which: String, mage) -> void:
	spell = which
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	stretch = true
	stage = SubViewport.new()
	stage.own_world_3d = true
	stage.transparent_bg = false
	stage.msaa_3d = Viewport.MSAA_2X
	stage.size = Vector2i(size)
	add_child(stage)
	var camera := Camera3D.new()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# The first draw allocates the viewport texture. Reveal it after it has a frame.
	modulate.a = 0.0
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_show_frame,CONNECT_ONE_SHOT)
	stage.add_child(camera)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("09141d")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("849db1")
	environment.ambient_light_energy = 0.4
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.42
	camera.environment = environment
	var floor_tile := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(32,32)
	floor_tile.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/PreviewFloor.gdshader")
	material.set_shader_parameter("grain",mage.arena.get_node("Court").surface.get_shader_parameter("grain"))
	floor_tile.material_override = material
	stage.add_child(floor_tile)
	camera.position = Vector3(0,8,10)
	camera.look_at(Vector3(0,1.48 if spell=="Tempest" else 1.14,0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	var self_cast: bool = Catalog.SPELLS[spell].range == 0
	camera.size = 7.6 if self_cast else 12.9
	var key := DirectionalLight3D.new()
	stage.add_child(key)
	key.rotation_degrees = Vector3(-50,30,0)
	key.light_energy = 1.1
	key.shadow_enabled = true
	caster = MODEL.instantiate()
	stage.add_child(caster)
	clip = caster.find_child("AnimationPlayer",true,false)
	clip.add_animation_library("Magic",mage.hero.animator.get_animation_library("Magic"))
	caster.rotation.y = -1.25
	caster.position = Vector3.ZERO if self_cast else Vector3(-4.3,0,1.1)
	_replay()

func _show_frame() -> void:
	modulate.a = 1.0

func _replay() -> void:
	var fx := FX.new()
	stage.add_child(fx)
	var dest := Vector3(2.31,0,-0.86)
	if spell=="Tidal Wave":
		dest = Vector3(4.35,0,-1.25)
	elif Catalog.SPELLS[spell].range == 0:
		dest = Vector3.ZERO
	fx.play(spell,caster,dest)
	var data: Dictionary = Catalog.SPELLS[spell]
	var gesture := "Magic/"+spell
	clip.play(gesture,0.06,clip.get_animation(gesture).length/data.speed)
	clip.seek(0,true)
	wait = fx.lifetime+0.38

func _process(delta: float) -> void:
	wait -= delta
	if wait<=0:
		_replay()
