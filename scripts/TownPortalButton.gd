extends Button

const Bindings = preload("res://scripts/Bindings.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const CENTER := Vector2(25,25)
var keycap: Label

func _init(ui) -> void:
	name = "TownPortalButton"
	size = Vector2(50,56)
	focus_mode = Control.FOCUS_NONE
	disabled = ui.town_portal.in_town()
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	keycap = Style.label(self,"",Rect2(14,39,22,17),12,Style.GOLD)
	keycap.add_theme_stylebox_override("normal",Style.box(Color("09131f"),Color("aa8d5b"),4))
	ui.bindings_changed.connect(_refresh_key)
	_refresh_key()
	pressed.connect(ui.town_portal.cast)
	if disabled:
		modulate = Color("888c95")

func _refresh_key() -> void:
	var key := Bindings.label("town_portal")
	keycap.text = key
	keycap.size.x = maxf(22,keycap.get_minimum_size().x+8)
	keycap.position.x = CENTER.x-keycap.size.x*0.5
	tooltip_text = "Already in town" if disabled else "Town portal  [%s]\nStand still for 2 seconds. Taking damage or using a skill interrupts the cast." % key

func _draw() -> void:
	var lit := is_hovered() and not disabled
	draw_circle(CENTER,25,Color("060d14"),true,-1,true)
	draw_circle(CENTER,23,Style.IVORY if lit else Color("c4a369"),false,1.8,true)
	draw_circle(CENTER,20,Color("17344c") if lit else Color("0d2236"))
	draw_circle(CENTER,20,Color("786444"),false,1,true)
	# A tilted aperture with three curling strands around the dark center.
	draw_set_transform(CENTER,-0.23,Vector2(0.74,1.0))
	draw_circle(Vector2.ZERO,15,Color("061326"),true,-1,true)
	draw_circle(Vector2.ZERO,15,Color("207dd0"),false,5.5,true)
	draw_circle(Vector2.ZERO,15,Color("75ecff"),false,2.1,true)
	for i in 3:
		var line := PackedVector2Array()
		for step in 19:
			var t := step/18.0
			line.append(Vector2.UP.rotated(i*TAU/3.0+t*2.7)*(17.0-12.0*t))
		draw_polyline(line,Color("4daaff"),1.7,true)
		draw_arc(Vector2.ZERO,15,i*TAU/3.0,i*TAU/3.0+0.88,12,Color("d4ffff"),2.2,true)
	draw_set_transform(Vector2.ZERO)
	for side in [-1,1]:
		draw_circle(CENTER+Vector2(17*side,0),1.5,Style.GOLD,true,-1,true)
