extends "res://scripts/ClassHUD.gd"

const Catalog = preload("res://scripts/SpellCatalog.gd")
const Glyph = preload("res://scripts/ElementGlyph.gd")
const Preview = preload("res://scripts/SpellPreview.gd")
const FX = preload("res://scripts/SpellEffects.gd")
var slots: Array[Button] = []
var slot_order: Array[Label] = []
var summary: Label
var cost: Label
var recipe: Label
var help: Label
var status: Label
var notice: Label
var last_chain := "!"
var last_level := 0
var selected := "Fireball"
var detail: Control
var rows := {}

func _glyph(parent: Control, element: int, x: int, y: int, diameter: int) -> void:
	var icon := Glyph.new()
	icon.element = element
	_place(parent,icon,Rect2(x,y,diameter,diameter))

func _ready() -> void:
	layer = 15
	school = "MAGE"
	book_action = "mage_book"
	process_mode = Node.PROCESS_MODE_ALWAYS
	dock = _panel(self, Rect2(48,579,1184,125))
	_resources()
	for i in 4:
		var key := Catalog.KEYS.substr(i,1)
		var hue: Color = Catalog.COLORS[i]
		var b := _button(dock,"",Rect2(234+122*i,13,113,99),hue,master.prepare.bind(key))
		slots.append(b)
		_label(b,key,Rect2(11,5,21,25),18,hue)
		_glyph(b,i,31,11,52)
		_label(b,Catalog.ELEMENTS[i],Rect2(0,63,113,27),16,LIGHT,true)
		slot_order.append(_label(b,"",Rect2(73,5,34,26),13,GOLD,true))
	recipe = _label(dock,"",Rect2(740,11,390,25),15,GOLD)
	summary = _label(dock,"",Rect2(739,36,284,37),23,LIGHT)
	cost = _label(dock,"",Rect2(1011,42,154,29),16,MUTED,true)
	help = _label(dock,"",Rect2(740,79,428,27),15,MUTED)
	status = _label(self,"",Rect2(32,87,850,28),16,GOLD)
	notice = _label(self,"",Rect2(315,530,650,40),18,LIGHT,true)
	for label in [status,notice]:
		label.add_theme_constant_override("outline_size",6)
		label.add_theme_color_override("font_outline_color",Color("08151a"))
	for i in 3:
		_button(self,["X   Spells","K   Talents","I   Bag"][i],_shortcut_rect(i),LIGHT,toggle.bind(["Spells","Talents","Bag"][i]),15)
	_refresh()

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_refresh()

func _ability_name(key: String) -> String:
	return Catalog.SPELLS[key]["keys"][0]+"   ·   "+key

func _usable_rune(key: String, chain: String) -> bool:
	if chain.length()==1:
		return master.unlocked(Catalog.for_chain(chain+key))
	for spell in Catalog.SPELLS:
		if master.unlocked(spell):
			for pair in Catalog.SPELLS[spell]["keys"]:
				if pair.begins_with(key):
					return true
	return false

