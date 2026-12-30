extends Control

const NEAR_OVERHEAD := 15.0
const FAR_OVERHEAD := 39.0
const BASE_SENSITIVITY := 0.0025
const MIN_DISTANCE := 2.0
const MAX_DISTANCE := 10.0
const ZOOM_STEP := 0.65
const SHOULDER := 0.65
const PIVOT := Vector3(0,2.13,0)
# Keep a consistent screen-space gap above the hero as zoom changes.
const HEADROOM := 0.085
@onready var arena = get_parent().get_parent()
@onready var camera: Camera3D = arena.get_node("Camera3D")
var yaw := 0.0
var pitch := deg_to_rad(-13)
var focused := true
var reticle := preload("res://scripts/Crosshair.gd").new()
var overhead: bool
var distance: float
var target_distance: float

func _ready() -> void:
	name = "Crosshair"
	set_overhead(get_parent().overhead)
	add_child(reticle)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	get_window().focus_exited.connect(_focus.bind(false))
	get_window().focus_entered.connect(_focus.bind(true))
	focused = get_window().has_focus()
	_sync_mouse()

func set_overhead(enabled: bool) -> void:
	overhead = enabled
	distance = get_parent().overhead_distance if overhead else get_parent().camera_distance
	target_distance = distance
	camera.fov = 32.0 if overhead else 66.0
	_follow()
	_sync_mouse()

func _focus(value: bool) -> void:
	focused = value
	_sync_mouse()

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _sync_mouse() -> void:
	# Hiding the reticle must leave mouse capture and aiming active.
	reticle.visible = not overhead and get_parent().show_crosshair
	reticle.scale = Vector2.ONE*(get_parent().crosshair_size/100.0)
	visible = focused and not get_tree().paused and not arena.won and arena.life>0 and not Input.is_action_pressed("free_cursor")
	var mode := Input.MOUSE_MODE_CAPTURED if visible and not overhead else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode!=mode:
		Input.mouse_mode = mode

func _input(event: InputEvent) -> void:
	if get_tree().paused or arena.won or arena.life<=0 or (not overhead and not visible):
		return
	if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed() and not event.is_echo():
		if event is InputEventMouseButton and get_viewport().gui_get_hovered_control():
			return
		var step: float = event.factor if event is InputEventMouseButton and event.factor > 0 else 1.0
		if event.is_action_pressed("camera_zoom_in"):
			step = -step
		elif not event.is_action_pressed("camera_zoom_out"):
			return
		var previous := target_distance
		if overhead:
			target_distance = clampf(target_distance+step*2.0,NEAR_OVERHEAD,FAR_OVERHEAD)
			get_parent().overhead_distance = target_distance
		else:
			target_distance = clampf(target_distance+step*ZOOM_STEP,MIN_DISTANCE,MAX_DISTANCE)
			get_parent().camera_distance = target_distance
		if target_distance!=previous:
			if get_parent().save_controls()!=OK:
				push_warning("Could not save camera zoom.")
		get_viewport().set_input_as_handled()
	elif not overhead and event is InputEventMouseMotion:
		var sensitivity: float = BASE_SENSITIVITY*get_parent().mouse_sensitivity/100.0
		yaw = wrapf(yaw-event.screen_relative.x*sensitivity,-PI,PI)
		pitch = clampf(pitch-event.screen_relative.y*sensitivity,deg_to_rad(-65),deg_to_rad(13))
		_follow()

func _process(delta: float) -> void:
	_sync_mouse()
	if not get_tree().paused:
		distance = lerpf(distance,target_distance,1.0-exp(-14.0*delta))
		_follow()

func _follow() -> void:
	if overhead:
		camera.rotation_degrees = Vector3(-52,45,0)
		var feet: Vector3 = arena.player.position.slide(Vector3.UP)
		camera.position = feet+camera.basis.z*distance-camera.basis.y*(distance*0.052)
		return
	# Limit upward tilt when pulled back so the camera stays above the floor.
	var max_pitch := asin(minf(1.0,(PIVOT.y-0.25)/distance))+atan(HEADROOM)
	camera.rotation = Vector3(minf(pitch,max_pitch),yaw,0)
	camera.position = arena.player.position+PIVOT+ (camera.basis.z+camera.basis.y*HEADROOM)*distance+camera.basis.x*SHOULDER
