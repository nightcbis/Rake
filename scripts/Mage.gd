extends CanvasLayer

const SpellEffects = preload("res://scripts/SpellEffects.gd")

@onready var ui = get_parent()
@onready var arena = ui.get_parent()

var spellbook_panel
var prepared_spell = ""
var is_open = false
var element_chain: Array[String] = []
var chain_label: Label
var hud_buttons: Array[Button] = []
var element_colors = [Color("#ff593d"), Color("#c99a5b"), Color("#42b9ff"), Color("#b889ff")]

var combination_spells = {
	"FIRE": "Fire Blast",
	"EARTH": "Earth Shield",
	"WATER": "Water Stream",
	"WIND": "Wind Gust",
	"EARTH+FIRE": "Fireball",
	"FIRE+EARTH": "Stone Wall",
	"FIRE+FIRE": "Fireball",
	"EARTH+EARTH": "Stone Wall",
	"WATER+WATER": "Water Stream",
	"WIND+WIND": "Wind Gust",
	"WATER+WIND": "Wind Gust"
}

# Spell data with element information
var spell_data = {
	"Fire Blast": {"damage": 15, "radius": 2.5, "mana": 15, "effect": "Damage", "element": "FIRE"},
	"Earth Shield": {"damage": 0, "radius": 3.0, "mana": 10, "effect": "Healing", "element": "EARTH"},
	"Water Stream": {"damage": 8, "radius": 2.0, "mana": 8, "effect": "Damage", "element": "WATER"},
	"Wind Gust": {"damage": 5, "radius": 1.5, "mana": 5, "effect": "Stun", "element": "WIND"}
	,"Fireball": {"damage": 25, "radius": 3.2, "mana": 20, "effect": "Damage", "element": "FIRE"}
	,"Stone Wall": {"damage": 0, "radius": 3.5, "mana": 15, "effect": "Protection", "element": "EARTH"}
}

func _ready():
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	# Create spellbook panel
	spellbook_panel = create_spellbook_panel()
	spellbook_panel.visible = false
	add_child(spellbook_panel)
	
	# Create HUD with spell buttons
	var hud_container = HBoxContainer.new()
	hud_container.position = Vector2(50, 600)
	hud_container.size = Vector2(400, 50)
	
	for i in range(4):
		var button = Button.new()
		button.name = "SpellButton" + str(i+1)
		button.text = ["Q  FIRE", "E  EARTH", "R  WATER", "T  WIND"][i]
		button.size = Vector2(80, 40)
		button.position = Vector2(i * 90, 0)
		button.disabled = false  # Make buttons enabled
		button.pressed.connect(add_element.bind(["FIRE", "EARTH", "WATER", "WIND"][i]))
		hud_container.add_child(button)
		hud_buttons.append(button)
		button.add_theme_color_override("font_color", element_colors[i])
	
	add_child(hud_container)
	chain_label = Label.new()
	chain_label.position = Vector2(50, 655)
	chain_label.text = "ELEMENT CHAIN: —"
	chain_label.add_theme_font_size_override("font_size", 18)
	add_child(chain_label)

func add_element(element: String) -> void:
	element_chain.append(element)
	if element_chain.size() > 2:
		element_chain.pop_front()
	var key = "+".join(element_chain)
	if combination_spells.has(key):
		prepare_spell(combination_spells[key])
	if chain_label:
		chain_label.text = "ELEMENT CHAIN: " + key + ("  →  " + prepared_spell if prepared_spell != "" else "")
	for i in range(hud_buttons.size()):
		var active = ["FIRE", "EARTH", "WATER", "WIND"][i] == element
		hud_buttons[i].modulate = Color.WHITE if active else Color(0.55, 0.55, 0.55)
		hud_buttons[i].text = ("▶ " if active else "") + ["Q  FIRE", "E  EARTH", "R  WATER", "T  WIND"][i]

