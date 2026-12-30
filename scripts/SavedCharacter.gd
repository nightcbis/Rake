extends Button

const Style = preload("res://scripts/MenuStyle.gd")
const HeroCard = preload("res://scripts/HeroCard.gd")
const Court = preload("res://scripts/Court.gd")
const LOAD_WIDTH := 920
const WIDTH := LOAD_WIDTH+130
const HEIGHT := 82
const HERO_X := 119
const LEVEL_X := 396
const MAP_X := 512
var hue: Color
var portrait: Texture2D
var crop: Rect2

func setup(card: HeroCard, data: Dictionary, resume: Callable, request_delete: Callable) -> void:
	var id := preload("res://scripts/RunSave.gd").run_id(data)
	text = "Load "+id
	name = "Load"+id
	hue = card.hue
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Reuse the character-select viewports, cropped to the head and shoulders.
	portrait = card.viewport.get_texture()
	crop = Rect2(31,35,154,112)
	if data.hero=="Warrior" or data.hero=="Druid":
		crop.position.y = 21
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(state,Color.TRANSPARENT)
	var nickname: String = data.get("bag",{}).get("name","")
	var subtitle: String = data.hero
	if data.get("slot",1)>1:
		subtitle += "   ·   #%d" % data.slot
	var hero := Style.label(self,nickname if nickname else subtitle,Rect2(HERO_X,0,234,HEIGHT if not nickname else 53),26,Style.IVORY,true)
	hero.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hero.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if nickname:
		Style.label(self,subtitle,Rect2(HERO_X,46,234,25),15,Style.SILVER).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(self,str(data.level),Rect2(LEVEL_X-48,0,96,HEIGHT),24,Style.GOLD)
	var location := Style.label(self,Court.NAMES[data.map_id],Rect2(MAP_X,0,275,HEIGHT),21,Style.SILVER)
	location.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	Style.label(self,"Load",Rect2(LOAD_WIDTH-127,0,83,HEIGHT),21,Style.GOLD,true)
	pressed.connect(resume.bind(id))
	var remove := Style.button(self,"Delete",Rect2(LOAD_WIDTH,17,112,48),request_delete.bind(data,self))
	remove.name = "Delete"+id
	remove.mouse_filter = Control.MOUSE_FILTER_STOP
	remove.add_theme_color_override("font_color",Color("f2aa98"))
	remove.add_theme_stylebox_override("hover",Style.box(Color("572a29"),Color("f2aa98")))

func _draw() -> void:
	var active := is_hovered() or has_focus()
	var edge := hue if active else Color("50616a")
	var fill := Color("0b161f").lerp(hue,0.12 if active else 0.02)
	draw_style_box(Style.box(fill,edge,7),Rect2(Vector2.ZERO,size))
	var mid := HEIGHT/2.0
	for i in 20:
		draw_circle(Vector2(57,mid),39-i*1.8,Color(hue,0.022))
	draw_arc(Vector2(57,46),35,PI,TAU,44,Color(hue,0.52),1.25,true)
	draw_texture_rect_region(portrait,Rect2(4,4,106,77),crop)
	for x in [LEVEL_X-70,LEVEL_X+70]:
		draw_line(Vector2(x,21),Vector2(x,HEIGHT-21),Color(Style.GOLD,0.24),1.0)
	var tip := Vector2(LOAD_WIDTH-28,mid)
	draw_polyline(PackedVector2Array([tip+Vector2(-7,-7),tip,tip+Vector2(-7,7)]),Style.GOLD,2.0,true)
