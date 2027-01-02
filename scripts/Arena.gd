extends Node3D

signal player_damaged

@onready var player := $Player as CharacterBody3D
@onready var foe := $Revenant as Node3D
@onready var anim := foe.find_child("AnimationPlayer", true, false) as AnimationPlayer
const MAX_LIFE := 100.0
var max_life: float:
	get:
		return (MAX_LIFE + player.bag.bonus("health")+5*player.passives.count("life"))*player.passives.rate("glass",-0.25)
var life := MAX_LIFE
var enemy_life := 4
var guardian_max_life := 4
var necromancer
var mage
var rogue
var druid
var warrior
var hints: Array[Label] = []
var timer := 1.8
var status: Label
var result: Label
var pulse: MeshInstance3D
var enemy_bar: ProgressBar
var fps_label: Label
var floating_labels: Array[Dictionary] = []
var population
var resume: Dictionary = {}
var destination := {}
var checkpoint: Vector3
var zones := {}
var maps_cleared := 0
var map_credited := false
var last_map := -1
var visited_maps: Array[int] = []

func _enter_tree() -> void:
	# Set the random layout before Court builds its meshes and collisions.
	if get_tree().has_meta("rake_resume"):
		resume = get_tree().get_meta("rake_resume")
		get_tree().remove_meta("rake_resume")
		zones = resume.get("zones",{}).duplicate()
		last_map = resume.get("last_map", -1)
	elif get_tree().has_meta("rake_destination"):
		destination = get_tree().get_meta("rake_destination")
		get_tree().remove_meta("rake_destination")
		$Court.map_id = destination.id
		last_map = destination.get("last_map", -1)
		zones = destination.get("zones",{})
		if zones.has(destination.id):
			resume = zones[destination.id].merged(destination.carry)
			zones.erase(destination.id)
	if not resume.is_empty():
		$Court.map_id = resume.map_id
		$Court.map_seed = resume.map_seed
		$Court.layout_state = resume.layout_state


func active_controller():
	if druid:
		return druid
	if warrior:
		return warrior
	if rogue:
		return rogue
	return mage if mage else necromancer

func label_at(pos: Vector2, size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = pos
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_constant_override("outline_size",6)
	label.add_theme_color_override("font_outline_color", Color("111923"))
	$HUD.add_child(label)
	return label

func _ready() -> void:
	if visited_maps.is_empty():
		visited_maps = [$Court.VILLAGE]
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_report_frame, CONNECT_ONE_SHOT)
	for clip in ["Stride","Idle"]:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	player.strike.connect(_strike)
	player.position = destination.get("arrival",$Court.arrival_position(destination.get("road_from",-1)))
	checkpoint = resume.get("checkpoint",player.position)
	if $Court.map_id == $Court.VILLAGE:
		foe.hide()
		guarding = false
		intro = false
	else:
		foe.position = $Court.spawn_points[1]
	$Camera3D.position = player.position + Vector3(0.65,2.65,4.6)
	$Camera3D.rotation_degrees = Vector3(-13, 0, 0)
	$Camera3D.fov = 66
	pulse = $Court.ring(2.85, Color("41ffcf"), 2.5)
	pulse.hide()
	heading = label_at(Vector2(32,22), 24, Color("ffd093"))
	status = label_at(Vector2(32,58), 18, Color("cafff6"))
	fps_label = label_at(Vector2(32,86), 15, Color("d5e7ee"))
	enemy_bar = ProgressBar.new()
	enemy_bar.size = Vector2(90, 8)
	enemy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in ["background","fill"]:
		var shape := StyleBoxFlat.new()
		shape.bg_color = Color("20171a") if part == "background" else Color("cd5139")
		shape.set_corner_radius_all(3)
		shape.set_border_width_all(1)
		shape.border_color = Color("362626")
		enemy_bar.add_theme_stylebox_override(part,shape)
	enemy_bar.show_percentage = false
	enemy_bar.max_value = 4
	enemy_bar.value = enemy_life
	$HUD.add_child(enemy_bar)
	var movement := label_at(Vector2(50,690), 14, Color.WHITE)
	movement.text = "Move to explore"
	var shortcuts := label_at(Vector2(890,663), 15, Color.WHITE)
	hints.assign([movement, shortcuts])
	shortcuts.text = "XP  •  Seals"
	result = label_at(Vector2(0,280), 38, Color("ffe6aa"))
	result.size.x = 1280
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh()
	var ui = load("res://scripts/GameUI.gd").new()
	ui.name = "GameUI"
	add_child(ui)
	# Town portals finish placing the hero during UI setup. A saved position
	# on the other hand can be far from the original entrance.
	if not destination.is_empty():
		checkpoint = player.position
	resume = {}
	destination = {}

