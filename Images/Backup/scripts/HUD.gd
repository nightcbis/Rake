extends CanvasLayer

@onready var player = $"/root/AshCourt/Player"
@onready var health_globe = $HUD/HealthGlobe
@onready var mana_globe = $HUD/ManaGlobe
@onready var xp_bar = $HUD/XPBar
@onready var skill_slots = [$HUD/Skill1, $HUD/Skill2, $HUD/Skill3, $HUD/Skill4]

var player_health := 100
var player_max_health := 100
var player_mana := 50
var player_max_mana := 50
var player_xp := 0
var player_level := 1

func _ready() -> void:
	# Initialize HUD elements
	update_hud()

func update_hud() -> void:
	# Update health globe
	var health_ratio = float(player_health) / player_max_health
	health_globe.modulate.a = health_ratio
	
	# Update mana globe
	var mana_ratio = float(player_mana) / player_max_mana
	mana_globe.modulate.a = mana_ratio
	
	# Update XP bar
	xp_bar.value = player_xp
	xp_bar.max_value = player_level * 100
	
	# Update skill slots (empty for now)
	for i in range(skill_slots.size()):
		if skill_slots[i].has_node("SkillIcon"):
			skill_slots[i].get_node("SkillIcon").texture = null

func set_player_stats(health: int, max_health: int, mana: int, max_mana: int, xp: int, level: int) -> void:
	player_health = health
	player_max_health = max_health
	player_mana = mana
	player_max_mana = max_mana
	player_xp = xp
	player_level = level
	update_hud()

func set_skill_slot(slot_index: int, skill_name: String, skill_texture: Texture2D) -> void:
	if slot_index >= 0 and slot_index < skill_slots.size():
		var skill_icon = skill_slots[slot_index].get_node("SkillIcon")
		skill_icon.texture = skill_texture
		skill_icon.tooltip_text = skill_name

func _process(delta: float) -> void:
	# Update HUD with current player stats
	if player != null:
		# This would normally get real player stats from the player node
		# For now we're just showing placeholder values
		pass