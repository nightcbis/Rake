extends RefCounted

const GOLD := Color("e9c987")
const IVORY := Color("f6ecd7")
const SILVER := Color("acc0c6")
const INK := Color("0b141df7")

static func font(spacing := 0) -> Font:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Georgia","TeX Gyre Pagella","Liberation Serif","DejaVu Serif"])
	var variation := FontVariation.new()
	variation.base_font = face
	variation.spacing_glyph = spacing
	return variation

static func place(parent: Node, child: Control, rect: Rect2) -> void:
	child.position = rect.position
	child.size = rect.size
	parent.add_child(child)

static func box(fill: Color, edge: Color, radius := 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style

static func label(parent: Node, title: String, rect: Rect2, pixels: int, color: Color, display := false, spacing := 0) -> Label:
	var item := Label.new()
	item.text = title
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size",pixels)
	item.add_theme_color_override("font_color",color)
	if display:
		item.add_theme_font_override("font",font(spacing))
	place(parent,item,rect)
	return item

static func interaction_hint(parent: Node, title := "") -> Label:
	var hint := label(parent,title,Rect2(0,0,158,32),15,GOLD)
	var frame := box(INK,Color("947c50"))
	frame.content_margin_left = 12
	frame.content_margin_right = 12
	hint.add_theme_stylebox_override("normal",frame)
	hint.hide()
	return hint

static func button(parent: Node, title: String, rect: Rect2, action: Callable, primary := false, item := Button.new()) -> Button:
	item.text = title
	item.focus_mode = Control.FOCUS_ALL
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size",21)
	item.add_theme_font_override("font",font(1))
	var normal := Color("e3c48a") if primary else Color("101e29e8")
	var edge := Color("ffe6ad") if primary else Color("71664e")
	item.add_theme_stylebox_override("normal",box(normal,edge))
	item.add_theme_stylebox_override("hover",box(normal.lightened(0.13),GOLD))
	item.add_theme_stylebox_override("pressed",box(normal.darkened(0.12),GOLD))
	item.add_theme_stylebox_override("disabled",box(Color("111c26db"),Color("39444a")))
	item.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,IVORY))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		item.add_theme_color_override(state,INK if primary else IVORY)
	item.add_theme_color_override("font_disabled_color",Color("82929c"))
	item.pressed.connect(action)
	place(parent,item,rect)
	return item

static func ornament(parent: Node, center: Vector2, width: float, color := GOLD) -> void:
	for side in [-1,1]:
		var line := ColorRect.new()
		line.color = Color(color,0.6)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(parent,line,Rect2(center.x+(16 if side>0 else -width*0.5),center.y,width*0.5-16,1))
	for i in [-1,0,1]:
		var diamond := ColorRect.new()
		var d := 7 if i==0 else 3
		diamond.color = color
		diamond.pivot_offset = Vector2.ONE*d*0.5
		diamond.rotation = PI/4
		diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		place(parent,diamond,Rect2(center+Vector2(11*i,0)-diamond.pivot_offset,Vector2.ONE*d))

const VEIL := Color("030910b8")

static func window_box() -> StyleBoxFlat:
	return box(INK,Color("947c50"),10)

static func escape_button(parent: Control, action: Callable, top := 20) -> Button:
	var esc := button(parent,"Esc",Rect2(0,top,70,36),action)
	esc.name = "Escape"
	esc.add_theme_font_size_override("font_size",17)
	esc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	esc.offset_left = -92
	esc.offset_right = -22
	return esc

# Preserve local map coordinates and let Godot transform pointer input with the view.
static func inset_map(view: Control) -> void:
	view.size = Vector2(1280,720)
	view.scale = Vector2.ONE*0.9
	view.position = view.size*(1.0-view.scale.x)*0.5

static func draw_map_window(view: Control) -> void:
	view.draw_rect(Rect2(-view.position/view.scale,view.size/view.scale),VEIL)
	view.draw_style_box(window_box(),Rect2(Vector2.ZERO,view.size))

static func window(veil: ColorRect, size: Vector2) -> Panel:
	veil.color = VEIL
	veil.size = Vector2(1280,720)
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",window_box())
	place(veil,frame,Rect2((veil.size-size)*0.5,size))
	return frame

static func inventory_frame(veil: ColorRect, title: String, size: Vector2) -> Panel:
	var frame := window(veil,size)
	label(frame,title,Rect2(0,18,size.x,48),34,IVORY,true)
	ornament(frame,Vector2(size.x*0.5,78),260)
	return frame
