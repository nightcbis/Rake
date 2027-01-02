extends CanvasLayer

signal bindings_changed

const Bindings = preload("res://scripts/Bindings.gd")
const RunSave = preload("res://scripts/RunSave.gd")
const Minimap = preload("res://scripts/Minimap.gd")
const TownPortal = preload("res://scripts/TownPortal.gd")
var minimap: Minimap
var town_portal: TownPortal
var menu: Control
var panels

const MouseLook = preload("res://scripts/MouseLook.gd")
var overhead := true
var overhead_distance := 29.0
var camera_distance := 4.72
static var settings_path := "user://rake-controls.cfg"
var mouse_sensitivity := 100
var show_crosshair := true
var crosshair_size := 100
var graphics_ssao := true
var graphics_glow := true
var graphics_shadows := true
var graphics_fog := true
var graphics_scale := 100
var hud_scale := 90
var frame_cap := 60
var manual_frame_cap := 60
var graphics_vsync := true
var show_fps := true
const AUTOSAVE_DELAY := 0.45
const AUTOSAVE_INTERVAL := 3.0
var autosave_pending := false
var autosave_delay := 0.0
var autosave_elapsed := 0.0
var chosen_class = ""
var character_slot := 1
var max_mana = 0
var mana = 0
var mana_regen = 0.1
var reserve_elapsed := 0.0
var regen_elapsed := 0.0

func save_controls(draft: Dictionary = {}, reset_camera := false) -> Error:
	var settings := ConfigFile.new()
	settings.set_value("mouse","sensitivity",mouse_sensitivity)
	if not reset_camera:
		settings.set_value("camera","overhead",overhead)
		settings.set_value("camera","overhead_distance",overhead_distance)
		settings.set_value("camera","distance",camera_distance)
		settings.set_value("crosshair","visible",show_crosshair)
		settings.set_value("crosshair","size",crosshair_size)
	settings.set_value("graphics","ssao",graphics_ssao)
	settings.set_value("graphics","glow",graphics_glow)
	settings.set_value("graphics","shadows",graphics_shadows)
	settings.set_value("graphics","fog",graphics_fog)
	settings.set_value("graphics","scale",graphics_scale)
	settings.set_value("graphics","hud_scale",hud_scale)
	settings.set_value("graphics","frame_cap",frame_cap)
	settings.set_value("graphics","manual_frame_cap",manual_frame_cap)
	settings.set_value("graphics","vsync",graphics_vsync)
	settings.set_value("graphics","show_fps",show_fps)
	Bindings.store(settings,Bindings.current() if draft.is_empty() else draft)
	var temp := settings_path+".tmp"
	var result := settings.save(temp)
	if result != OK:
		return result
	result = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(settings_path))
	if result == OK and not draft.is_empty():
		Bindings.apply(draft)
		bindings_changed.emit()
	return result

func reset_game() -> Error:
	return RunSave.reset_progress(_restart_after_reset)

func _restart_after_reset() -> Error:
	var result := save_controls({},true)
	if result!=OK:
		return result
	# Reload directly, bypassing the pause menu's save-on-leave path.
	var tree := get_tree()
	for key in ["rake_resume","rake_destination"]:
		if tree.has_meta(key):
			tree.remove_meta(key)
	result = tree.reload_current_scene()
	if result==OK:
		chosen_class = ""
		autosave_pending = false
	else:
		save_controls()
	return result

func apply_graphics() -> void:
	var arena := get_parent()
	var environment := arena.get_node("WorldEnvironment").environment as Environment
	if environment:
		if RenderingServer.get_current_rendering_method() != "mobile":
			environment.ssao_enabled = graphics_ssao
		environment.glow_enabled = graphics_glow
		environment.fog_enabled = graphics_fog
	var moon := arena.get_node("Moon") as DirectionalLight3D
	moon.shadow_enabled = graphics_shadows
	# Keep shadows visible across the full overhead zoom range. This distance is
	# independent of 3D render scale so lowering resolution does not remove them.
	moon.directional_shadow_max_distance = 96.0
	get_viewport().scaling_3d_scale = graphics_scale / 100.0
	Engine.max_fps = manual_frame_cap if frame_cap == -1 else frame_cap
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if graphics_vsync else DisplayServer.VSYNC_DISABLED)
	apply_hud_scale()

func apply_hud_scale() -> void:
	var arena := get_parent()
	if not is_instance_valid(arena):
		return
	var active = arena.active_controller()
	if active == null or not is_instance_valid(active.hud):
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if active.hud.has_method("set_edge_scale"):
		active.hud.set_edge_scale(hud_scale,viewport_size)

func request_autosave() -> void:
	if chosen_class.is_empty():
		return
	autosave_pending = true
	autosave_delay = AUTOSAVE_DELAY

func autosave_now() -> Error:
	if chosen_class.is_empty():
		return ERR_UNAVAILABLE
	autosave_pending = false
	autosave_delay = 0.0
	autosave_elapsed = 0.0
	return RunSave.write_run(self)

func _flush_autosave() -> void:
	if chosen_class.is_empty():
		return
	autosave_pending = false
	autosave_delay = 0.0
	autosave_elapsed = 0.0
	RunSave.write_run(self)

