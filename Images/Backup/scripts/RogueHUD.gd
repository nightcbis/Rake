extends "res://scripts/WeaponHUD.gd"

func _init() -> void:
	school = "ROGUE"
	book_action = "rogue_skills"
	skills = preload("res://scripts/RogueSkills.gd")
	glyph_type = preload("res://scripts/RogueGlyph.gd")
	book_help = "Aim with the cursor. Each attack fires directly. Both mouse attacks are free."
	flask_help = "Dash with WASD or aim while standing still. Use 1 for health and 2 for mana. Each flask restores 25%."

func _update_space_help() -> void:
	space_help = "Dash     ·     4 m     ·     2 s cooldown     ·     %d damage per enemy passed" % master.dash_damage()
