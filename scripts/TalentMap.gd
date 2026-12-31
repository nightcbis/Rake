extends Control

const Bindings = preload("res://scripts/Bindings.gd")

const Style = preload("res://scripts/MenuStyle.gd")
const TreeData = preload("res://scripts/Passives.gd")
const CENTER := Vector2(446,356)
const FIT := 0.69
var model: TreeData
var master
var selected := 0
var hovered := -1
var zoom := FIT
var pan := Vector2.ZERO
var down := Vector2.ZERO
var dragging := false
var moved := false
var confirming := false
var points: Label
var category: Label
var title: Label
var description: Label
var status: Label
var learn: Button
var refund: Button
var purse: Label

func setup(controller,close: Callable) -> void:
	master = controller
	model = master.hero.passives
	selected = model.start
	clip_contents = true
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",Style.box(Color("101d28"),Color("786b50"),12))
	Style.place(self,panel,Rect2(892,24,364,672))
	Style.label(panel,"PASSIVE TALENTS",Rect2(24,22,316,32),18,Style.GOLD,true,3)
	points = Style.label(panel,"",Rect2(18,62,328,40),24,Style.IVORY,true)
	Style.ornament(panel,Vector2(182,123),284)
	category = Style.label(panel,"",Rect2(16,144,332,28),16,Style.SILVER)
	title = Style.label(panel,"",Rect2(12,178,340,46),29,Style.IVORY,true)
	description = Style.label(panel,"",Rect2(34,229,296,105),18,Style.IVORY)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status = Style.label(panel,"",Rect2(12,334,340,44),15,Style.SILVER)
	learn = Style.button(panel,"Learn",Rect2(32,384,300,50),_learn,true)
	Style.ornament(panel,Vector2(182,464),284)
	purse = Style.label(panel,"",Rect2(12,479,340,38),15,Style.SILVER)
	refund = Style.button(panel,"",Rect2(32,523,300,44),_refund)
	Style.button(panel,"Close   ·   "+Bindings.label("talents"),Rect2(32,598,300,46),close)
	Style.label(self,"Drag to pan     ·     Scroll to zoom     ·     Select a node to inspect",Rect2(64,659,708,40),16,Style.SILVER)
	Style.button(self,"Center",Rect2(739,659,116,40),_center)
	_refresh()

func _center() -> void:
	zoom = FIT
	pan = Vector2.ZERO
	queue_redraw()

func _town() -> bool:
	var court = master.arena.get_node("Court")
	return court.map_id==court.VILLAGE

func _refresh() -> void:
	var level: int = master.battle.level
	var left := model.points(level)
	points.text = "Level %d   ·   %d unspent" % [level,left]
	var node := model.nodes[selected]
	var sector: int = node.sector
	var region: String = TreeData.BRANCHES[sector] if sector>=0 else "Shared"
	var rank := "Notable" if node.power==2 else "Passive"
	if node.key in ["glass","pack","iron","soul","blood"]:
		rank = "Keystone"
	elif node.key=="socket":
		rank = "Gem socket"
	elif selected==model.start:
		rank = "Starting point"
	category.text = region+"   /   "+rank
	category.add_theme_color_override("font_color",Color(TreeData.COLORS[sector]) if sector>=0 else Style.GOLD)
	var effect: Array = TreeData.EFFECTS[node.key]
	title.text = effect[0]
	description.text = effect[1]+("   × 2" if node.power==2 else "")
	var training := model.training(master,selected)
	if training:
		description.text += "\n"+training
	description.add_theme_font_size_override("font_size",15 if training else 18)
	learn.disabled = left<1 or not model.available(selected)
	learn.text = "Learn   ·   1 point"
	if node.key=="socket":
		learn.text = "Socket unavailable"
		status.text = "Gems coming later"
	elif selected in model.chosen:
		status.text = "Learned"
	elif level<10:
		status.text = "First point at level 10"
	elif not model.available(selected):
		status.text = "Start at the glowing ring" if model.chosen.is_empty() else "Learn a connected node first"
	elif not left:
		status.text = "Next point at level %d" % (level+1)
	else:
		status.text = "Available"
	purse.text = "%d gold   ·   " % master.hero.gold+("Reset all talents" if _town() else "Reset in town")
	refund.disabled = not _town() or master.hero.gold<TreeData.PRICE or model.chosen.is_empty()
	refund.text = "Confirm reset" if confirming else "Reset   ·   %d gold" % TreeData.PRICE
	queue_redraw()

func _learn() -> void:
	if model.take(selected,master.battle.level):
		_changed()

