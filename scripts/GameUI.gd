extends CanvasLayer

const RunSave = preload("res://scripts/RunSave.gd")
const Minimap = preload("res://scripts/Minimap.gd")
var minimap: Minimap
var menu: Control
var panels

const SETTINGS_PATH := "user://rake-controls.cfg"
var mouse_sensitivity := 100
var chosen_class = ""
var max_mana = 0
var mana = 0
var mana_regen = 0.1

func set_mouse_sensitivity(percent: int) -> Error:
	mouse_sensitivity = percent
	var settings := ConfigFile.new()
	settings.set_value("mouse","sensitivity",percent)
	return settings.save(SETTINGS_PATH)

func _ready():
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH)==OK:
		var percent = settings.get_value("mouse","sensitivity",100)
		if percent is int:
			mouse_sensitivity = clampi(percent,10,200)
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
	add_child(preload("res://scripts/MouseLook.gd").new())

func _process(delta):
	if get_tree().paused:
		return

	mana = minf(max_mana, mana + mana_regen * 30 * delta)
