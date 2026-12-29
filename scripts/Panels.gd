extends CanvasLayer

@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var player = arena.player
@onready var court = arena.get_node("Court")

const BagView = preload("res://scripts/InventoryPanel.gd")
var inventory_panel: BagView
var inventory_gold: Label
const VillageTrade = preload("res://scripts/VillageTrade.gd")
var trade: VillageTrade
var skill_tree_panel: Control
var is_open = false
const Flask = preload("res://scripts/Flask.gd")
const FLASK_ACTIONS := ["flask_1","flask_2"]
var flasks: Array[Flask] = []
var equipped: bool:
	get:
		return player.bag.worn.has("boots")
var learned := []
const Style = preload("res://scripts/MenuStyle.gd")
const RunSave = preload("res://scripts/RunSave.gd")
var world_map: Control
var portal_menu: ColorRect
var pause_panel: Control
var pause_frame: Panel
var leave_prompt: Panel
var leave_message: Label
var quitting := false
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

	_build_inventory()

	# Create skill tree panel
	skill_tree_panel = create_panel("Skill Tree", 560, 440, Vector2(360, 140))
	skill_tree_panel.visible = false
	add_child(skill_tree_panel)
	_build_pause()
	if court.map_id == court.VILLAGE:
		trade = VillageTrade.new()
		add_child(trade)

func _build_inventory() -> void:
	inventory_panel = BagView.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.hide()
	add_child(inventory_panel)
	inventory_gold = inventory_panel.gold_label

func _build_pause() -> void:
	pause_panel = ColorRect.new()
	pause_panel.name = "PauseMenu"
	pause_panel.color = Color("030910a8")
	Style.place(self,pause_panel,Rect2(0,0,1280,720))
	pause_panel.hide()
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	pause_frame = frame
	Style.place(pause_panel,frame,Rect2(422,99,436,522))
	Style.label(frame,"Paused",Rect2(0,24,436,60),37,Style.IVORY,true)
	Style.ornament(frame,Vector2(218,97),250)
	_build_sensitivity(frame)
	save_button = Style.button(frame,"Save Game",Rect2(50,215,336,56),_save_game,true)
	Style.button(frame,"Main Menu",Rect2(50,283,336,56),_ask_leave.bind(false))
	Style.button(frame,"Exit Game",Rect2(50,351,336,56),_ask_leave.bind(true))
	save_status = Style.label(frame,"",Rect2(8,418,420,39),15,Style.SILVER)
	Style.button(frame,"Esc   ·   Close",Rect2(137,465,162,36),_close_pause).add_theme_font_size_override("font_size",15)

	leave_prompt = Panel.new()
	leave_prompt.name = "SaveBeforeLeaving"
	leave_prompt.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.place(pause_panel,leave_prompt,Rect2(390,161,500,398))
	leave_prompt.hide()
	Style.label(leave_prompt,"Save your progress?",Rect2(0,20,500,57),32,Style.IVORY,true)
	Style.ornament(leave_prompt,Vector2(250,84),270)
	leave_message = Style.label(leave_prompt,"",Rect2(12,95,476,62),17,Style.SILVER)
	Style.button(leave_prompt,"Save",Rect2(62,173,376,54),_leave.bind(true),true)
	Style.button(leave_prompt,"Don't Save",Rect2(62,239,376,54),_leave.bind(false))
	Style.button(leave_prompt,"Cancel",Rect2(145,320,210,48),_cancel_leave)

func _ask_leave(exit_game: bool) -> void:
	quitting = exit_game
	if save_button.disabled:
		_leave(false)
		return
	pause_frame.hide()
	leave_message.text = "You’re about to exit Rake." if quitting else "You’re returning to the main menu."
	leave_message.text += "\nUnsaved progress will be lost."
	leave_message.add_theme_color_override("font_color",Style.SILVER)
	leave_prompt.show()

func _cancel_leave() -> void:
	leave_prompt.hide()
	pause_frame.show()

func _leave(save_first: bool) -> void:
	if save_first and RunSave.write_run(ui)!=OK:
		leave_message.text = "Save failed. Your game is still open.\nTry again or cancel to return to the pause menu."
		leave_message.add_theme_color_override("font_color",Color("ffaa96"))
		return
	if quitting:
		get_tree().quit()
	else:
		_cancel_leave()
		_main_menu()

