extends "res://scripts/ClassHUD.gd"

const Glyph = preload("res://scripts/CasterGlyph.gd")
const HUES := [Color("f6dbab"),Color("ff8097"),Color("bded72"),Color("74f1d0")]
var prompt: Label
var army: Label

func _ready() -> void:
	school = "NECROMANCER"
	backdrop = Color("101e23fa")
	trim = Color("79b69c")
	key_color = Color("1b3338")
	mouse_color = Color("302736")
	_build_dock("Spells")
	for i in DOCK_KEYS.size():
		var key: String = DOCK_KEYS[i]
		var spell: Array = master.BOOK[key]
		var hue: Color = HUES[i%4]
		_add_slot(key,spell[0],hue,Glyph.new(key,hue),master.dock_cast.bind(key))
		buttons[key].tooltip_text = _description(key)
	var counters := _panel(self,Rect2(290,526,335,46),backdrop,trim)
	_meter(14,6,137,MINT,counters)
	_place(counters,Glyph.new("Q",HUES[0]),Rect2(163,6,34,34))
	army = _label(counters,"",Rect2(201,1,132,44),15,LIGHT)
	prompt = _label(self,"",Rect2(285,487,580,36),18,LIGHT,true)
	prompt.add_theme_constant_override("outline_size",6)
	prompt.add_theme_color_override("font_outline_color",Color("071218"))
	_refresh()

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _ability_name(key: String) -> String:
	return Bindings.slot_label(key)+"   ·   "+master.BOOK[key][0]

func _description(key: String) -> String:
	if key=="M1":
		var damage: int = master.hero.bag.hit_damage(master.spear_damage(),master.battle.hp_scale)
		return "Pierce enemies for %d damage each.\nFree to cast. 400 ms cooldown." % (damage*master.battle.hp_scale)
	if key=="M2":
		return "Drain an enemy to restore %d health.\nAim at its head, body or feet." % master.drain_healing()
	return master.BOOK[key][2]

func _update_details() -> void:
	for key in ["M1","M2"]:
		buttons[key].tooltip_text = _description(key)

func _refresh() -> void:
	_refresh_resources()
	stats[2].text = "Souls   %d / 100" % master.souls
	bars[2].value = master.souls
	army.text = "Skeletons  %d / %d" % [master.battle.allies.size(),master.capacity()]
	prompt.text = master.message if master.message_time>0 else ""
	for key in buttons:
		var b: Button = buttons[key]
		var cost: Label = costs[key]
		var mana: int = master.mana_cost(key)
		var hue := STEEL
		if not master.battle.unlocked(key):
			cost.text = "Lv %d" % master.battle.level_for(key)
			hue = GOLD
			b.disabled = true
			timers[key].value = 0
		elif key=="M1":
			b.disabled = master.spear_cooldown>0
			cost.text = "Free"
			timers[key].value = 1.0-master.spear_cooldown/master.SPEAR_COOLDOWN
		elif key=="T":
			b.disabled = master.souls<100 or master.lich_time>0
			cost.text = "%.1f s" % master.lich_time if master.lich_time>0 else ("100 souls" if b.disabled else "Ready")
			hue = MINT
			timers[key].value = master.lich_time/15.0 if master.lich_time>0 else master.souls/100.0
		else:
			var full: bool = key=="Q" and master.battle.allies.size()>=master.capacity()
			b.disabled = not master.ui.can_pay(mana) or full
			cost.text = "Full" if full else (master.ui.cost_label(mana) if mana>0 else "Free")
			hue = RED if b.disabled else STEEL
			timers[key].value = 0 if b.disabled else 1
		b.modulate = Color("acb3bc") if b.disabled else Color.WHITE
		cost.add_theme_color_override("font_color",hue)

func _book(panel: Panel) -> void:
	_label(panel,"Aim with the cursor. Each key or mouse button casts immediately.",Rect2(287,51,701,34),16,MUTED)
	for key in master.BOOK:
		var info: Array = master.BOOK[key]
		var mana: int = master.mana_cost(key)
		var cost: String = "100 souls" if key=="T" else (master.ui.cost_label(mana) if mana else "Free")
		var hue: Color = icons[key].tint
		_book_row(panel,key,Glyph.new(key,hue),hue,info[0],cost,_description(key))
	var mist := "%s    ·    Lv %d     Mist Form     ·     %d m     ·     %d s cooldown" % [
		Bindings.label("special_ability"),master.battle.level_for("Space"),master.hero.TRAVEL_RANGE,master.hero.TRAVEL_COOLDOWN]
	_label(panel,mist,Rect2(34,495,1070,35),18,GOLD)
	_label(panel,"Pick up green souls and wound guardians to charge Lich Form. Press %s to spend talent points." % Bindings.label("talents"),Rect2(34,538,1080,31),16,LIGHT)
