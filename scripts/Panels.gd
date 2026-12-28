extends CanvasLayer

@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var player = arena.player

var inventory_panel: Control
var skill_tree_panel: Control
var is_open = false
const Flask = preload("res://scripts/Flask.gd")
const FLASK_ACTIONS := ["flask_1","flask_2"]
var flasks: Array[Flask] = []
var equipped := false
var learned := []
const Style = preload("res://scripts/MenuStyle.gd")
const RunSave = preload("res://scripts/RunSave.gd")
var world_map: Control
var pause_panel: Control
var save_button: Button
var save_status: Label

func _ready():
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	# One loadout per run. Both the bag and the hotkeys consume these charges.
	if ui.chosen_class=="Warrior":
		flasks = [Flask.new(Flask.Kind.HEALTH,0.25,5), Flask.new(Flask.Kind.RAGE,0.25,3)]
	else:
		flasks = [Flask.new(Flask.Kind.HEALTH,0.25,5), Flask.new(Flask.Kind.MANA,0.25,3)]

	# Create inventory panel
	inventory_panel = create_panel("Inventory", 560, 440, Vector2(360, 140))
	inventory_panel.visible = false
	add_child(inventory_panel)

	# Create skill tree panel
	skill_tree_panel = create_panel("Skill Tree", 560, 440, Vector2(360, 140))
	skill_tree_panel.visible = false
	add_child(skill_tree_panel)
	_build_pause()

func _build_pause() -> void:
	pause_panel = ColorRect.new()
	pause_panel.name = "PauseMenu"
	pause_panel.color = Color("030910a8")
	Style.place(self,pause_panel,Rect2(0,0,1280,720))
	pause_panel.hide()
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.place(pause_panel,frame,Rect2(422,142,436,436))
	Style.label(frame,"Paused",Rect2(0,24,436,60),37,Style.IVORY,true)
	Style.ornament(frame,Vector2(218,97),250)
	save_button = Style.button(frame,"Save Game",Rect2(50,129,336,56),_save_game,true)
	Style.button(frame,"Main Menu",Rect2(50,197,336,56),_main_menu)
	Style.button(frame,"Exit Game",Rect2(50,265,336,56),get_tree().quit)
	save_status = Style.label(frame,"",Rect2(8,332,420,39),15,Style.SILVER)
	Style.button(frame,"Esc   ·   Close",Rect2(137,379,162,36),_close_pause).add_theme_font_size_override("font_size",15)

func _close_pause() -> void:
	var active = arena.active_controller()
	if active:
		active.hud.close()
	else:
		close_all_panels()

func _save_game() -> void:
	if not pause_panel.visible or save_button.disabled:
		return
	var result := RunSave.write_run(ui)
	save_status.text = "Game saved" if result==OK else "Save failed. Your previous save is unchanged."
	save_status.add_theme_color_override("font_color",Color("8ce5b5") if result==OK else Color("ffaa96"))

func _main_menu() -> void:
	if get_tree().reload_current_scene()!=OK:
		save_status.text = "Unable to open the main menu."

