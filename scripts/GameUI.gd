extends CanvasLayer

var chosen_class = ""
var max_mana = 0
var mana = 0
var mana_regen = 0.1
var mana_regen_timer = 0.0

func _ready():
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true

	# Create dark background
	var bg = ColorRect.new()
	bg.color = Color("101523f5")
	bg.size = Vector2(1280, 720)
	bg.position = Vector2.ZERO
	add_child(bg)

	# Create centered gold title
	var title = Label.new()
	title.text = "RAKE"
	title.add_theme_color_override("font_color", Color(1, 0.8, 0))
	title.add_theme_font_size_override("font_size", 64)
	title.position = Vector2(0, 164)
	title.size.x = 1280
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)

	# Create class selection buttons
	var button_size = Vector2(200, 50)
	var button_spacing = 30
	var start_x = (1280 - (5 * button_size.x + 4 * button_spacing)) / 2
	var start_y = 300

	var classes = ["Mage", "Necromancer", "Rogue", "Warrior", "Druid"]
	var mana_values = [100, 80, 60, 120, 90]
	var regen_values = [0.2, 0.15, 0.1, 0.12, 0.18]

	for i in range(classes.size()):
		var button = Button.new()
		button.text = classes[i] + "\n%d MP" % mana_values[i]
		button.size = button_size
		button.position = Vector2(start_x + i * (button_size.x + button_spacing), start_y)
		button.pressed.connect(choose.bind(classes[i], mana_values[i], regen_values[i]))
		add_child(button)

	# Create HUD (initially hidden)
	create_hud()

func choose(choice, class_mana, class_regen):
	chosen_class = choice
	max_mana = class_mana
	mana = max_mana
	mana_regen = class_regen

	# Remove menu elements
	for child in get_children():
		if child is Button or child is Label or child is ColorRect:
			child.queue_free()

	# Show HUD
	var hud = get_node_or_null("HUD")
	if hud:
		hud.visible = true

	get_tree().paused = false
	get_parent().player.strike.connect(_on_strike)
	get_parent().player.equip_class(choice)
	var panels = load("res://scripts/Panels.gd").new()
	add_child(panels)
	
	# Load class-specific script after Panels
	if choice == "Mage":
		var mage = load("res://scripts/Mage.gd").new()
		$HUD.hide()
		mage.name = "Mage"
		mage.panels = panels
		add_child(mage)
	elif choice in ["Necromancer","Rogue"]:
		$HUD.hide()
		var controller = load("res://scripts/%s.gd" % choice).new()
		controller.name = choice
		controller.ui = self
		controller.panels = panels
		get_parent().add_child(controller)

func _on_strike():
	mana = maxf(0, mana - 10)

func create_hud():
	var hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 11
	hud.visible = false
	add_child(hud)

	# Create life panel
	var life_panel = create_panel(Color(0.8, 0.2, 0.2), "Life", 100)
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
		value_label.text = str(get_parent().life / 5)
	elif label_text == "Mana":
		value_label.text = str(mana) + "/" + str(max_mana)

	return panel

func _process(delta):
	if get_tree().paused:
		return

	mana = minf(max_mana, mana + mana_regen * 30 * delta)
	$HUD/ManaPanel/ValueLabel.text = "%d/%d" % [int(mana), max_mana]
	$HUD/LifePanel/ValueLabel.text = "%d/5" % get_parent().life
	$HUD/XPBar.value = get_parent().cleared