func _refund() -> void:
	if not _town() or master.hero.gold<TreeData.PRICE or model.chosen.is_empty():
		return
	if not confirming:
		confirming = true
		_refresh()
		return
	master.hero.gold -= TreeData.PRICE
	model.reset()
	selected = model.start
	_changed()

func _changed() -> void:
	model.sync_training(master)
	confirming = false
	master.arena.life = minf(master.arena.life,master.arena.max_life)
	if model.count("blood"):
		master.ui.mana = 0
	master.arena._refresh()
	master.hud._refresh()
	master.ui.autosave_now()
	_refresh()

func _pos(id: int) -> Vector2:
	return CENTER+pan+model.nodes[id].pos*zoom

func _pick(p: Vector2) -> int:
	var best := -1
	var distance := maxf(14,18*zoom)
	for i in model.nodes.size():
		var d := p.distance_to(_pos(i))
		if d<distance:
			best = i
			distance = d
	return best

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				down = event.position
				moved = false
			elif not moved:
				var id := _pick(event.position)
				if id>=0:
					selected = id
					confirming = false
					_refresh()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var old := zoom
			zoom = clampf(zoom*(1.16 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.16),FIT,2.4)
			var offset: Vector2 = event.position-CENTER
			pan = offset-(offset-pan)*zoom/old
			if zoom==FIT:
				pan = Vector2.ZERO
	elif event is InputEventMouseMotion:
		if dragging:
			moved = moved or down.distance_to(event.position)>4
			if moved:
				pan += event.relative
		hovered = _pick(event.position)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hovered>=0 else CURSOR_DRAG
	else:
		return
	pan = pan.limit_length(420*zoom)
	queue_redraw()
	accept_event()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("070f19"))
	if not model:
		return
	var origin := CENTER+pan
	for radius in [64,176,288,400,423,434]:
		draw_arc(origin,radius*zoom,0,TAU,160,Color("263544"),1,true)
	for sector in 3:
		var angle := -PI/2+sector*TAU/3
		var hue := Color(TreeData.COLORS[sector])
		var pos := origin+Vector2.from_angle(angle)*459*zoom
		pos.x += [0,56,-61][sector]
		draw_string(ThemeDB.fallback_font,pos+Vector2(-85,6),TreeData.BRANCHES[sector].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,170,16,hue)
		for j in 29:
			var dir := Vector2.from_angle(angle+(j-14)*TAU/87)
			draw_line(origin+dir*423*zoom,origin+dir*(434 if j==14 else 429)*zoom,hue.darkened(0.42),1.5,true)
	for i in model.nodes.size():
		for j in model.nodes[i].links:
			if j<=i:
				continue
			var lit: bool = i in model.chosen and j in model.chosen
			if lit:
				draw_line(_pos(i),_pos(j),Color("e6ad513d"),8,true)
			draw_line(_pos(i),_pos(j),Style.GOLD if lit else Color("495465"),2,true)
	for i in model.nodes.size():
		var p := _pos(i)
		var sector: int = model.nodes[i].sector
		var hue := Color(TreeData.COLORS[sector]) if sector>=0 else Style.GOLD
		if model.nodes[i].key=="socket":
			var outline := PackedVector2Array()
			for side in 7:
				outline.append(p+Vector2.from_angle(side*TAU/6)*17*zoom)
			draw_colored_polygon(outline,Color("080e16"))
			draw_polyline(outline,Style.IVORY if i==selected or i==hovered else Style.GOLD,2,true)
			draw_circle(p,8*zoom,hue,false,1.5,true)
			continue
		var owned := i in model.chosen
		var ready := model.available(i)
		var major: bool = i==model.start or model.nodes[i].key in ["glass","pack","iron","soul","blood"]
		var r := (26 if i==model.start else (20 if major else (15 if model.nodes[i].power==2 else 10)))*zoom
		if ready or owned:
			draw_circle(p,r+6,Color(hue,0.2),true,-1,true)
		if i==selected or i==hovered or ready:
			draw_circle(p,r+4,Style.IVORY if i==selected else Style.GOLD,false,2,true)
		draw_circle(p,r,Color("101c28"),true,-1,true)
		draw_circle(p,r,hue if ready or owned or major else hue.darkened(0.34),false,2,true)
		if owned:
			draw_circle(p,r-3,hue,true,-1,true)
		var ink := Style.INK if owned else hue
		var d := r*0.52
		if major or model.nodes[i].power==2:
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*d,p+Vector2.RIGHT*d,p+Vector2.DOWN*d,p+Vector2.LEFT*d]),ink)
			if major:
				draw_circle(p,r*0.71,ink,false,1.4,true)
		else:
			draw_circle(p,r*0.34,ink,true,-1,true)