func _refresh() -> void:
	var ui = master.ui
	_refresh_resources()
	status.text = ""
	if master.blocks > 0 and is_instance_valid(master.ward):
		var seconds := ceili(master.ward.lifetime-master.ward.age)
		status.text = "Earth Shield    •    %d s    •    %d hit%s left" % [seconds,master.blocks,"s" if master.blocks>1 else ""]
	if master.fire_time()>0:
		if not status.text.is_empty():
			status.text += "     |     "
		status.text += "Fire Shield    •    %d s    •    −50%% damage" % ceili(master.fire_time())
	notice.text = master.message if master.message_time>0 else ""
	var chain: String = master.chain
	if chain != last_chain or master.battle.level != last_level:
		last_level = master.battle.level
		last_chain = chain
		for i in 4:
			var key := Catalog.KEYS.substr(i,1)
			var hue: Color = Catalog.COLORS[i]
			var active := key in chain
			slots[i].modulate = Color.WHITE if active or _usable_rune(key,chain) else Color("838c99")
			var bg := hue.darkened(0.73) if active else Color("1d2b33")
			slots[i].add_theme_stylebox_override("normal",_style(bg,hue if active else hue.darkened(0.6)))
			slot_order[i].text = ("1·2" if chain==key+key else str(chain.find(key)+1)) if active else ""
	cost.text = ""
	if chain.is_empty():
		recipe.text = "MOUSE 1     ·     FREE"
		summary.text = "Arcane Bolt"
		help.text = "Q → Q   Fireball       X   All spell recipes"
	elif master.prepared_spell.is_empty():
		recipe.text = chain + "    →    ?"
		summary.text = "Choose the second"
		help.text = "Repeat or mix        Mouse 2   Clear"
	else:
		recipe.text = "    →    ".join(chain.split(""))
		summary.text = master.prepared_spell
		help.text = "Mouse 1   Cast        Mouse 2   Clear"
		var data: Dictionary = Catalog.SPELLS[master.prepared_spell]
		var learned: bool = master.unlocked(master.prepared_spell)
		cost.text = "%d MP" % data.mana if learned else "Level %d" % master.battle.level_for(master.prepared_spell)
		cost.add_theme_color_override("font_color",MINT if learned and ui.mana>=data.mana else Color("ff9c89"))
		if not learned:
			help.text = "Locked        Mouse 2   Clear"

func _book(panel: Panel) -> void:
	_label(panel,"M1   Arcane Bolt or cast prepared pair        M2   Clear        Space   Blink · Lv %d" % master.battle.level_for("Space"),Rect2(308,52,674,32),16,MUTED)
	rows.clear()
	if not master.prepared_spell.is_empty():
		selected = master.prepared_spell
	var i := 0
	for spell in Catalog.UNLOCKS:
		if spell=="Space":
			continue
		var data: Dictionary = Catalog.SPELLS[spell]
		var hue: Color = Catalog.COLORS[data.element]
		var b := _button(panel,"",Rect2(30,102+i*39.5,330,37),hue,_select.bind(panel,spell))
		rows[spell] = b
		_glyph(b,data.element,8,3,30)
		_label(b,spell,Rect2(52,0,181,37),16,LIGHT if master.unlocked(spell) else MUTED)
		_label(b,data["keys"][0] if master.unlocked(spell) else "Lv %d" % master.battle.level_for(spell),Rect2(240,0,83,37),14,hue,true)
		i += 1
	_select(panel,selected)

