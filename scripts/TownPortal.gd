extends Node3D

const Save = preload("res://scripts/RunSave.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const Village = preload("res://scripts/Village.gd")
const CAST_TIME := 2.0
const TINT := Color("58cdff")
const SIZE := Vector2(1.95,2.7)

var ui
@onready var arena = get_parent()
@onready var court = arena.get_node("Court")
@onready var hero = arena.player
var remaining := 0.0
var cast_origin: Vector3
var return_map := {}
var visit_stock: Variant
var vortex: MeshInstance3D
var hint: Label
var cast_bar: ProgressBar
var countdown: Label
var circle: MeshInstance3D

func _init(game_ui) -> void:
	name = "TownPortal"
	ui = game_ui

func _ready() -> void:
	# Resolve the final cast tick after this frame's incoming attacks.
	process_physics_priority = 10
	set_process(false)
	set_physics_process(false)
	return_map = arena.destination.get("return_map",{})
	if in_town():
		if not return_map.is_empty():
			hero.position = Village.RETURN_PORTAL + Vector3(-2.6,0,0.65)
			_open(Village.RETURN_PORTAL,court.NAMES[return_map.map_id])
		return
	visit_stock = arena.destination.get("visit_stock",arena.resume.get("visit_stock"))
	arena.player_damaged.connect(_interrupt)
	hero.skill_used.connect(_interrupt)
	cast_bar = ProgressBar.new()
	cast_bar.name = "TownPortalCast"
	cast_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cast_bar.show_percentage = false
	cast_bar.max_value = CAST_TIME
	cast_bar.step = 0.0
	cast_bar.add_theme_stylebox_override("background",Style.box(Style.INK,Style.GOLD,6))
	cast_bar.add_theme_stylebox_override("fill",Style.box(Color("184e76"),TINT,6))
	Style.place(ui,cast_bar,Rect2(533,410,214,28))
	countdown = Style.label(cast_bar,"",Rect2(Vector2.ZERO,cast_bar.size),15,Style.IVORY)
	cast_bar.hide()

func in_town() -> bool:
	return court.map_id == court.VILLAGE

func cast() -> void:
	if in_town() or remaining>0 or arena.won or arena.life<=0 or get_tree().paused:
		return
	remaining = CAST_TIME
	cast_origin = hero.position
	ui.request_autosave()
	set_physics_process(true)
	if not circle:
		circle = court.ring(0.9,TINT,1.8)
		circle.reparent(hero,false)
		circle.position = Vector3.UP*0.06
	circle.show()
	cast_bar.show()
	_update_cast()

func _update_cast() -> void:
	cast_bar.value = CAST_TIME-remaining
	countdown.text = "Town portal   %.1f s" % remaining
	circle.scale = Vector3.ONE*(0.5+0.65*cast_bar.ratio)

func _end_cast() -> void:
	remaining = 0.0
	set_physics_process(false)
	circle.hide()
	cast_bar.hide()

func _interrupt() -> void:
	if remaining>0:
		_end_cast()
		arena.show_floating_text(hero,"Interrupted",Style.GOLD)

func _physics_process(delta: float) -> void:
	if remaining<=0 or arena.won:
		return
	# Ignore vertical floor corrections and turning to aim.
	var moved: Vector3 = (hero.position-cast_origin).slide(Vector3.UP)
	if moved.length_squared()>0.000001 or hero.travel_time>0 or hero.holding_block():
		_interrupt()
		return
	remaining -= delta
	if remaining>0.00001:
		_update_cast()
		return
	_end_cast()
	var forward: Vector3 = -hero.hero_model.global_basis.z.slide(Vector3.UP).normalized()
	# Try closer ground and then fan out if the hero faces a wall or a gate.
	for angle in [0,30,-30,60,-60,90,-90,135,-135,180]:
		var direction := forward.rotated(Vector3.UP,deg_to_rad(angle))
		for distance in [2.4,1.65,1.1]:
			var spot: Vector3 = hero.position.slide(Vector3.UP)+direction*distance
			if court.walkable(spot) and not arena.inside_exit(spot) and arena.population.can_cross(hero.position,spot):
				_open(spot,court.NAMES[court.VILLAGE])
				return
	arena.show_floating_text(hero,"No room for a portal",Style.GOLD)

func _open(spot: Vector3, destination: String) -> void:
	position = spot
	if not vortex:
		vortex = court.portal_surface(SIZE,TINT)
		add_child(vortex)
		vortex.position = Vector3.UP*1.12
		var ring := court.ring(0.74,TINT,1.5) as MeshInstance3D
		ring.reparent(self,false)
		ring.position.y = 0.045
		hint = Style.label(ui,destination,Rect2(0,0,180,28),15,Style.IVORY)
		hint.add_theme_stylebox_override("normal",Style.box(Style.INK,TINT,5))
	_update_view()
	set_process(true)

func _process(_delta: float) -> void:
	_update_view()

func _update_view() -> void:
	var camera := get_viewport().get_camera_3d()
	vortex.global_basis = camera.global_basis
	hint.visible = not camera.is_position_behind(vortex.global_position)
	if hint.visible:
		var top := vortex.global_position+camera.global_basis.y*SIZE.y*0.44
		hint.position = camera.unproject_position(top)-Vector2(hint.size.x*0.5,hint.size.y+4)

func interact(pointer: Vector2) -> bool:
	if not vortex or not hint.visible:
		return false
	# Use the same camera-facing ellipse for the hit test and the rendered portal.
	var camera := get_viewport().get_camera_3d()
	var center := vortex.global_position
	var plane := Plane(vortex.global_basis.z,center)
	var hit = plane.intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer))
	if hit==null:
		return false
	var local := vortex.to_local(hit)
	if (Vector2(local.x,local.y)/SIZE).length()>0.46 and not hint.get_global_rect().has_point(pointer):
		return false
	arena.won = true
	_transfer.call_deferred()
	return true

func _transfer() -> void:
	if in_town():
		# Carry any changes made in town back into the original encounter.
		var resumed := return_map.merged(Save.capture_hero(ui),true)
		resumed.from_town = true
		arena.load_destination(resumed,true)
		return
	# Only this temporary village visit owns the return trip. A waypoint trip
	# or a return to the menu discards the return trip. Kills are already credited.
	await arena.population.wait_for_drops()
	var snapshot := Save.capture(ui)
	snapshot.position = position
	snapshot.velocity = Vector3.ZERO
	snapshot.travel_time = 0.0
	arena.load_destination({
		"id":court.VILLAGE, "hero":ui.chosen_class, "carry":Save.capture_hero(ui),
		"last_map":court.map_id, "return_map":snapshot, "visit_stock":visit_stock
	})
