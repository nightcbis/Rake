extends CanvasLayer

const RunSave = preload("res://scripts/RunSave.gd")
const Minimap = preload("res://scripts/Minimap.gd")
var minimap: Minimap
var menu: Control
var panels

const MouseLook = preload("res://scripts/MouseLook.gd")
var overhead := true
var overhead_distance := 29.0
var camera_distance := 4.72
const SETTINGS_PATH := "user://rake-controls.cfg"
var mouse_sensitivity := 100
var show_crosshair := true
var crosshair_size := 100
var chosen_class = ""
var character_slot := 1
var max_mana = 0
var mana = 0
var mana_regen = 0.1
var reserve_elapsed := 0.0
var regen_elapsed := 0.0

func save_controls() -> Error:
	var settings := ConfigFile.new()
	settings.set_value("mouse","sensitivity",mouse_sensitivity)
	settings.set_value("camera","overhead",overhead)
	settings.set_value("camera","overhead_distance",overhead_distance)
	settings.set_value("camera","distance",camera_distance)
	settings.set_value("crosshair","visible",show_crosshair)
	settings.set_value("crosshair","size",crosshair_size)
	return settings.save(SETTINGS_PATH)

func _ready():
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH)==OK:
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
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	get_parent().player.equip_class(choice)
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

	minimap = Minimap.new()
	add_child(minimap)
	add_child(MouseLook.new())

func _process(delta):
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
