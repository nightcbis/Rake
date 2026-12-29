extends "res://scripts/ClassHUD.gd"

const Glyph = preload("res://scripts/CasterGlyph.gd")
const HUES := [Color("f6dbab"),Color("ff8097"),Color("bded72"),Color("74f1d0")]
var prompt: Label
var army: Label

func _ready() -> void:
	school = "NECROMANCER"
	book_action = "necro_grimoire"
	backdrop = Color("101e23fa")
	trim = Color("79b69c")
	key_color = Color("1b3338")
	mouse_color = Color("302736")
	_build_dock("X   Spells")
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
	return key+"   ·   "+master.BOOK[key][0]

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
		var mana: int = 0 if master.lich_time>0 else master.BOOK[key][1]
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
			b.disabled = master.ui.mana<mana or full
			cost.text = "Full" if full else ("%d MP" % mana if mana>0 else "Free")
			hue = RED if b.disabled else STEEL
			timers[key].value = 0 if b.disabled else 1
		b.modulate = Color("acb3bc") if b.disabled else Color.WHITE
		cost.add_theme_color_override("font_color",hue)

func _book(panel: Panel) -> void:
	_label(panel,"Aim with the cursor. Each key or mouse button casts immediately.",Rect2(307,55,760,28),16,MUTED)
	var i := 0
	for key in master.BOOK:
		var info: Array = master.BOOK[key]
		var cost := "100 souls" if key=="T" else ("%d MP" % info[1] if info[1] else "Free")
		var row := _panel(panel,Rect2(32+540*(i%2),109+(i/2)*126,528,115),Color("19262e"),Color("2d3e42"))
		var hue: Color = HUES[i] if i<4 else HUES[i-4]
		var badge := _panel(row,Rect2(17,26,62,62),hue.darkened(0.82),hue.darkened(0.4))
		_label(badge,key,Rect2(0,0,62,62),22,hue,true)
		_label(row,info[0],Rect2(98,12,270,33),20,LIGHT if master.battle.unlocked(key) else MUTED)
		_label(row,"Lv %d" % master.battle.level_for(key),Rect2(17,89,62,20),13,GOLD,true)
		_label(row,cost,Rect2(391,13,129,30),16,GOLD,true)
		_label(row,_description(key),Rect2(98,47,425,55),15,MUTED)
		i += 1
	_label(panel,"M1    Left click          M2    Right click          Space    Mist Form   ·   Lv %d" % master.battle.level_for("Space"),Rect2(34,499,880,33),18,MINT)
	_label(panel,"Pick up green souls and wound guardians to charge Lich Form. Press K to spend talent points.",Rect2(34,541,1090,28),16,LIGHT)

func _tree(panel: Panel) -> void:
	_label(panel,"%d unspent    •    Start with one point and earn one per seal." % master.points(),Rect2(297,55,673,30),17,GOLD)
	for branch in 3:
		var x := 34+branch*359
		var hue: Color = [HUES[0],HUES[1],HUES[2]][branch]
		_label(panel,master.BRANCHES[branch],Rect2(x,96,342,46),22,hue,true)
		for tier in 3:
			var idx := branch*3+tier
			var data: Array = master.TRAITS[idx]
			var owned: bool = master.knows(data[0])
			var locked: bool = tier > 0 and not master.knows(master.TRAITS[idx-1][0])
			var y := 148+tier*136
			var b := _button(panel,"",Rect2(x,y,342,121),hue,_learn.bind(idx))
			b.disabled = locked or owned or master.points() == 0
			if owned:
				b.add_theme_stylebox_override("disabled",_style(Color("1d3935"),MINT))
			var title: String = data[0] + ("   ✓" if owned else "")
			_label(b,title,Rect2(4,8,334,30),19,hue if not locked else MUTED,true)
			_label(b,data[1],Rect2(5,37,332,76),16,LIGHT if not locked else MUTED,true)
	_label(panel,"Learn talents from top to bottom. Your choices last for this run.",Rect2(34,553,1066,28),16,MUTED,true)

func _learn(index: int) -> void:
	master.learn(index)
	close()
	toggle("Talents")