func _paragraph(parent: Control, text: String, rect: Rect2, color: Color) -> void:
	var label := _label(parent,"",rect,16,color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size = rect.size
	label.text = text

func _select(panel: Panel, spell: String) -> void:
	if is_instance_valid(detail):
		detail.hide()
		detail.queue_free()
	selected = spell
	var info := Catalog.stats(spell,master.levels)
	var hue: Color = Catalog.COLORS[info.element]
	for id in rows:
		var edge: Color = Catalog.COLORS[Catalog.SPELLS[id].element]
		var chosen: bool = id==spell
		rows[id].add_theme_stylebox_override("normal",_style(edge.darkened(0.8) if chosen else Color("17242b"),edge if chosen else EDGE.darkened(0.26)))
	detail = _panel(panel,Rect2(378,104,727,467),Color("16232c"),EDGE)
	_label(detail,spell,Rect2(23,11,360,41),27,hue)
	_label(detail,"%d MP" % info.mana,Rect2(596,14,106,38),19,GOLD,true)
	var recipes := PackedStringArray()
	for keys in info["keys"]:
		recipes.append(" → ".join(keys.split("")))
	_label(detail,"     /     ".join(recipes),Rect2(24,55,383,30),18,LIGHT)
	var unlock := "Available"
	if not master.unlocked(spell):
		unlock = "Unlocks at level %d" % master.battle.level_for(spell)
	elif spell in Catalog.MASTERY and master.levels[info.element]==2:
		unlock = "Mastered"
	elif spell not in Catalog.MASTERY and master.levels[info.element]>0:
		unlock = "%s I active" % Catalog.ELEMENTS[info.element]
	_label(detail,unlock,Rect2(456,54,252,31),15,MINT if master.unlocked(spell) else GOLD,true)
	var canvas := _panel(detail,Rect2(23,98,352,208),Color("09141d"),hue.darkened(0.61))
	var preview := Preview.new()
	_place(canvas,preview,Rect2(2,2,348,204))
	preview.show_cast(spell,master)
	var lines := _attributes(spell,info)
	for i in lines.size():
		var line: Array = lines[i]
		_label(detail,line[0],Rect2(399,101+i*34,144,31),15,MUTED)
		_label(detail,line[1],Rect2(534,101+i*34,183,31),15,LIGHT)
	_paragraph(detail,info.summary,Rect2(24,314,680,64),LIGHT)
	_paragraph(detail,info.tip,Rect2(24,382,680,61),GOLD)

func _attributes(spell: String, data: Dictionary) -> Array:
	var result := [["Target",data.shape],["Max range","Self" if data.range==0 else str(data.range)+" m"]]
	if data.damage:
		var hits: int = data.get("ticks",1)
		result.append(["Damage","%d × %d  (%d total)" % [data.damage,hits,data.damage*hits] if hits>1 else str(data.damage)])
	if data.has("radius"):
		result.append(["Radius",str(data.radius)+" m"])
	if data.has("width"):
		result.append(["Width",str(data.width)+" m"])
	if data.has("heal"):
		result.append(["Life restored","+%d" % data.heal])
	if data.has("blocks"):
		result.append(["Protection","%d hit%s" % [data.blocks,"s" if data.blocks>1 else ""]])
	if data.has("reduction"):
		result.append(["Damage taken","−%d%%" % (data.reduction*100)])
		result.append(["Time lost per hit","%d s" % data.hit_penalty])
	if data.has("stun"):
		result.append(["Stun",str(data.stun)+" s per hit"])
	if data.has("push"):
		result.append(["Push",str(data.push)+" m"])
	if data.has("interval"):
		result.append(["Pulse interval",str(data.interval)+" s"])
	elif spell in ["Earth Shield","Fire Shield","Stone Wall","Wind Gust","Tidal Wave"]:
		result.append(["Duration",str(FX.LIFETIMES[spell])+" s"])
	elif data.has("delay"):
		result.append(["Impact","After "+str(data.delay)+" s"])
	elif spell=="Fireball":
		result.append(["Flight","0.30–0.57 s"])
	if spell=="Fire Blast":
		result.append(["Spread","54 degrees"])
	return result

func _tree(panel: Panel) -> void:
	_label(panel,"%d unspent    •    Start with two points. Earn one per guardian." % master.points(),Rect2(297,55,673,30),17,GOLD)
	for branch in 4:
		var x := 30+branch*271
		var hue: Color = Catalog.COLORS[branch]
		var title: String = Catalog.ELEMENTS[branch]
		var ability: String = Catalog.MASTERY[branch]
		_glyph(panel,branch,x+104,109,48)
		_label(panel,title,Rect2(x,156,259,34),21,hue,true)
		for tier in 2:
			var owned: bool = master.levels[branch]>tier
			var b := _button(panel,"",Rect2(x,203+tier*159,259,140),hue,_learn.bind(branch))
			b.disabled = owned or master.points()<=0 or master.levels[branch]!=tier
			if owned:
				b.add_theme_stylebox_override("disabled",_style(Color("1d3935"),MINT))
			_label(b,title+(" I" if tier==0 else " II")+("   ✓" if owned else ""),Rect2(2,12,255,36),19,hue,true)
			var line: String = Catalog.BENEFITS[branch] if tier==0 else "+%d damage per hit\n%s  ·  Lv %d" % [Catalog.MASTERY_DAMAGE[branch],ability,master.battle.level_for(ability)]
			var text := _label(b,"",Rect2(13,50,233,73),16,LIGHT,true)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.size = Vector2(233,73)
			text.text = line
	_label(panel,"Level up to unlock spells. Talents improve them. Press X to preview every spell.",Rect2(27,530,1080,37),16,MUTED,true)

func _learn(branch: int) -> void:
	master.learn(branch)
	close()
	toggle("Talents")
