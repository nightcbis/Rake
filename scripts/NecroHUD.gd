extends "res://scripts/ClassHUD.gd"

const HUES := [Color("f6dbab"),Color("ff8097"),Color("bded72"),Color("74f1d0")]
var buttons: Array[Button] = []
var prompt: Label
var costs: Array[Label] = []
var secondary: Label
var notice: Label

func _ready() -> void:
	school = "NECROMANCER"
	book_action = "necro_grimoire"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	dock = _panel(self, Rect2(48,579,1184,125))
	_resources()
	for i in 4:
		var key := "QERT".substr(i,1)
		var spell: Array = master.BOOK[key]
		var b := _button(dock,"",Rect2(235+i*179,14,170,66),HUES[i],master.dock_cast.bind(key))
		b.tooltip_text = spell[2]
		_label(b,key,Rect2(13,2,34,29),20,HUES[i])
		costs.append(_label(b,"",Rect2(63,4,103,24),14,MUTED,true))
		_label(b,spell[0],Rect2(3,30,164,29),16,LIGHT,true)
		buttons.append(b)
	_label(dock,"MOUSE 1     Bone Spear",Rect2(237,84,310,31),15,HUES[0],true)
	secondary = _label(dock,"MOUSE 2     Blood Drain   ·   9 MP",Rect2(565,84,374,31),15,HUES[1],true)
	_meter(971,16,189,MINT)
	notice = _label(dock,"",Rect2(971,59,189,42),16,GOLD)
	prompt = _label(self,"",Rect2(315,530,650,40),18,LIGHT,true)
	prompt.add_theme_constant_override("outline_size",7)
	prompt.add_theme_color_override("font_outline_color",Color("071218"))
	for i in 3:
		_button(self,["X   Spells","K   Talents","I   Bag"][i],_shortcut_rect(i),LIGHT,toggle.bind(["Spells","Talents","Bag"][i]),15)
	_refresh()

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _ability_name(key: String) -> String:
	return key+"   ·   "+master.BOOK[key][0]

func _refresh() -> void:
	var ui = master.ui
	_refresh_resources()
	stats[2].text = "Souls     %d / 100" % master.souls
	bars[2].value = master.souls
	notice.text = "Skeletons     %d / %d" % [master.battle.allies.size(),master.capacity()]
	if master.battle.unlocked("M2"):
		secondary.modulate = Color.WHITE
		secondary.text = "MOUSE 2     Blood Drain   ·   %d MP" % (0 if master.lich_time > 0 else master.BOOK["M2"][1])
	else:
		secondary.modulate = Color("acb3bc")
		secondary.text = "MOUSE 2     Blood Drain   ·   Lv %d" % master.battle.level_for("M2")
	prompt.text = master.message if master.message_time > 0 else ""
	for i in 4:
		var key := "QERT".substr(i,1)
		var mana: int = master.BOOK[key][1] if master.lich_time <= 0 else 0
		if not master.battle.unlocked(key):
			costs[i].text = "Lv %d" % master.battle.level_for(key)
			buttons[i].disabled = true
		elif key == "T":
			costs[i].text = "%.1f s" % master.lich_time if master.lich_time>0 else ("Ready" if master.souls==100 else "100 souls")
			buttons[i].disabled = master.souls < 100 or master.lich_time > 0
		else:
			costs[i].text = "%d MP" % mana
			buttons[i].disabled = ui.mana < mana or (key=="Q" and master.battle.allies.size()>=master.capacity())
		buttons[i].modulate = Color("acb3bc") if buttons[i].disabled else Color.WHITE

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
		_label(row,info[2],Rect2(98,47,425,55),15,MUTED)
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
