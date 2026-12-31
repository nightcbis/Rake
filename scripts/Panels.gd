extends CanvasLayer

@onready var ui = get_parent()
@onready var arena = ui.get_parent()
@onready var player = arena.player
@onready var court = arena.get_node("Court")

const BagView = preload("res://scripts/InventoryPanel.gd")
var inventory_panel: BagView
var inventory_gold: Label
const VillageTrade = preload("res://scripts/VillageTrade.gd")
const WorldMapSelect = preload("res://scripts/WorldMapSelect.gd")
var trade: VillageTrade
var skill_tree_panel: Control
var is_open = false
const Flask = preload("res://scripts/Flask.gd")
const FLASK_ACTIONS := ["flask_1","flask_2"]
var flasks: Array[Flask] = []
var potion_stacks: Array[Flask] = []
var equipped: bool:
	get:
		return player.bag.worn.has("boots")
var learned := []
const Style = preload("res://scripts/MenuStyle.gd")
const RunSave = preload("res://scripts/RunSave.gd")
var world_map: Control
var portal_menu: ColorRect
var portal_hint: Label
var pause_panel: Control
var pause_frame: Panel
const CheatPanel = preload("res://scripts/CheatPanel.gd")
var cheats: CheatPanel
var settings_panel: Panel
var graphics_panel: Panel
var camera_panel: Panel
const ControlsPanel = preload("res://scripts/ControlsPanel.gd")
var controls_panel: ControlsPanel
var settings_status: Label
var leave_prompt: Panel
var leave_message: Label
var quitting := false
var save_button: Button
var save_status: Label

func _ready():
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Only the first two stacks are bound to hotkeys. The third can be sold or stashed.
	var warrior: bool = ui.chosen_class=="Warrior"
	var resource := Flask.Kind.RAGE if warrior else Flask.Kind.MANA
	var reserve := Flask.Kind.MANA if warrior else Flask.Kind.RAGE
	flasks = [Flask.new(Flask.Kind.HEALTH,Flask.STRENGTH[Flask.Kind.HEALTH],5),
		Flask.new(resource,Flask.STRENGTH[resource],3)]
	potion_stacks = [flasks[0],flasks[1],Flask.new(reserve,Flask.STRENGTH[reserve],0)]

	_build_inventory()
	portal_hint = Style.label(self,"",Rect2(0,0,320,34),17,Style.IVORY,true)
	portal_hint.add_theme_color_override("font_outline_color",Color("071018"))
	portal_hint.hide()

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
	_build_settings()
	cheats = CheatPanel.new(self)
	Style.place(pause_panel,cheats,Rect2(270,30,740,660))
	Style.button(frame,"Settings",Rect2(50,119,336,50),_open_settings)
	Style.button(frame,"Cheats",Rect2(50,179,336,50),cheats.open)
	save_button = Style.button(frame,"Save Game",Rect2(50,239,336,50),_save_game,true)
	Style.button(frame,"Main Menu",Rect2(50,299,336,50),_ask_leave.bind(false))
	Style.button(frame,"Exit Game",Rect2(50,359,336,50),_ask_leave.bind(true))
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

func _open_settings() -> void:
	pause_frame.hide()
	settings_panel.show()

func _close_settings() -> void:
	settings_panel.hide()
	pause_frame.show()

func _open_graphics() -> void:
	settings_panel.hide()
	graphics_panel.show()

func _close_graphics() -> void:
	graphics_panel.hide()
	settings_panel.show()

func _open_camera() -> void:
	settings_panel.hide()
	camera_panel.show()

func _close_camera() -> void:
	camera_panel.hide()
	settings_panel.show()

func _open_controls() -> void:
	settings_panel.hide()
	controls_panel.open()

func _graphics_toggle(title: String, y: int, current: bool, changed: Callable) -> void:
	var toggle := CheckBox.new()
	toggle.text = title
	toggle.button_pressed = current
	toggle.add_theme_font_size_override("font_size",18)
	toggle.add_theme_color_override("font_color",Style.IVORY)
	Style.place(graphics_panel,toggle,Rect2(46,y,376,42))
	toggle.toggled.connect(changed)

func _save_controls() -> void:
	settings_status.text = "" if ui.save_controls()==OK else "Could not save settings."

