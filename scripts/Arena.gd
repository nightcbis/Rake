extends Node3D

@onready var player := $Player as CharacterBody3D
@onready var foe := $Revenant as Node3D
@onready var anim := foe.find_child("AnimationPlayer", true, false) as AnimationPlayer
var life := 5
var enemy_life := 4
var timer := 1.8
var status: Label
var result: Label
var pulse: MeshInstance3D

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
	for clip in ["Stride","Idle"]:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	player.strike.connect(_strike)
	pulse = $Court.ring(2.85, Color("41ffcf"), 2.5)
	pulse.hide()
	label_at(Vector2(32,22), 24, Color("ffd093")).text = "RAKE    /    ASH COURT"
	status = label_at(Vector2(32,58), 18, Color("cafff6"))
	label_at(Vector2(32,662), 18, Color.WHITE).text = "WASD   Move      SPACE   Jump      F   Soul pulse      R   Restart"
	result = label_at(Vector2(0,280), 38, Color("ffe6aa"))
	result.size.x = 1280
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refresh()

func _refresh() -> void:
	status.text = "Health   %d / 5      •      Revenant   %d / 4" % [life, enemy_life]
	if life <= 0 or enemy_life <= 0:
		result.text = ("Victory" if life > 0 else "Defeated") + "    ·    R to restart"
		player.set_physics_process(false)
		pulse.hide()

func _strike() -> void:
	pulse.position = player.position + Vector3.UP*0.12
	pulse.show()
	if player.position.distance_to(foe.position) <= 2.85:
		enemy_life -= 1
		anim.play("Fall" if enemy_life == 0 else "Stagger", 0.08)
		timer = 0.36
		_refresh()

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if life <= 0 or enemy_life <= 0:
		return
	$Camera3D.position = Vector3(player.position.x, 9, player.position.z+10)
	if player.cooldown < 0.35:
		pulse.hide()
	timer -= delta
	if timer > 0:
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
			_refresh()