func total_seals() -> int:
	return maps_cleared*$Court.SEALS + (0 if map_credited else cleared)

var heading: Label
var castle_room := -1
var cleared := 0
var won := false
var guarding := true
var intro := true

func armor_rating() -> float:
	return minf(90,(player.bag.armor()+2*player.passives.count("armor"))*player.passives.rate("iron",0.5))

func damage_player(amount: float) -> void:
	if life<=0 or won or amount<=0:
		return
	if player.passives.count("dodge") and randf()<player.passives.count("dodge")*0.02:
		return
	amount *= 1.0-armor_rating()/100.0
	life = maxf(0,life-amount)
	player_damaged.emit()
	if life <= 0:
		player.show()
		pulse.hide()
		active_controller().hud._refresh_resources()
		$GameUI.panels.show_defeat()
	else:
		_show_damage(player,amount,Color.RED)
	_refresh()
	var ui = get_node_or_null("GameUI")
	if ui:
		ui.request_autosave()

func restore_life(amount: float) -> float:
	if life <= 0 or won or amount <= 0:
		return 0.0
	var before := life
	life = minf(max_life,life+amount*player.passives.rate("heal",0.08))
	_refresh()
	var ui = get_node_or_null("GameUI")
	if ui and life!=before:
		ui.request_autosave()
	return life-before

func portal_open() -> bool:
	if $Court.dungeon:
		return $Court.dungeon.boss_defeated
	return $Court.map_id == $Court.VILLAGE or cleared == $Court.SEALS

func waypoint_open() -> bool:
	return true

func visit_waypoint() -> void:
	var id: int = $Court.map_id
	unlock_map(id)

func unlock_map(id: int) -> void:
	if id not in range($Court.COMBAT_COUNT) and id != $Court.VILLAGE:
		return
	if id not in visited_maps:
		visited_maps.append(id)
		visited_maps.sort()
		if id == $Court.map_id:
			$Court.set_waypoint_active(true,true)
		var ui = get_node_or_null("GameUI")
		if ui:
			ui.request_autosave()

func unlock_all_maps() -> void:
	visited_maps.clear()
	$Court.set_waypoint_active(true)
	for id in $Court.NAMES.size():
		visited_maps.append(id)
	var ui = get_node_or_null("GameUI")
	if ui:
		ui.request_autosave()

func waypoint_destinations() -> Array:
	# Roads govern physical portals. Any other discovered waypoint is available.
	var result := visited_maps.duplicate()
	result.erase($Court.map_id)
	return result

func _can_waypoint_to(id: int) -> bool:
	return id in waypoint_destinations()

