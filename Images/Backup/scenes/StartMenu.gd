extends Node3D

func _ready() -> void:
	# Create a simple start menu UI
	var canvas = CanvasLayer.new()
	add_child(canvas)
	
	# Create background
	var background = ColorRect.new()
	background.size = Vector2(1280, 720)
	background.color = Color(0.1, 0.1, 0.1, 0.9)
	canvas.add_child(background)
	
	# Create title
	var title_label = Label.new()
	title_label.text = "RAKE: ASH COURT"
	title_label.position = Vector2(640, 150)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 48)
	title_label.add_theme_color_override("font_color", Color.WHITE)
	canvas.add_child(title_label)
	
	# Create class selection buttons
	var classes = [
		{"name": "Warrior", "desc": "Heavy armor, high health"},
		{"name": "Mage", "desc": "High damage magic spells"},
		{"name": "Archer", "desc": "Ranged combat specialist"},
		{"name": "Rogue", "desc": "Stealth and critical strikes"}
	]
	
	var button_y = 250
	for i in range(classes.size()):
		var class_button = Button.new()
		class_button.text = classes[i].name
		class_button.position = Vector2(540, button_y)
		class_button.size = Vector2(200, 50)
		class_button.add_theme_font_size_override("font_size", 24)
		
		# Connect to a function that starts the game with selected class
		class_button.pressed.connect(func():
			_start_game_with_class(classes[i].name)
		)
		
		canvas.add_child(class_button)
		button_y += 80

func _start_game_with_class(_selected_class: String) -> void:
	# Store the selected class in a global variable or scene
	# For now, just reload the main scene
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
