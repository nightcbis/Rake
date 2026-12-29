extends "res://scripts/WeaponHUD.gd"

func _init() -> void:
	school = "WARRIOR"
	book_action = "warrior_skills"
	skills = preload("res://scripts/WarriorSkills.gd")
	glyph_type = preload("res://scripts/WarriorGlyph.gd")
	backdrop = Color("101b2af9")
	trim = Color("d5ac60")
	key_color = Color("1d3249")
	mouse_color = Color("373028")
	book_help = "Build Rage with Sword Strike. Spend it on your five other attacks."
	space_help = "Hold to block incoming hits. Move slowly while guarding. Release to attack."
	flask_help = "1 restores 75% health. 2 restores 25% Rage. Rage drains by 5 per second, starting 2 seconds after your last gain."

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
	for key in costs:
		if master.battle.unlocked(key) and master.cooldowns[key]<=0:
			costs[key].add_theme_color_override("font_color",MINT if key=="M1" else (Color("ffbf76") if _can_pay(details[key]) else RED))
