extends "res://scripts/WeaponHUD.gd"

var form: Label
var emblem: Control
var stance: Panel
var preview: Control
var preview_wolf := false

func _init() -> void:
	school = "DRUID"
	skills = preload("res://scripts/DruidSkills.gd")
	glyph_type = preload("res://scripts/DruidGlyph.gd")
	backdrop = Color("0d211ffa")
	trim = Color("b69e68")
	key_color = Color("17352f")
	mouse_color = Color("203c2c")
	flask_help = "Aim with the cursor. Hold %s to repeat. Use %s for 75%% health and %s for 75%% mana."

func _ready() -> void:
	super()
	book_title = "Wild Arts"
	notice.position.x = 483
	notice.size.x = 378
	stance = _panel(self,Rect2(290,526,181,46),backdrop,trim)
	emblem = _glyph(stance,"Q",Rect2(7,3,40,40))
	form = _label(stance,"",Rect2(50,2,130,42),16,LIGHT)
	_update_details()

func _stats(key: String) -> Dictionary:
	return master.skill_stats(key,preview_wolf if page=="Spells" else master.wolf_form)

func _flask_hint() -> String:
	return flask_help % [Bindings.slot_label("M1"),Bindings.label("flask_1"),Bindings.label("flask_2")]

func _update_space_help() -> void:
	space_help = "Bound     ·     4 m     ·     2 s cooldown     ·     Deal %d damage within 2.4 m when you land." % master.bound_damage()

func _update_details() -> void:
	super()
	if not form:
		return
	var wolf: bool = master.wolf_form
	form.text = "Wolf   +25%" if wolf else "Human"
	emblem.key = "Wolf" if wolf else "Human"
	emblem.tint = Color("b5ddff" if wolf else "c3ee88")
	emblem.queue_redraw()
	form.add_theme_color_override("font_color",emblem.tint)
	stance.tooltip_text = "Wolf form increases movement speed by 25%." if wolf else "Human form uses ranged nature magic."

func _book(panel: Panel) -> void:
	_show_form(panel,master.wolf_form)

func _show_form(panel: Panel, wolf: bool) -> void:
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
	preview_wolf = wolf
	preview = Panel.new()
	preview.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel,preview,Rect2(Vector2.ZERO,panel.size))
	book_help = "Wolf form    ·    Melee attacks and 25% faster movement" if wolf else "Human form    ·    Ranged attacks and crowd control"
	super._book(preview)
	var label := "View human skills" if wolf else "View wolf skills"
	_button(preview,label,Rect2(805,48,178,38),MINT,_show_form.bind(panel,not wolf),15)

func _refresh() -> void:
	super()
	if master.bark_time>0:
		var prefix: String = master.message+"   ·   " if master.message_time>0 and master.message!="Barkskin" else ""
		notice.text = prefix+"Barkskin  %.1f s" % master.bark_time
