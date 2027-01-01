extends "res://scripts/ClassHUD.gd"

# Shared by the four classes with individually equipped skills. The Mage's
# rune bar and recipe book continue to use ClassHUD directly.
var book_rows := {}
var book_status := {}
var skill_list: ScrollContainer

func _build_dock(shortcut: String) -> void:
	super(shortcut)
	master.loadout.changed.connect(_layout_changed)

func _layout_changed() -> void:
	_update_details()
	hint_level = 0
	unlock_time = 0
	_refresh()
	if page=="Spells":
		_refresh_book_status()

func _set_skill(slot: String, title: String, glyph: String, hue: Color, tooltip: String) -> void:
	titles[slot].text = title
	buttons[slot].tooltip_text = tooltip
	var icon = icons[slot]
	if icon.tint!=hue:
		_tint_slot(slot,hue)
	icon.key = glyph
	icon.tint = hue
	icon.queue_redraw()

func _skill_label(skill: String) -> String:
	var action: String = master.loadout.action_for(skill)
	return Bindings.label(action) if action else "Book"

func _open_book() -> void:
	# Keep the entire dock undimmed but intercept clicks, even on disabled
	# skills. A locked skill or an active cooldown never locks the position.
	var shade := ColorRect.new()
	shade.color = overlay.color
	overlay.color = Color.TRANSPARENT
	_place(overlay,shade,Rect2(0,0,1280,490))
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",Style.window_box())
	_place(overlay,panel,Rect2(83,18,1114,466))
	_label(panel,school,Rect2(25,9,202,21),13,MINT)
	_label(panel,book_title,Rect2(24,25,209,38),27,LIGHT)
	_label(panel,"Drag a skill onto the hotbar to equip it. Equipped skills swap places.",Rect2(235,10,570,26),16,GOLD)
	Style.escape_button(panel,close,16)
	_book(panel)
	for slot in DOCK_KEYS:
		var target := _panel(overlay,buttons[slot].get_global_rect(),Color("f6dc8321"),GOLD)
		target.self_modulate = Color.TRANSPARENT
		target.mouse_entered.connect(_hover_slot.bind(target))
		target.mouse_exited.connect(func(): target.self_modulate = Color.TRANSPARENT)
		target.set_drag_forwarding(_drag_slot.bind(slot,target),_can_drop.bind(slot),_drop.bind(slot))

func _hover_slot(target: Panel) -> void:
	if get_viewport().gui_is_dragging():
		target.self_modulate = Color.WHITE

func _book_body(panel: Panel, help: String, special: String, hint: String) -> Control:
	book_rows.clear()
	book_status.clear()
	_label(panel,help,Rect2(235,35,745,25),14,MUTED)
	skill_list = ScrollContainer.new()
	skill_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(panel,skill_list,Rect2(22,72,1070,304))
	var content := Control.new()
	var count: int = master.loadout.catalog.size()
	content.custom_minimum_size = Vector2(1054,ceili(count/2.0)*104-8)
	skill_list.add_child(content)
	var prefix := "Special ability    ·    Lv %d     " % master.battle.level_for("Space")
	_label(panel,prefix+special,Rect2(26,388,1062,29),16,GOLD)
	_label(panel,hint,Rect2(26,421,1062,26),14,LIGHT)
	return content

func _book_row(parent: Control, skill: String, icon: Control, hue: Color, title: String,
		stats_text: String, description: String) -> void:
	var i := book_rows.size()
	var unlocked: bool = master.battle.unlocked(skill)
	var width := 522 if master.loadout.catalog.size()>6 else 530
	var row := _panel(parent,Rect2((width+10)*(i%2),104*(i/2),width,96),backdrop,hue.darkened(0.55))
	book_rows[skill] = row
	_place(row,icon,Rect2(13,5,47,47))
	book_status[skill] = _label(row,"",Rect2(1,49,71,22),12,hue,true)
	_label(row,"Lv %d" % master.battle.level_for(skill),Rect2(5,70,63,20),12,GOLD,true)
	_label(row,title,Rect2(77,6,201,27),18,hue if unlocked else MUTED)
	_label(row,stats_text,Rect2(278,7,231,25),14,GOLD,true)
	_label(row,description,Rect2(77,34,436,53),15,LIGHT)
	if unlocked:
		row.mouse_default_cursor_shape = Control.CURSOR_DRAG
		row.set_drag_forwarding(_drag_skill.bind(skill,row,true),Callable(),Callable())
	else:
		icon.modulate = Color("9b9fad")
		row.tooltip_text = "Unlocks at level %d" % master.battle.level_for(skill)

func _refresh_book_status() -> void:
	for skill in book_status:
		var label: Label = book_status[skill]
		var equipped: bool = not master.loadout.slot_for(skill).is_empty()
		var locked: bool = not master.battle.unlocked(skill)
		label.text = "Locked" if locked else ("Equipped" if equipped else "Off bar")
		label.add_theme_color_override("font_color",MINT if equipped and not locked else MUTED)

func _drag_slot(at: Vector2, slot: String, source: Control) -> Variant:
	return _drag_skill(at,master.loadout.skill_for(slot),source,false)

func _drag_skill(_at: Vector2, skill: String, source: Control, from_book: bool) -> Variant:
	if page!="Spells" or not master.loadout.can_equip(skill):
		return null
	var ghost := Control.new()
	var frame := _panel(ghost,Rect2(-33,-33,66,66),backdrop,GOLD)
	_place(frame,_make_icon(skill,from_book),Rect2(5,5,56,56))
	source.set_drag_preview(ghost)
	return skill

func _can_drop(_at: Vector2, data: Variant, slot: String) -> bool:
	return page=="Spells" and data is String and master.loadout.can_equip(data) and master.loadout.skill_for(slot)!=data

func _drop(at: Vector2, data: Variant, slot: String) -> void:
	if _can_drop(at,data,slot):
		master.loadout.equip(data,slot)

func _make_icon(_skill: String, _from_book := false) -> Control:
	return null

func _refresh() -> void:
	pass