func _close_map() -> void:
	world_map.hide()
	world_map.queue_free()
	world_map = null
	get_tree().paused = false

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if world_map:
			if event.is_action_pressed("world_map") or event.keycode==KEY_ESCAPE:
				_close_map()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("world_map") and not get_tree().paused and not arena.won and arena.life>0:
			world_map = preload("res://scripts/WorldMap.gd").new()
			get_tree().paused = true
			add_child(world_map)
			world_map.open(ui.minimap,_close_map)
			get_viewport().set_input_as_handled()
			return
	var active = arena.active_controller()
	if active:
		if event is InputEventKey and event.pressed and not event.echo:
			for i in FLASK_ACTIONS.size():
				if event.is_action_pressed(FLASK_ACTIONS[i]):
					use_flask(i)
					get_viewport().set_input_as_handled()
					return
			active.hud.handle_menu(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			if get_tree().paused:
				close_all_panels()
			else:
				toggle_pause_menu()
			get_viewport().set_input_as_handled()
			return
		if arena.won or arena.life <= 0 or pause_panel.visible:
			return
		match event.keycode:
			KEY_I:
				toggle_inventory()
			KEY_K:
				toggle_skill_tree()

func toggle_pause_menu():
	pause_panel.visible = not pause_panel.visible
	save_button.disabled = arena.life<=0 or arena.won
	save_status.add_theme_color_override("font_color",Style.SILVER)
	if save_button.disabled:
		save_status.text = "This run has ended"
	elif RunSave.saved_runs().has(ui.chosen_class):
		save_status.text = "Saving replaces your %s save" % ui.chosen_class
	else:
		save_status.text = "Save your %s before leaving" % ui.chosen_class
	get_tree().paused = pause_panel.visible
	inventory_panel.visible = false
	skill_tree_panel.visible = false

func toggle_inventory():
	is_open = not inventory_panel.visible
	get_tree().paused = is_open
	inventory_panel.visible = is_open
	skill_tree_panel.visible = false
	if is_open:
		update_inventory()


func toggle_skill_tree():
	is_open = not skill_tree_panel.visible
	get_tree().paused = is_open
	skill_tree_panel.visible = is_open
	inventory_panel.visible = false
	if is_open:
		update_skill_tree()


func close_all_panels():
	pause_panel.visible = false
	inventory_panel.visible = false
	skill_tree_panel.visible = false
	is_open = false
	get_tree().paused = false

func create_panel(title: String, width: int, height: int, position: Vector2) -> Control:
	var panel = Control.new()
	panel.size = Vector2(width, height)
	panel.position = position
	panel.name = title + "Panel"

	# Background
	var bg = ColorRect.new()
	bg.color = Color("101523fa")
	bg.size = panel.size
	bg.position = Vector2(0, 0)
	panel.add_child(bg)

	# Heading
	var heading = Label.new()
	heading.text = title
	heading.position = Vector2(20, 10)
	heading.size = Vector2(width - 40, 30)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size",24)
	heading.modulate = Color("ffd481")
	panel.add_child(heading)

	# Close button
	var close_btn = Button.new()
	close_btn.text = "X"
	close_btn.position = Vector2(width - 40, 10)
	close_btn.size = Vector2(30, 30)
	close_btn.connect("pressed",Callable(self,"close_all_panels"))
	panel.add_child(close_btn)

	return panel

func update_inventory():
	var container = VBoxContainer.new()
	container.name = "InventoryContainer"
	container.position = Vector2(20, 50)
	container.size = Vector2(520, 370)
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	container.add_theme_constant_override("separation", 18)

	# Clear existing children
	for child in inventory_panel.get_children():
		if child is Container:
			child.hide()
			child.queue_free()

	inventory_panel.add_child(container)

	for i in flasks.size():
		var flask := flasks[i]
		var button := Button.new()
		var key := "%d    " % (i+1) if arena.active_controller() else ""
		button.text = "%s%s    ×%d" % [key,flask.description(),flask.charges]
		button.custom_minimum_size = Vector2(200, 50)
		button.disabled = not flask.can_use(arena,ui)
		button.pressed.connect(use_flask.bind(i,true))
		container.add_child(button)

	# Boots
	var boots_btn = Button.new()
	boots_btn.text = "Boots (+1 speed)"
	boots_btn.custom_minimum_size = Vector2(200, 50)
	boots_btn.position = Vector2(10, 110)
	if equipped:
		boots_btn.text = "Boots equipped"
		boots_btn.disabled = true
	boots_btn.connect("pressed",Callable(self,"equip_boots"))
	container.add_child(boots_btn)

func use_flask(index: int, from_bag := false) -> void:
	if get_tree().paused and not (from_bag and inventory_panel.visible):
		return
	if not flasks[index].drink(arena,ui):
		return
	var active = arena.active_controller()
	if active:
		active.hud._refresh()
	if inventory_panel.visible:
		update_inventory()

func equip_boots():
	if not equipped:
		equipped = true
		player.speed += 1
		update_inventory()

func update_skill_tree():
	for child in skill_tree_panel.get_children():
		if child is Container and child.name != "Title": child.queue_free()
	var grid = GridContainer.new()
	grid.name = "ElementSkillTree"
	grid.columns = 2
	grid.position = Vector2(20, 55)
	grid.size = Vector2(520, 350)
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	skill_tree_panel.add_child(grid)
	var points = 1 + arena.total_seals() - learned.size()
	var header = Label.new()
	header.text = "ELEMENT SKILL TREE   •   Points: %d" % points
	header.position = Vector2(20, 15)
	header.size = Vector2(520, 30)
	skill_tree_panel.add_child(header)
	var nodes = ["FIRE I\nFireball", "FIRE II\nInferno", "EARTH I\nStone Wall", "EARTH II\nCataclysm", "WATER I\nStream", "WATER II\nTidal Wave", "WIND I\nGust", "WIND II\nTempest"]
	for i in range(nodes.size()):
		var b = Button.new()
		var name = nodes[i].split("\n")[0]
		b.text = nodes[i] + ("  ✓" if name in learned else "")
		b.custom_minimum_size = Vector2(250, 65)
		b.disabled = name in learned or points < 1 or (i % 2 == 1 and (name.split(" ")[0] + " I") not in learned)
		b.tooltip_text = "Unlocks the next spell in the %s branch" % name.split(" ")[0]
		b.pressed.connect(unlock_element.bind(name))
		grid.add_child(b)

func unlock_element(name: String):
	var points = 1 + arena.total_seals() - learned.size()
	if name not in learned and points > 0:
		learned.append(name)
		update_skill_tree()

func learn_focus():
	if "Focus" not in learned and 1 <= (1 + arena.total_seals() - learned.size()):
		ui.max_mana += 20
		learned.append("Focus")
		update_skill_tree()

func learn_agility():
	if "Agility" not in learned and 1 <= (1 + arena.total_seals() - learned.size()) and learned.size() >= 1:
		player.speed += 1
		learned.append("Agility")
		update_skill_tree()

func learn_leap():
	if "Leap" not in learned and 1 <= (1 + arena.total_seals() - learned.size()) and learned.size() >= 1:
		player.jump_speed += 2
		learned.append("Leap")
		update_skill_tree()
