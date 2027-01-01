extends Button

const Bindings = preload("res://scripts/Bindings.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const CENTER := Vector2(25,25)
var keycap: Label

var action: String
var caption: String

func _init(ui, binding := "town_portal") -> void:
	action = binding
	name = action.to_pascal_case()+"Button"
	size = Vector2(50,56)
	focus_mode = Control.FOCUS_NONE
	disabled = action=="town_portal" and ui.town_portal.in_town()
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	keycap = Style.label(self,"",Rect2(14,39,22,17),12,Style.GOLD)
	keycap.add_theme_stylebox_override("normal",Style.box(Color("09131f"),Color("aa8d5b"),4))
	ui.bindings_changed.connect(_refresh_key)
	match action:
		"world_map":
			name = "ZoneMapButton"
			caption = "Zone map"
			pressed.connect(ui.panels.open_zone_map)
		"town_portal":
			pressed.connect(ui.town_portal.cast)
		_:
			var hud = ui.get_parent().active_controller().hud
			var page: String = {"spellbook":"Spells","talents":"Talents","inventory":"Bag"}[action]
			caption = hud.book_caption if action=="spellbook" else page
			pressed.connect(hud.toggle.bind(page))
	_refresh_key()
	if disabled:
		modulate = Color("888c95")

func _refresh_key() -> void:
	var key := Bindings.label(action)
	keycap.text = key
	keycap.size.x = maxf(22,keycap.get_minimum_size().x+8)
	keycap.position.x = CENTER.x-keycap.size.x*0.5
	if action!="town_portal":
		tooltip_text = "%s  [%s]" % [caption,key]
		return
	tooltip_text = "Already in town" if disabled else "Town portal  [%s]\nStand still for 2 seconds. Taking damage or using a skill interrupts the cast." % key

func _draw() -> void:
	var lit := is_hovered() and not disabled
	draw_circle(CENTER,25,Color("060d14"),true,-1,true)
	draw_circle(CENTER,23,Style.IVORY if lit else Color("c4a369"),false,1.8,true)
	draw_circle(CENTER,20,Color("17344c") if lit else Color("0d2236"))
	draw_circle(CENTER,20,Color("786444"),false,1,true)
	if action=="world_map":
		_draw_map()
		return
	if action=="spellbook":
		_draw_book()
		return
	if action=="talents":
		_draw_talents()
		return
	if action=="inventory":
		_draw_bag()
		return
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

func _draw_map() -> void:
	var top := [Vector2(12,16),Vector2(21,12),Vector2(29,16),Vector2(38,12)]
	for i in 3:
		var a: Vector2 = top[i]
		var b: Vector2 = top[i+1]
		var fold := PackedVector2Array([a,b,b+Vector2.DOWN*21,a+Vector2.DOWN*21])
		draw_colored_polygon(fold,Color("bd9455") if i==1 else Color("f6dda0"))
		fold.append(a)
		draw_polyline(fold,Color("634622"),1.2,true)
	draw_polyline(PackedVector2Array([Vector2(15,30),Vector2(20,24),Vector2(26,27),Vector2(33,20)]),Color("674024"),1.6,true)
	draw_circle(Vector2(33,20),3,Color("9b3024"),true,-1,true)

func _draw_book() -> void:
	for side in [-1,1]:
		var edge := Vector2(14*side,-4)
		var spine := Vector2(25,17)
		var page := PackedVector2Array([spine,spine+edge,spine+edge+Vector2.DOWN*18,spine+Vector2.DOWN*18])
		draw_colored_polygon(page,Color("6742a3"))
		page.append(spine)
		draw_polyline(page,Color("e1c4ff"),1.6,true)
		for y in [4,8,12]:
			draw_line(spine+Vector2.DOWN*y+edge*0.2,spine+Vector2.DOWN*y+edge*0.8,Color("f3dbff"),1.3,true)

func _draw_talents() -> void:
	var nodes := [Vector2(25,34),Vector2(14,22),Vector2(25,14),Vector2(36,22)]
	for point in nodes:
		draw_line(CENTER,point,Style.GOLD,2,true)
	nodes.append(CENTER)
	for point in nodes:
		draw_circle(point,4,Style.GOLD,true,-1,true)
		draw_circle(point,2.6,Color("47eac4"),true,-1,true)

func _draw_bag() -> void:
	draw_arc(Vector2(25,17),5,PI,TAU,16,Style.GOLD,2.5,true)
	var bag := PackedVector2Array([Vector2(14,16),Vector2(36,16),Vector2(38,33),Vector2(35,36),Vector2(15,36),Vector2(12,33)])
	draw_colored_polygon(bag,Color("974522"))
	bag.append(bag[0])
	draw_polyline(bag,Style.GOLD,1.5,true)
	draw_colored_polygon(PackedVector2Array([Vector2(14,17),Vector2(36,17),Vector2(35,24),Vector2(25,28),Vector2(15,24)]),Color("e29447"))
	draw_rect(Rect2(22,23,6,7),Color("ffe294"))
	draw_rect(Rect2(24,25,2,3),Color("69331d"))