func create_spellbook_panel():
	var panel = Control.new()
	panel.size = Vector2(600, 500)
	panel.position = Vector2(340, 110)
	panel.name = "SpellbookPanel"
	
	# Background
	var bg = ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.1, 0.95)
	bg.size = panel.size
	bg.position = Vector2(0, 0)
	panel.add_child(bg)
	
	# Heading
	var heading = Label.new()
	heading.text = "Spellbook"
	heading.position = Vector2(20, 10)
	heading.size = Vector2(560, 30)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	panel.add_child(heading)
	
	# Close button
	var close_btn = Button.new()
	close_btn.text = "X"
	close_btn.position = Vector2(560, 10)
	close_btn.size = Vector2(30, 30)
	close_btn.pressed.connect(close_spellbook.bind())
	panel.add_child(close_btn)
	
	# Spell list
	var spell_list = VBoxContainer.new()
	spell_list.position = Vector2(20, 50)
	spell_list.size = Vector2(560, 430)
	panel.add_child(spell_list)
	
	# Add spells to spellbook
	var spells = [
		{"name": "Fire Blast", "damage": 15, "radius": 2.5, "mana": 15, "effect": "Damage"},
		{"name": "Earth Shield", "damage": 0, "radius": 3.0, "mana": 10, "effect": "Healing"},
		{"name": "Water Stream", "damage": 8, "radius": 2.0, "mana": 8, "effect": "Damage"},
		{"name": "Wind Gust", "damage": 5, "radius": 1.5, "mana": 5, "effect": "Stun"}
	]
	
	for i in range(spells.size()):
		var spell_container = HBoxContainer.new()
		spell_container.size = Vector2(560, 40)
		
		var name_label = Label.new()
		name_label.text = spells[i]["name"]
		name_label.size = Vector2(150, 30)
		name_label.position = Vector2(0, 5)
		spell_container.add_child(name_label)
		
		var effect_label = Label.new()
		effect_label.text = spells[i]["effect"] + " (" + str(spells[i]["damage"]) + ")"
		effect_label.size = Vector2(100, 30)
		effect_label.position = Vector2(160, 5)
		spell_container.add_child(effect_label)
		
		var mana_label = Label.new()
		mana_label.text = "Mana: " + str(spells[i]["mana"])
		mana_label.size = Vector2(80, 30)
		mana_label.position = Vector2(270, 5)
		spell_container.add_child(mana_label)
		
		var radius_label = Label.new()
		radius_label.text = "Radius: " + str(spells[i]["radius"])
		radius_label.size = Vector2(80, 30)
		radius_label.position = Vector2(360, 5)
		spell_container.add_child(radius_label)
		
		spell_list.add_child(spell_container)
	
	return panel

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_X, KEY_ESCAPE:
				if arena.get_tree().paused:
					return
				toggle_spellbook()
				get_viewport().set_input_as_handled()
			KEY_Q:
				add_element("FIRE")
				get_viewport().set_input_as_handled()
			KEY_E:
				add_element("EARTH")
				get_viewport().set_input_as_handled()
			KEY_R:
				add_element("WATER")
				get_viewport().set_input_as_handled()
			KEY_T:
				add_element("WIND")
				get_viewport().set_input_as_handled()

func toggle_spellbook():
	is_open = !is_open
	spellbook_panel.visible = is_open

func close_spellbook():
	spellbook_panel.visible = false
	is_open = false

func _input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not is_open and prepared_spell != "":
			var camera = get_viewport().get_camera_3d()
			if camera:
				var plane = Plane(Vector3(0, 1, 0), 0)
				var target = plane.intersects_ray(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
				if target != null:
					cast_spell(prepared_spell, target)
					prepared_spell = ""
					element_chain.clear()
					chain_label.text = "ELEMENT CHAIN: —"
					for button in hud_buttons:
						button.modulate = Color.WHITE
				return
		if not is_open:
			return
			
		# Check if click is on spell button or outside panel
		var mouse_pos = get_viewport().get_mouse_position()
		var rect = Rect2(spellbook_panel.position, spellbook_panel.size)
		
		if not rect.has_point(mouse_pos):
			# Clicked outside panel - close spellbook
			close_spellbook()
			
			# Handle spell casting with ray intersection
			var camera = get_viewport().get_camera_3d()
			if camera != null:
				var ray_origin = camera.project_ray_origin(event.position)
				var ray_normal = camera.project_ray_normal(event.position)
				
				var plane = Plane(Vector3(0, 1, 0), 0)
				var intersection = plane.intersects_ray(ray_origin, ray_normal)
				
				if intersection != null and prepared_spell != "":
					cast_spell(prepared_spell, intersection)
					prepared_spell = ""

func cast_spell(spell_name, target_pos):
	# Spell data
	if not spell_data.has(spell_name):
		return
	
	var data = spell_data[spell_name]
	
	# Check if player has enough mana
	if ui.mana < data["mana"]:
		return
	
	# Deduct mana
	ui.mana -= data["mana"]
	
	match spell_name:
		"Earth Shield", "Stone Wall":
			arena.player.play_cast(&"Guard", 0.95)
		"Water Stream", "Wind Gust":
			arena.player.play_cast(&"Channel", 0.85)
		"Fireball", "Fire Blast":
			arena.player.play_cast(&"Strike", 0.52)
	var effect := SpellEffects.new()
	arena.add_child(effect)
	effect.play(spell_name, arena.player, target_pos)

	# Apply spell effects
	match data["effect"]:
		"Damage":
			if arena.guarding:
				arena.hit_guardian(data["damage"])
		"Healing":
			arena.life = min(5, arena.life + 2) # Healing spell restores 2 HP
			arena._refresh()
		"Stun":
			# Apply stun effect to enemy (not implemented in this basic version)
			pass
		"Protection":
			# Protection effect (not implemented in this basic version)
			pass

func prepare_spell(spell_name):
	prepared_spell = spell_name

func _process(delta):
	if not is_open and not arena.get_tree().paused:
		# Update HUD buttons with keyboard shortcuts
		var hud_container = get_node_or_null("HBoxContainer")
		if hud_container != null:
			for i in range(4):
				var button = hud_container.get_node_or_null("SpellButton" + str(i+1))
				if button != null:
					button.text = ["Q", "E", "R", "T"][i]  # Keyboard shortcuts
					button.set("custom_styles/normal/bg_color", Color(0.2, 0.2, 0.2))
					button.set("custom_styles/normal/font_color", Color(1, 1, 1))
