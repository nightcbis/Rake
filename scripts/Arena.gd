extends Node3D

@onready var player := $Player as CharacterBody3D
@onready var foe := $Revenant as Node3D
@onready var anim := foe.find_child("AnimationPlayer", true, false) as AnimationPlayer
const MAX_LIFE := 100.0
var life := MAX_LIFE
var enemy_life := 4
var guardian_max_life := 4
var necromancer
var mage
var rogue
var warrior
var hints: Array[Label] = []
var timer := 1.8
var status: Label
var result: Label
var pulse: MeshInstance3D
var enemy_bar: ProgressBar
var floating_labels: Array[Dictionary] = []
var extra_mobs: Array[Node3D] = []
var resume: Dictionary = {}

func _enter_tree() -> void:
	# Set the random layout before Court builds its meshes and collisions.
	if get_tree().has_meta("rake_resume"):
		resume = get_tree().get_meta("rake_resume")
		get_tree().remove_meta("rake_resume")
		$Court.map_id = resume.map_id
		$Court.map_seed = resume.map_seed
		$Court.layout_state = resume.layout_state

func active_controller():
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
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_report_frame, CONNECT_ONE_SHOT)
	for clip in ["Stride","Idle"]:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	player.strike.connect(_strike)
	player.position = $Court.spawn_points[0]
	foe.position = $Court.spawn_points[1]
	$Camera3D.position = player.position + Vector3(0,9,10)
	for i in range(3 if resume.is_empty() or resume.hero=="Druid" else 0):
		var mob := foe.duplicate() as Node3D
		add_child(mob)
		mob.position = $Court.spawn_points[i+2]
		extra_mobs.append(mob)
	pulse = $Court.ring(2.85, Color("41ffcf"), 2.5)
	pulse.hide()
	heading = label_at(Vector2(32,22), 24, Color("ffd093"))
	status = label_at(Vector2(32,58), 18, Color("cafff6"))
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
	movement.text = "WASD  Move    Space  Jump"
	var shortcuts := label_at(Vector2(890,663), 15, Color.WHITE)
	hints.assign([movement, shortcuts])
	shortcuts.text = "I  Inventory     K  Skill tree     XP  •  Seals"
	result = label_at(Vector2(0,280), 38, Color("ffe6aa"))
	result.size.x = 1280
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh()
	var ui = load("res://scripts/GameUI.gd").new()
	ui.name = "GameUI"
	add_child(ui)
	resume = {}

var heading: Label
var cleared := 0
var won := false
var guarding := true
var intro := true

func restore_life(amount: float) -> float:
	if life <= 0 or won or amount <= 0:
		return 0.0
	var before := life
	life = minf(MAX_LIFE,life+amount)
	_refresh()
	return life-before

func _refresh() -> void:
	if enemy_bar:
		enemy_bar.value = enemy_life
	var zone: int = $Court.map_id
	heading.text = "%02d   /   %s" % [zone+1,$Court.NAMES[zone].to_upper()]
	heading.modulate = Color($Court.LIGHT[zone])
	var objective := "Follow the lanterns to the next seal"
	if guarding:
		objective = "Guardian   %d / %d" % [enemy_life, guardian_max_life]
	elif cleared == 5:
		objective = "Step through the portal"
	status.text = "Health   %s / %d      •      Seals   %d / 5      •      %s" % [String.num(life,2).trim_suffix(".0"),int(MAX_LIFE),cleared,objective]
	if life <= 0 or won:
		result.text = ("Sanctum escaped" if won else "Defeated") + "    ·    Esc for menu"
		player.show()
		player.set_physics_process(false)
		pulse.hide()

func _strike() -> void:
	pulse.position = player.position + Vector3(-player.hero_model.global_basis.z.x, 0.12, -player.hero_model.global_basis.z.z) * 1.25
	pulse.show()
	if guarding and player.position.distance_to(foe.position) <= 2.85:
		hit_guardian(10)

func hit_guardian(damage: int, hp_loss := -1) -> void:
	if not guarding:
		return
	enemy_life = maxi(0, enemy_life - (maxi(1, damage / 10) if hp_loss < 0 else hp_loss))
	_show_damage(foe, damage, Color.YELLOW)
	anim.play("Fall" if enemy_life == 0 else "Stagger", 0.08)
	timer = 0.36
	if enemy_life == 0:
		guarding = false
		if not intro:
			$Court.gates[cleared].queue_free()
			cleared += 1
			if not mage:
				restore_life(2)
		intro = false
	_refresh()

func _show_damage(body: Node3D, amount: float, color: Color) -> void:
	var label := label_at(Vector2.ZERO, 24, color)
	label.text = String.num(amount,2).trim_suffix(".0")
	# Separate consecutive hits from pulsing spells on the same enemy.
	for entry in floating_labels:
		if entry.body == body:
			entry.lift += 19.0
	floating_labels.append({"label": label, "body": body, "time": 2.0, "lift": 0.0})

func _physics_process(delta: float) -> void:
	if life <= 0 or won:
		return
	$Camera3D.position = Vector3(player.position.x, 9, player.position.z+10)
	if player.cooldown < 0.35:
		pulse.hide()
	timer -= delta
	if cleared == 5:
		if player.position.distance_to($Court.exit_position) < 2.4:
			won = true
			_refresh()
		return
	if not guarding:
		var target: Vector3 = $Court.path[(cleared+1)*5]
		if player.position.distance_to(target) < 10:
			foe.position = target
			foe.show()
			enemy_life = guardian_max_life
			guarding = true
			timer = 0.5
			anim.play("Idle")
			_refresh()
		return
	if intro and player.position.z < -14:
		guarding = false
		intro = false
		foe.hide()
		_refresh()
		return
	# Classes with their own encounter controller handle enemy turns.
	if active_controller() or timer > 0:
		return
	var offset := player.position - foe.position
	offset.y = 0
	foe.rotation.y = atan2(-offset.x,-offset.z)
	if offset.length() > 1.6:
		foe.position += offset.normalized()*delta*2.3
		anim.play("Stride",0.15)
	else:
		anim.play("Strike",0.08)
		timer = 1.25
		if player.position.y < 0.7:
			life -= 1
			_show_damage(player, 1, Color.RED)
			_refresh()

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	enemy_bar.visible = guarding and not camera.is_position_behind(foe.global_position)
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