func _build_settings() -> void:
	settings_panel = Panel.new()
	settings_panel.name = "Settings"
	settings_panel.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.place(pause_panel,settings_panel,Rect2(402,69,476,582))
	settings_panel.hide()
	Style.label(settings_panel,"Settings",Rect2(0,20,476,60),37,Style.IVORY,true)
	Style.ornament(settings_panel,Vector2(238,90),250)
	Style.button(settings_panel,"Graphics",Rect2(50,101,376,42),_open_graphics)
	Style.button(settings_panel,"Camera",Rect2(50,155,376,42),_open_camera)
	Style.button(settings_panel,"Controls",Rect2(50,209,376,42),_open_controls)
	settings_status = Style.label(settings_panel,"",Rect2(0,477,476,26),15,Color("ffaa96"))
	Style.button(settings_panel,"Esc   ·   Back",Rect2(143,509,190,48),_close_settings)
	camera_panel = Panel.new()
	camera_panel.name = "Camera"
	camera_panel.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.place(pause_panel,camera_panel,Rect2(402,69,476,582))
	camera_panel.hide()
	Style.label(camera_panel,"Camera",Rect2(0,20,476,60),37,Style.IVORY,true)
	Style.ornament(camera_panel,Vector2(238,90),250)
	var overhead := CheckBox.new()
	overhead.text = "Overhead camera"
	overhead.button_pressed = ui.overhead
	overhead.add_theme_font_size_override("font_size",18)
	overhead.add_theme_color_override("font_color",Style.IVORY)
	Style.place(camera_panel,overhead,Rect2(46,185,376,42))
	overhead.toggled.connect(func(enabled: bool): ui.overhead=enabled; ui.get_node("Crosshair").set_overhead(enabled); _save_controls())
	var crosshair := CheckBox.new()
	crosshair.text = "Show crosshair"
	crosshair.button_pressed = ui.show_crosshair
	crosshair.add_theme_font_size_override("font_size",18)
	crosshair.add_theme_color_override("font_color",Style.IVORY)
	Style.place(camera_panel,crosshair,Rect2(46,240,376,42))
	crosshair.toggled.connect(func(enabled: bool): ui.show_crosshair=enabled; ui.get_node("Crosshair")._follow(); _save_controls())
	var size_slider := _slider_on(camera_panel,"Crosshair size",300,50,ui.crosshair_size)
	size_slider.value_changed.connect(func(percent: float): ui.crosshair_size=int(percent); ui.get_node("Crosshair")._follow(); _save_controls())
	Style.button(camera_panel,"Esc   ·   Back",Rect2(143,509,190,48),_close_camera)
	controls_panel = ControlsPanel.new(ui)
	Style.place(pause_panel,controls_panel,Rect2(210,38,860,644))
	controls_panel.closed.connect(settings_panel.show)
	graphics_panel = Panel.new()
	graphics_panel.name = "Graphics"
	graphics_panel.add_theme_stylebox_override("panel",Style.box(Style.INK,Color("947c50"),10))
	Style.place(pause_panel,graphics_panel,Rect2(402,25,476,670))
	graphics_panel.hide()
	Style.label(graphics_panel,"Graphics",Rect2(0,20,476,60),37,Style.IVORY,true)
	Style.ornament(graphics_panel,Vector2(238,90),250)
	_graphics_toggle("Ambient occlusion",108,ui.graphics_ssao,func(value): ui.graphics_ssao=value; ui.apply_graphics(); _save_controls())
	_graphics_toggle("Glow and bloom",147,ui.graphics_glow,func(value): ui.graphics_glow=value; ui.apply_graphics(); _save_controls())
	_graphics_toggle("Dynamic shadows",186,ui.graphics_shadows,func(value): ui.graphics_shadows=value; ui.apply_graphics(); _save_controls())
	_graphics_toggle("Fog",225,ui.graphics_fog,func(value): ui.graphics_fog=value; ui.apply_graphics(); _save_controls())
	var cap_label := Style.label(graphics_panel,"Frame cap",Rect2(50,266,150,32),18,Style.IVORY)
	cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var cap := OptionButton.new()
	cap.name = "FrameCap"
	for option in ["30 FPS","60 FPS","120 FPS","Unlimited","Manual"]:
		cap.add_item(option)
	cap.select([30,60,120,0].find(ui.frame_cap) if ui.frame_cap!=-1 else 4)
	Style.place(graphics_panel,cap,Rect2(250,264,176,38))
	var manual: HSlider
	cap.item_selected.connect(func(index: int):
		ui.frame_cap = [30,60,120,0,-1][index]
		manual.visible = index==4
		ui.apply_graphics()
		_save_controls())
	manual = _slider_on(graphics_panel,"Manual cap",306,30,ui.manual_frame_cap)
	manual.max_value = 240
	manual.visible = ui.frame_cap==-1
	manual.value_changed.connect(func(value: float): ui.manual_frame_cap=int(value); ui.apply_graphics(); _save_controls())
	var scale := _slider_on(graphics_panel,"3D render scale",382,70,ui.graphics_scale)
	scale.value_changed.connect(func(value: float): ui.graphics_scale=int(value); ui.apply_graphics(); _save_controls())
	var hud_size := _slider_on(graphics_panel,"HUD scale",458,50,ui.hud_scale)
	hud_size.max_value = 150
	hud_size.value_changed.connect(func(value: float): ui.hud_scale=int(value); ui.apply_hud_scale(); _save_controls())
	_graphics_toggle("VSync",536,ui.graphics_vsync,func(value): ui.graphics_vsync=value; ui.apply_graphics(); _save_controls())
	_graphics_toggle("Show FPS",575,ui.show_fps,func(value): ui.show_fps=value; _save_controls())
	Style.button(graphics_panel,"Esc   ·   Back",Rect2(143,622,190,42),_close_graphics)

