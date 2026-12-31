extends "res://scripts/WeaponHUD.gd"

func _init() -> void:
	school = "ROGUE"
	skills = preload("res://scripts/RogueSkills.gd")
	glyph_type = preload("res://scripts/RogueGlyph.gd")
	book_help = "Aim with the cursor. Each attack fires directly. Quick Slash and Piercing Knife are free."
	flask_help = "Dash while moving or aim while standing still. Health and mana potions each restore 75%."

func _update_space_help() -> void:
	space_help = "Dash     ·     4 m     ·     %s s cooldown     ·     %d damage per enemy passed" % [master.hero.travel_recharge(),_damage(master.dash_damage())]