func _ready():
	var settings := ConfigFile.new()
	if settings.load(settings_path)==OK:
		var mode = settings.get_value("camera","overhead",true)
		if mode is bool:
			overhead = mode
		var height = settings.get_value("camera","overhead_distance",overhead_distance)
		if (height is float or height is int) and is_finite(height):
			overhead_distance = clampf(height,MouseLook.NEAR_OVERHEAD,MouseLook.FAR_OVERHEAD)
		var zoom = settings.get_value("camera","distance",camera_distance)
		if (zoom is float or zoom is int) and is_finite(zoom):
			camera_distance = clampf(zoom,MouseLook.MIN_DISTANCE,MouseLook.MAX_DISTANCE)
		var percent = settings.get_value("mouse","sensitivity",100)
		if percent is int:
			mouse_sensitivity = clampi(percent,10,200)
		var shown = settings.get_value("crosshair","visible",true)
		if shown is bool:
			show_crosshair = shown
		var size_percent = settings.get_value("crosshair","size",100)
		if size_percent is int:
			crosshair_size = clampi(size_percent,50,200)
		graphics_ssao = settings.get_value("graphics","ssao",true)
		graphics_glow = settings.get_value("graphics","glow",true)
		graphics_shadows = settings.get_value("graphics","shadows",true)
		graphics_fog = settings.get_value("graphics","fog",true)
		graphics_scale = clampi(settings.get_value("graphics","scale",100),70,100)
		hud_scale = clampi(settings.get_value("graphics","hud_scale",90),50,150)
		frame_cap = settings.get_value("graphics","frame_cap",60)
		manual_frame_cap = clampi(settings.get_value("graphics","manual_frame_cap",60),30,240)
		graphics_vsync = settings.get_value("graphics","vsync",true)
		show_fps = settings.get_value("graphics","show_fps",true)
	Bindings.restore(settings)
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_graphics()
	get_tree().paused = true

	var arena = get_parent()
	if not arena.resume.is_empty():
		choose(arena.resume.hero)
		RunSave.restore(self,arena.resume)
	elif not arena.destination.is_empty():
		choose(arena.destination.hero)
		if arena.destination.has("carry"):
			RunSave.restore_hero(self,arena.destination.carry,true)
	else:
		menu = load("res://scripts/MainMenu.gd").new()
		add_child(menu)

func choose(choice: String) -> void:
	if not chosen_class.is_empty() or not RunSave.CLASSES.has(choice):
		return
	chosen_class = choice
	if get_parent().resume.is_empty() and not get_parent().destination.has("carry"):
		character_slot = RunSave.next_slot(choice)
	get_parent().player.passives.restore(choice,1,[])
	max_mana = RunSave.CLASSES[choice][0]
	mana = max_mana
	mana_regen = RunSave.CLASSES[choice][1]
	if menu:
		menu.leave()
		menu.queue_free()

	get_tree().paused = false
	var player = get_parent().player
	player.equip_class(choice)
	if not player.skill_used.is_connected(_skill_used):
		player.skill_used.connect(_skill_used)
	if not player.bag.equipment_changed.is_connected(_equipment_changed):
		player.bag.equipment_changed.connect(_equipment_changed)
	panels = load("res://scripts/Panels.gd").new()
	add_child(panels)
	
	# Load class-specific script after Panels
	if choice == "Mage":
		var mage = load("res://scripts/Mage.gd").new()
		mage.name = "Mage"
		mage.panels = panels
		add_child(mage)
	else:
		var controller = load("res://scripts/%s.gd" % choice).new()
		controller.name = choice
		controller.ui = self
		controller.panels = panels
		get_parent().add_child(controller)

	town_portal = TownPortal.new(self)
	get_parent().add_child(town_portal)
	minimap = Minimap.new()
	add_child(minimap)
	add_child(MouseLook.new())
	apply_graphics()
	if get_parent().resume.is_empty() and get_parent().destination.is_empty():
		# A new character is usable immediately, so persist the character before
		# returning control to the player.
		autosave_now()
	else:
		request_autosave()

func _skill_used() -> void:
	request_autosave()

func _equipment_changed() -> void:
	request_autosave()

func _process(delta):
	if not chosen_class.is_empty():
		autosave_elapsed += delta
		if autosave_pending:
			autosave_delay -= delta
			if autosave_delay<=0.0:
				_flush_autosave()
		elif autosave_elapsed>=AUTOSAVE_INTERVAL:
			_flush_autosave()
	if get_tree().paused:
		return

	if not chosen_class:
		return
	var arena = get_parent()
	var perks = arena.player.passives
	if perks.count("regen") and arena.life<arena.max_life:
		regen_elapsed += delta
		if regen_elapsed>=1.0:
			regen_elapsed -= 1.0
			arena.restore_life(0.25*perks.count("regen"))
	else:
		regen_elapsed = 0.0
	if perks.count("reserve"):
		reserve_elapsed += delta
		if reserve_elapsed>=1.0:
			reserve_elapsed -= 1.0
			if (arena.warrior and arena.warrior.rage*2<arena.warrior.MAX_RAGE) or (not arena.warrior and mana*2<max_mana):
				recover_resource(perks.count("reserve"))
	if not perks.count("blood"):
		mana = minf(max_mana,mana+mana_regen*30*delta*perks.rate("flow",0.1))

func recover_resource(amount: int) -> void:
	var warrior = get_parent().warrior
	if warrior:
		warrior.gain_rage(amount)
	elif not blood_magic():
		mana = minf(max_mana,mana+amount)

func blood_magic() -> bool:
	return get_parent().player.passives.count("blood")>0

func cost_label(cost: int) -> String:
	return "%d %s" % [cost,"HP" if blood_magic() else "MP"]

func can_pay(cost: int) -> bool:
	return get_parent().life>cost if blood_magic() else mana>=cost

func pay(cost: int) -> void:
	if blood_magic():
		get_parent().life -= cost
	else:
		mana -= cost
