extends "res://scripts/WeaponHUD.gd"

func _init() -> void:
	school = "WARRIOR"
	skills = preload("res://scripts/WarriorSkills.gd")
	glyph_type = preload("res://scripts/WarriorGlyph.gd")
	backdrop = Color("101b2af9")
	trim = Color("d5ac60")
	key_color = Color("1d3249")
	mouse_color = Color("373028")
	book_help = "Build Rage with Sword Strike or Battle Cry. Spend it on heavy attacks and healing."
	space_help = "Shield Block     ·     Hold to block hits and move slowly. Release to attack."
	flask_help = "Health potions restore 75% life. Rage potions restore 25% Rage. Rage starts draining 2 seconds after your last gain."

func _refresh_space() -> void:
	var raised: bool = master.hero.holding_block()
	travel_status.text = "Active" if raised else "Hold"
	travel_bar.value = travel_bar.max_value if raised else 0
	travel.modulate = Color("ffdb88") if raised else Color.WHITE

func _price(data: Dictionary) -> String:
	return "+%d Rage" % data.gain if data.has("gain") else "%d Rage" % data.cost

func _can_pay(data: Dictionary) -> bool:
	return master.rage>=data.cost

func _busy() -> bool:
	return master.hero.holding_block()

func _refresh() -> void:
	super()
	for slot in costs:
		var skill: String = master.loadout.skill_for(slot)
		if master.battle.unlocked(skill) and master.cooldowns[skill]<=0:
			costs[slot].add_theme_color_override("font_color",MINT if details[slot].has("gain") else (Color("ffbf76") if _can_pay(details[slot]) else RED))