func _build_sensitivity(frame: Panel) -> void:
	Style.label(frame,"Mouse sensitivity",Rect2(50,117,220,32),18,Style.IVORY).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var value := Style.label(frame,"%d%%" % ui.mouse_sensitivity,Rect2(302,117,84,32),18,Style.GOLD)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.name = "MouseSensitivity"
	slider.min_value = 10
	slider.max_value = 200
	slider.step = 5
	slider.value = ui.mouse_sensitivity
	slider.tooltip_text = "100% is the default camera speed."
	for state in ["grabber_area","grabber_area_highlight"]:
		var fill := Style.box(Style.GOLD,Style.GOLD,3)
		fill.content_margin_top = 3
		fill.content_margin_bottom = 3
		slider.add_theme_stylebox_override(state,fill)
	Style.place(frame,slider,Rect2(50,154,336,36))
	slider.value_changed.connect(func(percent: float):
		value.text = "%d%%" % percent
		if ui.set_mouse_sensitivity(int(percent))!=OK:
			save_status.text = "Could not save mouse sensitivity."
	)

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

func _open_portal_menu() -> void:
	get_tree().paused = true
	portal_menu = ColorRect.new()
	portal_menu.name = "PortalMenu"
	portal_menu.color = Color("030910a8")
	Style.place(self,portal_menu,Rect2(0,0,1280,720))
	var frame := Panel.new()
	var height: int = 176+52*court.COMBAT_COUNT
	frame.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.place(portal_menu,frame,Rect2(410,(720-height)*0.5,460,height))
	Style.label(frame,"Choose a map",Rect2(0,14,460,54),34,Style.IVORY,true)
	Style.ornament(frame,Vector2(230,77),265)
	for id in court.COMBAT_COUNT:
		var row := Style.button(frame,court.NAMES[id],Rect2(38,98+52*id,384,44),_choose_map.bind(id))
		Style.label(row,"◆",Rect2(12,0,36,44),17,Color(court.LIGHT[id]))
		Style.label(row,"›",Rect2(336,0,36,44),26,Style.GOLD)
	Style.button(frame,"Esc   ·   Cancel",Rect2(140,height-64,180,40),_close_portal_menu).add_theme_font_size_override("font_size",16)

func _close_portal_menu() -> void:
	portal_menu.hide()
	portal_menu.queue_free()
	portal_menu = null
	get_tree().paused = false

func _choose_map(id: int) -> void:
	_close_portal_menu()
	arena.enter_portal(id)

func _input(event):
	if leave_prompt.visible:
		if event.is_action_pressed("ui_cancel"):
			_cancel_leave()
			get_viewport().set_input_as_handled()
		return
	if inventory_panel.visible and inventory_panel.editor.visible and event is InputEventKey:
		if event.is_action_pressed("ui_cancel"):
			inventory_panel.cancel_name()
			get_viewport().set_input_as_handled()
		return
	if trade and trade.dialog:
		if event.is_action_pressed("ui_cancel"):
			trade.close()
			get_viewport().set_input_as_handled()
		return
	if portal_menu:
		if event.is_action_pressed("ui_cancel"):
			_close_portal_menu()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		if get_tree().paused or arena.won or arena.life <= 0 or get_viewport().gui_get_hovered_control():
			return
		if event.button_index == MOUSE_BUTTON_LEFT and trade and trade.interact(arena.aim_pointer(event.position)):
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and court.village_portal_at(arena.aim_pointer(event.position)):
			_open_portal_menu()
			get_viewport().set_input_as_handled()
		return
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

func update_inventory() -> void:
	if inventory_panel.visible:
		inventory_panel.refresh()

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

func equip_boots() -> void:
	if not equipped:
		toggle_gear("boots")

func toggle_gear(id: String, destination := -1, source := -1) -> void:
	var old_speed: int = player.bag.bonus("speed")
	if not player.bag.toggle(id,destination,source):
		return
	player.speed += player.bag.bonus("speed")-old_speed
	arena.life = minf(arena.life,arena.max_life)
	arena._refresh()
	var active = arena.active_controller()
	if active:
		if active.hud.has_method("_update_details"):
			active.hud._update_details()
		active.hud._refresh()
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
