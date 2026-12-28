extends CanvasLayer

const RunSave = preload("res://scripts/RunSave.gd")
const Minimap = preload("res://scripts/Minimap.gd")
var minimap: Minimap
var menu: Control
var panels

var chosen_class = ""
var max_mana = 0
var mana = 0
var mana_regen = 0.1
var mana_regen_timer = 0.0

func _ready():
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	create_hud()
	var arena = get_parent()
	if not arena.resume.is_empty():
		choose(arena.resume.hero)
		RunSave.restore(self,arena.resume)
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

	# Show HUD
	var hud = get_node_or_null("HUD")
	if hud:
		hud.visible = true

	get_tree().paused = false
	get_parent().player.strike.connect(_on_strike)
	get_parent().player.equip_class(choice)
	panels = load("res://scripts/Panels.gd").new()
	add_child(panels)
	
	# Load class-specific script after Panels
	if choice == "Mage":
		var mage = load("res://scripts/Mage.gd").new()
		$HUD.hide()
		mage.name = "Mage"
		mage.panels = panels
		add_child(mage)
	elif choice in ["Necromancer","Rogue","Warrior"]:
		$HUD.hide()
		var controller = load("res://scripts/%s.gd" % choice).new()
		controller.name = choice
		controller.ui = self
		controller.panels = panels
		get_parent().add_child(controller)

	minimap = Minimap.new()
	add_child(minimap)

func _on_strike():
	mana = maxf(0, mana - 10)

func create_hud():
	var hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 11
	hud.visible = false
	add_child(hud)

	# Create life panel
	var life_panel = create_panel(Color(0.8, 0.2, 0.2), "Life", get_parent().MAX_LIFE)
	life_panel.position = Vector2(438, 630)
	life_panel.name = "LifePanel"
	hud.add_child(life_panel)

	# Create mana panel
	var mana_panel = create_panel(Color(0.2, 0.2, 0.8), "Mana", max_mana)
	mana_panel.position = Vector2(766, 630)
	mana_panel.name = "ManaPanel"
	hud.add_child(mana_panel)

	# Create inventory slots
	for i in range(4):
		var slot = Button.new()
		slot.disabled = true
		slot.text = str(i + 1)
		slot.position = Vector2(525 + i * 60, 632)
		slot.size = Vector2(50, 50)
		hud.add_child(slot)

	# Create XP bar
	var xp_bar = ProgressBar.new()
	xp_bar.size = Vector2(230, 12)
	xp_bar.name = "XPBar"
	xp_bar.show_percentage = false
	xp_bar.tooltip_text = "XP from guardian seals"
	xp_bar.position = Vector2(525, 688)
	xp_bar.max_value = 5
	xp_bar.value = 0
	hud.add_child(xp_bar)

func create_panel(color, label_text, max_value):
	var panel = Panel.new()
	panel.size = Vector2(76, 76)

	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 38
	style.corner_radius_top_right = 38
	style.corner_radius_bottom_right = 38
	style.corner_radius_bottom_left = 38
	style.set_border_width_all(2)
	style.border_color = Color("d9b677")
	panel.add_theme_stylebox_override("panel", style)

	var label = Label.new()
	label.text = label_text
	label.position = Vector2(0, 13)
	label.size = Vector2(76, 22)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)

	var value_label = Label.new()
	value_label.position = Vector2(0, 36)
	value_label.size = Vector2(76, 22)
	value_label.name = "ValueLabel"
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 14)
	panel.add_child(value_label)

	if label_text == "Life":
		value_label.text = "%d/%d" % [get_parent().life,max_value]
	elif label_text == "Mana":
		value_label.text = str(mana) + "/" + str(max_mana)

	return panel

func _process(delta):
	if get_tree().paused:
		return

	mana = minf(max_mana, mana + mana_regen * 30 * delta)
	$HUD/ManaPanel/ValueLabel.text = "%d/%d" % [int(mana), max_mana]
	$HUD/LifePanel/ValueLabel.text = "%d/%d" % [get_parent().life,get_parent().MAX_LIFE]
	$HUD/XPBar.value = get_parent().cleared