func _refresh() -> void:
	if enemy_bar:
		enemy_bar.value = enemy_life
	var zone: int = $Court.map_id
	heading.modulate = Color($Court.LIGHT[zone])
	$Court.portal.visible = waypoint_open()
	$Court.set_waypoint_active(zone in visited_maps)
	if zone == $Court.VILLAGE:
		heading.text = $Court.NAMES[zone].to_upper()
		status.text = "Left-click the waypoint to choose a map"
		return
	heading.text = "%02d   /   %s" % [zone+1,$Court.NAMES[zone].to_upper()]
	if zone==$Court.CASTLE:
		castle_room = $Court.Castle.room_at(player.position)
		heading.text = "ANCIENT CASTLE   /   %02d   %s" % [castle_room+1,$Court.Castle.ROOMS[castle_room].to_upper()]
	var objective := "Follow the trail to the next seal" if zone==$Court.OUTDOOR else "Follow the lanterns to the next seal"
	if zone==$Court.CASTLE and cleared<$Court.SEALS:
		objective = "Find the seal in the "+$Court.Castle.ROOMS[$Court.Castle.GUARDS[cleared]]
	if guarding:
		var rank := "Boss" if cleared+1==$Court.SEALS and not intro else "Guardian"
		var remaining: float = population.boss.hp if population and population.boss else enemy_life
		objective = "%s   %d / %d" % [rank,roundi(remaining),roundi(enemy_bar.max_value)]
	elif cleared == $Court.SEALS:
		objective = "Return to Hearthvale through the waypoint"
	status.text = "Health   %s / %d      •      Seals   %d / 5      •      %s" % [String.num(life,2).trim_suffix(".0"),int(max_life),cleared,objective]
	if $Court.dungeon:
		var plan = $Court.dungeon
		if plan.boss_defeated:
			objective = "Return through the waypoint"
		elif cleared>=plan.REQUIRED:
			objective = "Follow the minimap arrow to the final boss"
		else:
			objective = "Defeat any %d guardians to summon the boss" % plan.REQUIRED
		status.text = "Health   %s / %d      •      Guardians   %d / 5      •      %s" % [String.num(life,2).trim_suffix(".0"),int(max_life),cleared,objective]

func respawn(in_town: bool) -> void:
	if life > 0 or won:
		return
	won = true
	var data := {"id":$Court.map_id, "arrival":checkpoint, "last_map":last_map}
	if in_town:
		data = {"id":$Court.VILLAGE, "last_map":$Court.map_id}
	else:
		data.return_map = $GameUI.town_portal.return_map
		data.visit_stock = $GameUI.town_portal.visit_stock
	load_destination.call_deferred(data,true)

func map_completed() -> void:
	if not map_credited and $Court.map_id!=$Court.VILLAGE:
		maps_cleared += 1
		map_credited = true
	result.text = "MAP COMPLETED"
	result.position.y = 112
	result.show()
	var ui = get_node_or_null("GameUI")
	if ui:
		ui.request_autosave()

func _strike() -> void:
	pulse.position = player.position + Vector3(-player.hero_model.global_basis.z.x, 0.12, -player.hero_model.global_basis.z.z) * 1.25
	pulse.show()
	if population:
		var victim = population.nearest(player.position,2.85)
		if victim:
			population.hurt(victim,1)

func hit_guardian(damage: int) -> void:
	if not guarding:
		return
	enemy_life = maxi(0, enemy_life - damage)
	_show_damage(foe, damage, Color.YELLOW)
	anim.play("Fall" if enemy_life == 0 else "Stagger", 0.08)
	timer = 0.36
	if enemy_life == 0:
		guarding = false
		if not intro and not $Court.dungeon:
			$Court.gates[cleared].queue_free()
			cleared += 1
			if cleared == $Court.SEALS:
				map_completed()
			if not mage:
				restore_life(2)
		intro = false
	_refresh()

func _show_damage(body: Node3D, amount: float, color: Color) -> void:
	show_floating_text(body,String.num(amount,2).trim_suffix(".0"),color)

func show_floating_text(body: Node3D, text: String, color: Color) -> void:
	var label := label_at(Vector2.ZERO, 24, color)
	label.text = text
	# Separate consecutive hits from pulsing spells on the same enemy.
	for entry in floating_labels:
		if entry.body == body:
			entry.lift += 19.0
	floating_labels.append({"label": label, "body": body, "time": 2.0, "lift": 0.0})

func aim_pointer(cursor: Vector2) -> Vector2:
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		return get_viewport().get_visible_rect().get_center()
	return cursor

func _physics_process(delta: float) -> void:
	if life <= 0 or won:
		return
	if not $Court.waypoint_active and player.position.distance_squared_to($Court.waypoint_position) <= 2.5*2.5:
		visit_waypoint()
	if $Court.map_id==$Court.CASTLE and castle_room!=$Court.Castle.room_at(player.position):
		_refresh()
	if player.cooldown < 0.35:
		pulse.hide()
	timer -= delta
	if population and not active_controller():
		population.advance(delta)
