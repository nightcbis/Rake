extends "res://scripts/SkillHUD.gd"

const Glyph = preload("res://scripts/CasterGlyph.gd")
const Skills = preload("res://scripts/NecroSkills.gd")
var prompt: Label
var army: Label

func _ready() -> void:
	school = "NECROMANCER"
	backdrop = Color("101e23fa")
	trim = Color("79b69c")
	key_color = Color("1b3338")
	mouse_color = Color("302736")
	_build_dock("Spells")
	for slot in DOCK_KEYS:
		var skill: String = master.loadout.skill_for(slot)
		var icon := _make_icon(skill)
		_add_slot(slot,master.loadout.catalog[skill].title,icon.tint,icon,master.dock_cast.bind(slot))
	_update_details()
	var counters := _panel(self,Rect2(290,526,335,46),backdrop,trim)
	_meter(14,6,137,MINT,counters)
	_place(counters,_make_icon("Q"),Rect2(163,6,34,34))
	army = _label(counters,"",Rect2(201,1,132,44),15,LIGHT)
	prompt = _label(self,"",Rect2(285,487,580,36),18,LIGHT,true)
	prompt.add_theme_constant_override("outline_size",6)
	prompt.add_theme_color_override("font_outline_color",Color("071218"))
	_refresh()

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _ability_name(key: String) -> String:
	return _skill_label(key)+"   ·   "+master.loadout.catalog[key].title

func _make_icon(key: String, _from_book := false) -> Control:
	return Glyph.new(key,Color(master.loadout.catalog[key].tint))

func _description(key: String) -> String:
	if key=="M1":
		var damage := _damage(master.spear_damage())
		var count := 3 if master.hero.bag.skill_modifier("Necromancer","Bone Spear")=="triple_spear" else 1
		var duration := _cooldown_seconds(master.hero.passives.gems.cooldown(Skills.BOOK.M1.cooldown))
		return "%d piercing spear%s for %d damage each.\nFree to cast. %d ms cooldown." % [count,"s" if count>1 else "",damage,roundi(duration*1000)]
	if key=="M2":
		return "Drain an enemy to restore %d health.\nAim at its head, body or feet." % master.drain_healing()
	if key=="Q" and master.has_union_bonus():
		var bonus: int = master.hero.bag.skill_bonus("Necromancer","Raise Skeleton")
		return "Raise a skeleton with +%d%% damage.\nMaximum %d skeletons, or %d in Lich Form." % [bonus,master.capacity(false),master.capacity(true)]
	if key=="T":
		return "Cast freely and raise nearby dead for 15 seconds.\nCommand up to %d skeletons." % master.capacity(true)
	if key=="R" and master.hero.bag.skill_modifier("Necromancer","Plague Storm")=="storm_follow":
		return "A cloud follows you for %.1f s, leaving\na trail of plague." % master.storm_duration()
	if key=="E" and master.hero.bag.skill_modifier("Necromancer","Corpse Explosion")=="corpse_chain":
		return "Blast enemies within %.1f m. Kills ignite\nthe nearest corpse within 6 m." % master.blast_radius()
	return Skills.describe(key,master.battle.hp_scale,int(master.hero.bag.bonus("damage")))

func _update_details() -> void:
	super()
	for slot in buttons:
		var skill: String = master.loadout.skill_for(slot)
		var data: Dictionary = master.loadout.catalog[skill]
		_set_skill(slot,data.title,skill,Color(data.tint),_description(skill))

func _refresh() -> void:
	_refresh_resources()
	stats[2].text = "Souls   %d / 100" % master.souls
	bars[2].value = master.souls
	var limit: int = master.capacity()
	army.text = "Skeletons  %d / %d" % [master.battle.allies.size(),limit]
	prompt.text = master.message if master.message_time>0 else ""
	for slot in buttons:
		var key: String = master.loadout.skill_for(slot)
		var b: Button = buttons[slot]
		var cost: Label = costs[slot]
		var mana: int = master.mana_cost(key)
		var data: Dictionary = master.loadout.catalog[key]
		var remaining: float = master.cooldowns[key]
		var hue := STEEL
		if not master.battle.unlocked(key):
			cost.text = "Lv %d" % master.battle.level_for(key)
			hue = GOLD
			b.disabled = true
			timers[slot].value = 0
		elif remaining>0:
			b.disabled = true
			cost.text = "Free" if key=="M1" else "%.1f s" % (ceilf(_cooldown_seconds(remaining)*10)/10)
			hue = STEEL if key=="M1" else GOLD
			timers[slot].value = 1.0-remaining/master.hero.passives.gems.cooldown(data.cooldown)
		elif key=="T":
			b.disabled = master.souls<100 or master.lich_time>0
			cost.text = "%.1f s" % master.lich_time if master.lich_time>0 else ("100 souls" if b.disabled else "Ready")
			hue = MINT
			timers[slot].value = master.lich_time/15.0 if master.lich_time>0 else master.souls/100.0
		else:
			var full: bool = key in ["Q","Archer"] and master.battle.allies.size()>=limit
			var missing: bool = key=="Pact" and master.battle.allies.is_empty()
			b.disabled = not master.ui.can_pay(mana) or full or missing or master.souls<data.get("souls",0)
			cost.text = "Full" if full else ("No ally" if missing else _price(data,mana))
			hue = RED if b.disabled else STEEL
			timers[slot].value = 0 if b.disabled else 1
		b.modulate = Color("acb3bc") if b.disabled else Color.WHITE
		cost.add_theme_color_override("font_color",hue)

func _price(data: Dictionary, mana: int) -> String:
	if data.has("souls"):
		return "%d souls" % data.souls
	return master.ui.cost_label(mana) if mana>0 else "Free"

func _book(panel: Panel) -> void:
	var mist := "Mist Form     ·     %d m     ·     %s s cooldown" % [master.hero.TRAVEL_RANGE,master.hero.travel_recharge()]
	var hint := "Collect green souls and wound guardians to fuel Soul Tap and Lich Form."
	var content := _book_body(panel,"Raise skeletons, spread plague and draw power from the fallen.",mist,hint)
	for key in master.loadout.catalog:
		var info: Dictionary = master.loadout.catalog[key]
		var mana: int = master.mana_cost(key)
		var cost := _price(info,mana)
		if info.has("cooldown") and key!="M1":
			cost += "  ·  %s s" % String.num(_cooldown_seconds(master.hero.passives.gems.cooldown(info.cooldown)),3)
		var icon := _make_icon(key)
		_book_row(content,key,icon,icon.tint,info.title,cost,_description(key))
	_refresh_book_status()
