extends Panel

const Bindings = preload("res://scripts/Bindings.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const HELP := "Select a binding, then press a key or mouse button. Esc cancels."
const GROUPS := [
	["Combat", "ability_1", "ability_2", "ability_3", "ability_4", "ability_5", "ability_6",
		"special_ability", "flask_1", "flask_2", "pick_up_gear", "town_portal"],
	["Movement & menus", "forward", "back", "left", "right", "free_cursor", "camera_zoom_in",
		"camera_zoom_out", "world_map", "spellbook", "inventory", "talents"]
]
signal closed
var ui
var buttons := {}
var draft := {}
var listening := ""
var swap_with := ""
var status: Label
var footer: Control
var swap_footer: Control
var sensitivity: HSlider
var percent: Label
var escape_button: Button
var dirty := false

func _init(game_ui) -> void:
	ui = game_ui
	name = "Controls"
	hide()
	add_theme_stylebox_override("panel",Style.window_box())
	Style.label(self,"Controls",Rect2(0,8,860,52),35,Style.IVORY,true)
	Style.ornament(self,Vector2(430,66),350)
	Style.label(self,"Mouse sensitivity",Rect2(88,78,180,36),18,Style.IVORY)
	percent = Style.label(self,"",Rect2(684,78,85,36),18,Style.GOLD)
	sensitivity = HSlider.new()
	sensitivity.name = "MouseSensitivity"
	sensitivity.min_value = 10
	sensitivity.max_value = 200
	sensitivity.step = 5
	Style.place(self,sensitivity,Rect2(284,78,390,36))
	sensitivity.value_changed.connect(_sensitivity_changed)
	for col in GROUPS.size():
		var group: Array = GROUPS[col]
		var x := 34+col*412
		Style.label(self,group[0],Rect2(x,119,380,34),20,Style.GOLD,true)
		for i in range(1,group.size()):
			var action: String = group[i]
			var y := 155+34*(i-1)
			var label := Style.label(self,Bindings.ACTIONS[action],Rect2(x+6,y,188,30),16,Style.IVORY)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			var button := Style.button(self,"",Rect2(x+199,y,176,30),_listen.bind(action))
			button.add_theme_font_size_override("font_size",16)
			button.focus_mode = Control.FOCUS_NONE
			buttons[action] = button
	status = Style.label(self,HELP,Rect2(12,536,836,32),16,Style.SILVER)
	footer = Control.new()
	Style.place(self,footer,Rect2(0,577,860,46))
	Style.button(footer,"Restore defaults",Rect2(175,0,234,44),_defaults)
	Style.button(footer,"Undo changes",Rect2(451,0,234,44),open)
	escape_button = Style.escape_button(self,_escape,14)
	swap_footer = Control.new()
	Style.place(self,swap_footer,footer.get_rect())
	Style.button(swap_footer,"Swap bindings",Rect2(175,0,234,44),_swap,true)
	Style.button(swap_footer,"Cancel",Rect2(451,0,234,44),_refresh)

func open() -> void:
	dirty = false
	draft = Bindings.current()
	sensitivity.set_value_no_signal(ui.mouse_sensitivity)
	percent.text = "%d%%" % sensitivity.value
	_refresh()
	show()

func _sensitivity_changed(value: float) -> void:
	percent.text = "%d%%" % value
	dirty = true
	status.text = "Esc applies your changes."
	status.add_theme_color_override("font_color",Style.GOLD)

func _escape() -> void:
	if not listening.is_empty():
		_refresh()
		return
	if dirty and not _save():
		return
	draft.clear()
	listening = ""
	swap_with = ""
	hide()
	closed.emit()

func _refresh(message := HELP, color := Style.SILVER) -> void:
	listening = ""
	swap_with = ""
	for action in buttons:
		buttons[action].text = Bindings.caption(draft[action])
		buttons[action].disabled = false
	footer.show()
	swap_footer.hide()
	sensitivity.editable = true
	status.text = message
	status.add_theme_color_override("font_color",color)

func _listen(action: String) -> void:
	listening = action
	buttons[action].text = "Press a key…"
	status.text = HELP
	status.add_theme_color_override("font_color",Style.SILVER)

func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_escape()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and escape_button.get_global_rect().has_point(event.position):
		return
	if listening.is_empty() or not swap_with.is_empty() or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	var input := Bindings.capture(event)
	if not Bindings.allowed(listening,input):
		_refresh("Choose a key or button that can be held down.",Style.GOLD)
		return
	swap_with = Bindings.conflict(draft,listening,input)
	if swap_with.is_empty():
		draft[listening] = input
		dirty = true
		_refresh("Esc applies your changes.",Style.GOLD)
	elif not Bindings.allowed(swap_with,draft[listening]):
		_refresh("Cannot swap a wheel direction into a control that must be held.",Style.GOLD)
	else:
		status.text = "%s is assigned to %s. Swap with %s?" % [Bindings.caption(input),Bindings.ACTIONS[swap_with],Bindings.ACTIONS[listening]]
		status.add_theme_color_override("font_color",Style.GOLD)
		buttons[listening].text = Bindings.caption(draft[listening])
		for button in buttons.values():
			button.disabled = true
		sensitivity.editable = false
		footer.hide()
		swap_footer.show()

func _swap() -> void:
	var previous: InputEvent = draft[listening]
	draft[listening] = draft[swap_with]
	draft[swap_with] = previous
	dirty = true
	_refresh("Bindings swapped. Esc applies changes.",Style.GOLD)

func _defaults() -> void:
	draft = Bindings.defaults()
	sensitivity.value = 100
	dirty = true
	_refresh("Defaults selected. Esc applies changes.",Style.GOLD)

func _save() -> bool:
	var previous: int = ui.mouse_sensitivity
	ui.mouse_sensitivity = int(sensitivity.value)
	if ui.save_controls(draft) != OK:
		ui.mouse_sensitivity = previous
		_refresh("Could not save. Your previous controls are still active.",Color("ffaa96"))
		return false
	dirty = false
	_refresh("Controls saved.",Color("8ce5b5"))
	return true