func inside_exit(point: Vector3) -> bool:
	if point.distance_to($Court.waypoint_position)<2.3:
		return true
	for road in $Court.travel_portals:
		if point.distance_to(road.position)<2.0:
			return true
	return false

func enter_portal(next := -1) -> void:
	if won or life <= 0 or not waypoint_open():
		return
	if next == -1:
		if $Court.map_id != $Court.VILLAGE:
			next = $Court.VILLAGE
		else:
			# Only random travel skips the last map. The picker allows a replay.
			var choices := waypoint_destinations()
			if choices.is_empty():
				return
			if choices.size()>1:
				choices.erase(last_map)
			next = choices.pick_random()
	if next < 0 or next > $Court.VILLAGE or not _can_waypoint_to(next):
		return
	_travel_to(next)

func enter_connected_portal(next: int) -> void:
	if won or life <= 0 or next not in $Court.connected_maps():
		return
	$Court.discover_road(next)
	_travel_to(next,$Court.map_id)

func _travel_to(next: int, road_from := -1) -> void:
	won = true
	_next_map.call_deferred(next,road_from)

func reset_zone() -> void:
	if won or life<=0 or $Court.map_id==$Court.VILLAGE:
		return
	_travel_to($Court.map_id)

func reset_all_maps() -> void:
	if won or life <= 0:
		return
	won = true
	var hero := preload("res://scripts/RunSave.gd").capture_hero($GameUI)
	if start_fresh_maps($Court.map_id,hero) != OK:
		won = false
		status.text = "Could not reset maps. Please try again."

# A fresh arrival restores only the hero, never an old position, portal or encounter.
func start_fresh_maps(map_id: int, hero: Dictionary) -> Error:
	return _reload_destination({"id":map_id, "hero":hero.hero, "carry":hero})

func _next_map(next: int, road_from: int) -> void:
	load_destination({
		"id":next, "road_from":road_from,
		"last_map":$Court.map_id if next==$Court.VILLAGE else -1
	})

func load_destination(data: Dictionary, respawning := false) -> void:
	var ui = get_node("GameUI")
	var save = preload("res://scripts/RunSave.gd")
	var inactive := zones.duplicate()
	# Only an explicit zone reset discards the current encounter.
	if respawning or data.id!=$Court.map_id:
		await population.wait_for_drops()
		inactive[$Court.map_id] = save.capture_zone(ui)
	if $Court.map_id==$Court.VILLAGE:
		data.visit_stock = ui.panels.trade.stock.duplicate()
	data.zones = inactive
	data.hero = ui.chosen_class
	data.carry = save.capture_hero(ui)
	if respawning:
		data.carry.life = max_life
	if _reload_destination(data)!=OK:
		won = false
		if inside_exit(player.position):
			player.position = $Court.spawn_points[0]
		status.text = "The next map could not load. Please try again."

func _reload_destination(data: Dictionary) -> Error:
	var tree := get_tree()
	tree.set_meta("rake_destination",data)
	var result := tree.reload_current_scene()
	if result != OK:
		tree.remove_meta("rake_destination")
	return result

func _process(delta: float) -> void:
	var ui := get_node_or_null("GameUI")
	if fps_label and ui:
		fps_label.visible = ui.show_fps
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	enemy_bar.visible = guarding and (not $Court.dungeon or player.position.distance_to(foe.position)<15) and not camera.is_position_behind(foe.global_position)
	if enemy_bar.visible:
		enemy_bar.position = camera.unproject_position(foe.global_position+Vector3.UP*2.36)-enemy_bar.size*0.5
	for entry in floating_labels.duplicate():
		entry.time -= delta
		if entry.time <= 0 or not is_instance_valid(entry.body):
			entry.label.queue_free()
			floating_labels.erase(entry)
		else:
			var screen_pos := camera.unproject_position(entry.body.global_position + Vector3.UP*2.7)
			entry.label.position = screen_pos + Vector2(-12, (entry.time-2.0)*18.0-entry.lift)

func _report_frame() -> void:
	if get_viewport().get_camera_3d() and player and foe:
		print("RAKE_READY: dungeon rendered")