func _slider(title: String, y: int, minimum: int, initial: int) -> HSlider:
	return _slider_on(settings_panel,title,y,minimum,initial)

func _slider_on(parent: Control, title: String, y: int, minimum: int, initial: int) -> HSlider:
	Style.label(parent,title,Rect2(50,y,270,32),18,Style.IVORY).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var value := Style.label(parent,"%d%%" % initial,Rect2(342,y,84,32),18,Style.GOLD)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.name = title.to_pascal_case()
	slider.min_value = minimum
	slider.max_value = 200
	slider.step = 5
	slider.value = initial
	for state in ["grabber_area","grabber_area_highlight"]:
		var fill := Style.box(Style.GOLD,Style.GOLD,3)
		fill.content_margin_top = 3
		fill.content_margin_bottom = 3
		slider.add_theme_stylebox_override(state,fill)
	Style.place(parent,slider,Rect2(50,y+35,376,36))
	slider.value_changed.connect(func(percent: float): value.text = "%d%%" % percent)
	return slider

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
	arena.visit_waypoint()
	get_tree().paused = true
	portal_menu = WorldMapSelect.new()
	add_child(portal_menu)
	portal_menu.open(court,_choose_map,_close_portal_menu,arena.waypoint_destinations())

func _close_portal_menu() -> void:
	portal_menu.hide()
	portal_menu.queue_free()
	portal_menu = null
	get_tree().paused = false

func _choose_map(id: int) -> void:
	_close_portal_menu()
	arena.enter_portal(id)

func _process(_delta: float) -> void:
	if not is_instance_valid(portal_hint) or get_tree().paused or arena.won or arena.life<=0:
		if is_instance_valid(portal_hint):
			portal_hint.hide()
		return
	var pointer: Vector2 = arena.aim_pointer(get_viewport().get_mouse_position())
	var destination: String = court.connected_portal_hover(pointer,player.position)
	if destination.is_empty() or get_viewport().gui_get_hovered_control():
		portal_hint.hide()
		return
	portal_hint.text = "Portal to  "+destination
	portal_hint.position = pointer+Vector2(18,18)
	portal_hint.show()

