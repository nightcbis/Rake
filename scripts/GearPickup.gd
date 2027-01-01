extends Button

const Bindings = preload("res://scripts/Bindings.gd")

const Drop = preload("res://scripts/GearDrop.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const Icon = preload("res://scripts/GearIcon.gd")
const Style = preload("res://scripts/MenuStyle.gd")
var battle
var current: Drop
var title: Label
var details: Label
var action: Label
var gear_icon: Icon

func _init(encounter) -> void:
	battle = encounter
	name = "GearPickup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	position = Vector2(448,451)
	size = Vector2(384,62)
	title = Style.label(self,"",Rect2(64,5,211,28),18,Style.IVORY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	details = Style.label(self,"",Rect2(64,31,211,24),14,Style.SILVER)
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	action = Style.label(self,"",Rect2(275,0,102,62),15,Style.GOLD)
	pressed.connect(_take)
	hide()

func _reachable(drop: Drop) -> bool:
	return battle.hero.position.distance_squared_to(drop.position)<=Drop.REACH*Drop.REACH and battle.can_cross(battle.hero.position,drop.position)

func _physics_process(_dt: float) -> void:
	if get_tree().paused or battle.arena.won or battle.arena.life<=0:
		hide()
		return
	var nearest: Drop
	var best := INF
	for drop in battle.gear_drops:
		var distance: float = battle.hero.position.distance_squared_to(drop.position)
		if distance<best and _reachable(drop):
			nearest = drop
			best = distance
	visible = nearest!=null
	if not nearest:
		current = null
		return
	if nearest!=current:
		current = nearest
		_display(current.item)
	disabled = not battle.hero.bag.slots.has("")
	action.text = "Bag full" if disabled else Bindings.label("pick_up_gear")+"  ·  Pick up"
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND

func _display(id: String) -> void:
	var tint := Catalog.tint(id)
	for state in ["normal","disabled","hover","pressed"]:
		var fill := Color("213044") if state in ["hover","pressed"] else Style.INK
		add_theme_stylebox_override(state,Style.box(fill,tint,7))
	if gear_icon:
		gear_icon.queue_free()
	gear_icon = Icon.new(id)
	Style.place(self,gear_icon,Rect2(10,9,44,44))
	title.text = Catalog.ITEMS[id].name
	title.add_theme_color_override("font_color",tint)
	details.text = Catalog.quality(id)
	tooltip_text = Catalog.tooltip(id,battle.master.ui.chosen_class)

func _make_custom_tooltip(_description: String) -> Object:
	if not current:
		return null
	var tooltip := preload("res://scripts/ItemTooltip.gd").new()
	tooltip.player_level = battle.level
	tooltip.gear(current.item,"",battle.master.ui.chosen_class,false)
	return tooltip

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pick_up_gear"):
		get_viewport().set_input_as_handled()
		_take()

func _take() -> void:
	if not current or get_tree().paused or battle.arena.won or battle.arena.life<=0 or not _reachable(current):
		return
	var slot: int = battle.hero.bag.slots.find("")
	if slot<0:
		return
	var id := current.item
	battle.hero.bag.slots[slot] = id
	battle.gear_drops.erase(current)
	current.queue_free()
	current = null
	hide()
	battle.arena.show_floating_text(battle.hero,"+"+Catalog.ITEMS[id].name,Catalog.tint(id))
	battle.arena.get_node("GameUI").autosave_now()
