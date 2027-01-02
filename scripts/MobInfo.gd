extends Panel

const Enemy = preload("res://scripts/mobs/Enemy.gd")
const RiggedEnemy = preload("res://scripts/mobs/RiggedEnemy.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const TINTS := {"Normal":Color("bec4cc"), "Patrol":Color("62b9ff"), "Guardian":Color("ffef39"), "Boss":Color("ffcc62")}

var battle
var target: Enemy
var title: Label
var rank_label: Label
var health := ProgressBar.new()
var level_label: Label
var hp_label: Label

func _init(encounter) -> void:
	battle = encounter
	name = "MobInfo"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 2 # Pick after the camera has followed the player.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1
	size = Vector2(332,48)
	title = Style.label(self,"",Rect2(12,3,155,25),17,Color("fff9ed"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	level_label = Style.label(self,"",Rect2(168,4,62,22),13,Color("eee9db"))
	rank_label = Style.label(self,"",Rect2(236,5,84,20),12,Color.WHITE)
	hp_label = Style.label(self,"",Rect2(216,25,104,19),13,Color.WHITE)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health.show_percentage = false
	health.step = 0.0
	health.add_theme_stylebox_override("background",Style.box(Color("080b0f"),Color("050709"),3))
	Style.place(self,health,Rect2(12,31,202,8))
	hide()

func _process(_delta: float) -> void:
	var arena = battle.arena
	var camera := get_viewport().get_camera_3d()
	if not camera or get_tree().paused or arena.won or arena.life<=0 or get_viewport().gui_get_hovered_control():
		hide()
		return
	var pointer: Vector2 = arena.aim_pointer(battle.master.pointer)
	var unit := _pick(camera,pointer)
	if unit==null:
		target = null
		hide()
		return
	if target!=unit:
		target = unit
		_show_enemy(unit)
	health.max_value = unit.maximum
	health.value = unit.hp
	level_label.text = "Lv. %d" % battle.level
	hp_label.text = "%d / %d HP" % [unit.hp,unit.maximum]
	# Long castle room names can extend into the middle of the heading row.
	var heading: Label = arena.heading
	var centered := (get_viewport().get_visible_rect().size.x-size.x)*0.5
	position = Vector2(maxf(centered,heading.position.x+heading.get_minimum_size().x+14),8)
	show()

func _show_enemy(unit: Enemy) -> void:
	# Encounter.boss tracks the focused guardian, including the opening fight.
	var rank := "Patrol" if unit.in_patrol else "Normal"
	if unit.seal>=0:
		rank = "Boss" if unit.seal==battle.court.SEALS else "Guardian"
	var tint: Color = TINTS[rank]
	title.text = "Revenant" if unit.kind=="Guardian" else unit.kind
	rank_label.text = rank.to_upper()
	rank_label.add_theme_color_override("font_color",tint)
	rank_label.add_theme_stylebox_override("normal",Style.box(tint.darkened(0.86),Color(tint,0.5),4))
	add_theme_stylebox_override("panel",Style.box(Color(tint.darkened(0.74),0.97),tint,7))
	health.add_theme_stylebox_override("fill",Style.box(tint.darkened(0.13),tint,3))

func _pick(camera: Camera3D, pointer: Vector2) -> Enemy:
	# Enemy models have no physics colliders. Test the pointer ray against
	# their body axes in world space so the hit area scales with camera zoom.
	var origin := camera.project_ray_origin(pointer)
	var end := origin+camera.project_ray_normal(pointer)*camera.far
	var best: Enemy
	var closest := INF
	var point: Vector3
	for unit: Enemy in battle.enemies:
		var feet := unit.body.global_position
		if unit.hp<=0 or not unit.body.is_visible_in_tree() or camera.is_position_behind(feet):
			continue
		var scale_x := unit.body.scale.x
		var bottom := 0.28
		if unit is RiggedEnemy:
			bottom += maxf(0.0,unit.rig.position.y-unit.altitude)
			if unit.kind in ["Bat","Lantern Wisp"]:
				bottom = unit.rig.position.y-0.18
		var a := feet+Vector3.UP*bottom*scale_x
		var b := feet+Vector3.UP*(unit.bar_height()-0.35)*scale_x
		var hit := Geometry3D.get_closest_points_between_segments(origin,end,a,b)
		var radius := 0.78 if unit.kind in ["Bat","Spider","Ironback","Wolf","Rune Golem"] else 0.55
		if hit[0].distance_to(hit[1])>radius*scale_x:
			continue
		var distance := origin.distance_squared_to(hit[0])
		if distance<closest:
			closest = distance
			point = hit[1]
			best = unit
	if best:
		var ray := PhysicsRayQueryParameters3D.create(origin,point,1,[battle.hero.get_rid()])
		if not camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return null
	return best