func _input(event: InputEvent) -> void:
	if cheats.visible:
		if event.is_action_pressed("ui_cancel"):
			cheats.close()
			get_viewport().set_input_as_handled()
		return
	if controls_panel.visible:
		controls_panel.handle_input(event)
		return
	if settings_panel.visible or graphics_panel.visible or camera_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			if graphics_panel.visible:
				_close_graphics()
			elif camera_panel.visible:
				_close_camera()
			else:
				_close_settings()
			get_viewport().set_input_as_handled()
		return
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
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			if trade.dialog.has_method("cancel_salvage") and trade.dialog.salvage_mode:
				trade.dialog.cancel_salvage()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("ui_cancel"):
			if trade.dialog.has_method("cancel_salvage") and trade.dialog.salvage_mode:
				trade.dialog.cancel_salvage()
				get_viewport().set_input_as_handled()
				return
			trade.close()
			get_viewport().set_input_as_handled()
		return
	if portal_menu:
		if event.is_action_pressed("ui_cancel"):
			_close_portal_menu()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed() or event.is_echo():
		return
	if world_map:
		if event.is_action_pressed("world_map") or event.is_action_pressed("ui_cancel"):
			_close_map()
			get_viewport().set_input_as_handled()
		return
	var active = arena.active_controller()
	if event is InputEventMouseButton:
		if not get_tree().paused and not arena.won and arena.life > 0 and not get_viewport().gui_get_hovered_control():
			if event.button_index == MOUSE_BUTTON_LEFT:
				var pointer: Vector2 = arena.aim_pointer(event.position)
				if ui.town_portal.interact(pointer) or (trade and trade.interact(pointer)):
					get_viewport().set_input_as_handled()
					return
				var destination: int = court.connected_portal_at(pointer,player.position)
				if destination>=0:
					arena.enter_connected_portal(destination)
					get_viewport().set_input_as_handled()
					return
				if court.waypoint_at(pointer,player.position):
					_open_portal_menu()
					get_viewport().set_input_as_handled()
					return
		elif get_viewport().gui_get_hovered_control() and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			return
	if not get_tree().paused and not arena.won and arena.life>0:
		if event.is_action_pressed("town_portal"):
			ui.town_portal.cast()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("world_map"):
			world_map = preload("res://scripts/WorldMap.gd").new()
			get_tree().paused = true
			add_child(world_map)
			world_map.open(ui.minimap,_close_map)
			get_viewport().set_input_as_handled()
			return
		for i in FLASK_ACTIONS.size():
			if event.is_action_pressed(FLASK_ACTIONS[i]):
				use_flask(i)
				get_viewport().set_input_as_handled()
				return
	if active:
		active.hud.handle_menu(event)

func toggle_pause_menu():
	pause_panel.visible = not pause_panel.visible
	save_button.disabled = arena.life<=0 or arena.won
	save_status.add_theme_color_override("font_color",Style.SILVER)
	if save_button.disabled:
		save_status.text = "This run has ended"
	elif RunSave.saved_runs().has(RunSave.character_id(ui.chosen_class,ui.character_slot)):
		save_status.text = "Saving updates %s" % (player.bag.character_name if player.bag.character_name else ui.chosen_class)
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
	if index<0 or index>=FLASK_ACTIONS.size():
		return
	if get_tree().paused and not (from_bag and inventory_panel.visible):
		return
	if not flasks[index].drink(arena,ui):
		return
	ui.autosave_now()
	var active = arena.active_controller()
	if active:
		active.hud._refresh()
	if inventory_panel.visible:
		update_inventory()

func equip_boots() -> void:
	if not equipped:
		toggle_gear("boots")

func toggle_gear(id: String, destination := -1, source := -1) -> void:
	if not player.bag.toggle(id,destination,source,ui.chosen_class,arena.population.level):
		return
	refresh_equipment()

func refresh_equipment() -> Error:
	arena.life = minf(arena.life,arena.max_life)
	arena._refresh()
	var active = arena.active_controller()
	if active:
		if active.hud.has_method("_update_details"):
			active.hud._update_details()
		active.hud._refresh()
	update_inventory()
	return ui.autosave_now()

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
		ui.request_autosave()
		update_skill_tree()

func learn_focus():
	if "Focus" not in learned and 1 <= (1 + arena.total_seals() - learned.size()):
		ui.max_mana += 20
		learned.append("Focus")
		ui.request_autosave()
		update_skill_tree()

func learn_agility():
	if "Agility" not in learned and 1 <= (1 + arena.total_seals() - learned.size()) and learned.size() >= 1:
		player.base_speed += 1
		learned.append("Agility")
		ui.request_autosave()
		update_skill_tree()
