extends RefCounted

# These are fixed hotbar positions. SkillLoadout resolves them to class skills.
# Mage recipes use the positions directly.
const SLOTS := {
	"M1":"ability_1", "M2":"ability_2", "Q":"ability_3",
	"E":"ability_4", "R":"ability_5", "T":"ability_6"
}
const ACTIONS := {
	"ability_1":"Ability 1", "ability_2":"Ability 2", "ability_3":"Ability 3",
	"ability_4":"Ability 4", "ability_5":"Ability 5", "ability_6":"Ability 6",
	"special_ability":"Special ability", "spellbook":"Spellbook",
	"inventory":"Inventory", "talents":"Talents", "world_map":"World map",
	"flask_1":"Health potion", "flask_2":"Resource potion", "pick_up_gear":"Pick up gear",
	"town_portal":"Town portal",
	"forward":"Move forward", "back":"Move back", "left":"Move left", "right":"Move right",
	"free_cursor":"Free cursor", "camera_zoom_in":"Zoom in", "camera_zoom_out":"Zoom out"
}
const LEGACY := {
	"ability_1":["druid_primary","necro_spear","mage_cast","rogue_slash","warrior_slash"],
	"ability_2":["druid_secondary","necro_drain","mage_clear","rogue_knife","warrior_bash"],
	"ability_3":["druid_shift","necro_raise","mage_fire","rogue_fan","warrior_cleave"],
	"ability_4":["druid_heal","necro_explode","mage_earth","rogue_dance","warrior_slam"],
	"ability_5":["druid_bark","necro_storm","mage_water","rogue_venom","warrior_throw"],
	"ability_6":["druid_moon","necro_lich","mage_wind","rogue_execute","warrior_wrath"],
	"special_ability":["caster_move","warrior_block"],
	"spellbook":["druid_skills","necro_grimoire","mage_book","rogue_skills","warrior_skills"]
}
const HOLD := ["forward","back","left","right","special_ability","free_cursor"]
const MOUSE_NAMES := ["","M1","M2","M3","Wh↑","Wh↓","Wh←","Wh→","M4","M5"]
const SHORT_KEYS := {
	"PageUp":"PgUp","PageDown":"PgDn","Backspace":"Bksp","Delete":"Del","Insert":"Ins",
	"CapsLock":"Caps","ScrollLock":"ScrL","NumLock":"Num","PrintScreen":"PrtSc",
	"Left":"←","Right":"→","Up":"↑","Down":"↓"
}

static func pressed_slot(event: InputEvent) -> String:
	if not event.is_pressed() or event.is_echo():
		return ""
	for slot in SLOTS:
		if event.is_action_pressed(SLOTS[slot]):
			return slot
	return ""

static func current() -> Dictionary:
	var result := {}
	for action in ACTIONS:
		result[action] = InputMap.action_get_events(action)[0]
	return result

static func defaults() -> Dictionary:
	var result := {}
	for action in ACTIONS:
		result[action] = ProjectSettings.get_setting("input/"+action).events[0]
	return result

static func apply(bindings: Dictionary) -> void:
	for action in bindings:
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action,bindings[action])

static func _key(event: InputEventKey) -> int:
	if event.keycode:
		return event.keycode
	if DisplayServer.get_name() == "headless":
		return event.physical_keycode
	var code := DisplayServer.keyboard_get_keycode_from_physical(event.physical_keycode)
	return code if code else event.physical_keycode

static func caption(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return MOUSE_NAMES[event.button_index]
	var text := OS.get_keycode_string(_key(event))
	return str(SHORT_KEYS.get(text,text))

static func label(action: String) -> String:
	return caption(InputMap.action_get_events(action)[0])

static func slot_label(slot: String) -> String:
	return label(SLOTS[slot])

static func recipe(chain: String, separator := " → ") -> String:
	var parts := PackedStringArray()
	for rune in chain:
		parts.append(slot_label(rune))
	return separator.join(parts)

# Bind one key or button, without copying click position, pressed state or
# incidental modifiers from the event used to capture it.
static func capture(event: InputEvent) -> InputEvent:
	if event is InputEventKey and (event.keycode or event.physical_keycode):
		var key := InputEventKey.new()
		if event.keycode:
			key.keycode = event.keycode
		else:
			key.physical_keycode = event.physical_keycode
		if _key(key) not in [KEY_ESCAPE,KEY_UNKNOWN]:
			return key
	elif event is InputEventMouseButton and event.button_index > 0 and event.button_index < MOUSE_NAMES.size():
		var mouse := InputEventMouseButton.new()
		mouse.button_index = event.button_index
		return mouse
	return null

static func allowed(action: String, event: InputEvent) -> bool:
	return event != null and not (action in HOLD and event is InputEventMouseButton and
		event.button_index >= MOUSE_BUTTON_WHEEL_UP and event.button_index <= MOUSE_BUTTON_WHEEL_RIGHT)

static func same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return _key(a) == _key(b)
	return a is InputEventMouseButton and b is InputEventMouseButton and a.button_index == b.button_index

static func conflict(bindings: Dictionary, action: String, event: InputEvent) -> String:
	for other in bindings:
		if other != action and same(bindings[other],event):
			return other
	return ""

static func store(settings: ConfigFile, bindings: Dictionary) -> void:
	for action in bindings:
		var event: InputEvent = bindings[action]
		if event is InputEventKey:
			settings.set_value("bindings",action,{"keycode":event.keycode,"physical":event.physical_keycode})
		else:
			settings.set_value("bindings",action,{"button":event.button_index})

static func _read(data: Variant) -> InputEvent:
	if data is Array and not data.is_empty():
		data = data[0] # Legacy profiles stored an array per class action.
	if not data is Dictionary:
		return null
	if data.has("button"):
		if not data.button is int or data.button < 1 or data.button >= MOUSE_NAMES.size():
			return null
		var mouse := InputEventMouseButton.new()
		mouse.button_index = data.button
		return mouse
	var code = data.get("keycode",0)
	var physical = data.get("physical",0)
	if not code is int or not physical is int or code < 0 or physical < 0 or code > KEY_UNKNOWN or physical > KEY_UNKNOWN:
		return null
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = physical
	return capture(key)

static func restore(settings: ConfigFile) -> void:
	# A complete profile may contain cycles of three or more swaps.
	# Load it together, without assuming any intermediate swap is legal.
	var saved := {}
	for action in ACTIONS:
		var event := _read(settings.get_value("bindings",action,{}))
		if not allowed(action,event) or not conflict(saved,action,event).is_empty():
			break
		saved[action] = event
	if saved.size() == ACTIONS.size():
		apply(saved)
		return
	var result := defaults()
	var assigned := {}
	# Apply explicit changes first. If an old profile used K for an ability,
	# move the previously hardcoded Talents shortcut to the vacated key.
	for action in ACTIONS:
		var sources: Array = [action] if settings.has_section_key("bindings",action) else LEGACY.get(action,[])
		for source in sources:
			var event := _read(settings.get_value("bindings",source,[]))
			if not allowed(action,event) or same(event,ProjectSettings.get_setting("input/"+action).events[0]):
				continue
			var other := conflict(result,action,event)
			if other != "":
				if assigned.has(other) or not allowed(other,result[action]):
					continue
				result[other] = result[action]
			result[action] = event
			assigned[action] = true
			break
	apply(result)
