extends ColorRect

const Style = preload("res://scripts/MenuStyle.gd")
const Save = preload("res://scripts/RunSave.gd")
const Stash = preload("res://scripts/Stash.gd")
const Slot = preload("res://scripts/StashSlot.gd")
const Inventory = preload("res://scripts/Inventory.gd")
const LEFT := 30
const RIGHT := 485
const BAG_WIDTH := 408
const STASH_WIDTH := 703

var panels
var close: Callable
var session: Stash
var frame: Panel
var bag_slots: Array[Slot] = []
var chest_slots: Array[Slot] = []
var bag_count: Label
var chest_count: Label
var bag_gold: Label
var chest_gold: Label
var deposit: Button
var withdraw: Button
var gold_amount: LineEdit
var status: Label
var save_button: Button
var selected_slot: Slot
var tab_buttons: Array[Button] = []
var tab_label: Label
var buy_button: Button

func open(owner_panels, on_close: Callable) -> void:
	panels = owner_panels
	close = on_close
	name = "StashPanel"
	size = Vector2(1280,720)
	color = Color("030910bc")
	frame = Panel.new()
	frame.add_theme_stylebox_override("panel",Style.box(Color("0b141dfc"),Color("aa905e"),10))
	Style.place(self,frame,Rect2(32,52,1216,616))
	frame.draw.connect(_lines)
	var hero: String = panels.ui.chosen_class
	var nickname: String = panels.player.bag.character_name
	var identity := nickname+"   ·   "+hero if nickname else hero
	bag_count = _heading(LEFT,BAG_WIDTH,"Backpack",identity)
	chest_count = _heading(RIGHT,STASH_WIDTH,"Shared Stash","")
	Style.button(frame,"Esc   ·   Cancel",Rect2(791,544,181,46),close).add_theme_font_size_override("font_size",17)
	save_button = Style.button(frame,"Save & Close",Rect2(988,544,200,46),_save,true)
	save_button.disabled = true
	status = Style.label(frame,"",Rect2(LEFT,565,743,29),15,Style.SILVER)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var original := Save.read_stash()
	if original.is_empty():
		_message("The stash could not be read. Your belongings are unchanged.",true)
		return
	session = Stash.new(panels,original)
	_build_tabs()
	_grid(false,LEFT,5,Vector2(76,82),bag_slots)
	_grid(true,RIGHT,10,Vector2(64,64),chest_slots)
	bag_gold = Style.label(frame,"",Rect2(LEFT,457,182,46),22,Style.GOLD,true)
	bag_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	deposit = Style.button(frame,"Deposit gold  →",Rect2(216,459,168,42),_gold.bind(false))
	withdraw = Style.button(frame,"←  Withdraw gold",Rect2(822,459,178,42),_gold.bind(true))
	for button in [deposit,withdraw]:
		button.add_theme_font_size_override("font_size",17)
	Style.label(frame,"Amount",Rect2(397,459,82,42),16,Style.SILVER)
	gold_amount = LineEdit.new()
	gold_amount.name = "GoldAmount"
	gold_amount.text = "1"
	gold_amount.select_all_on_focus = true
	gold_amount.alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_amount.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	gold_amount.add_theme_font_size_override("font_size",18)
	gold_amount.add_theme_color_override("font_color",Style.IVORY)
	gold_amount.add_theme_stylebox_override("normal",Style.box(Color("14232f"),Color("51616b")))
	gold_amount.add_theme_stylebox_override("focus",Style.box(Color.TRANSPARENT,Style.GOLD))
	Style.place(frame,gold_amount,Rect2(483,459,125,42))
	for i in 3:
		var amount: int = [10,100,1000][i]
		var preset := Style.button(frame,str(amount),Rect2(618+i*63,459,57,42),_set_amount.bind(amount))
		preset.add_theme_font_size_override("font_size",16)
	chest_gold = Style.label(frame,"",Rect2(1006,457,182,46),22,Style.GOLD,true)
	chest_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var help := Style.label(frame,"Right-click to transfer   ·   Drag onto a tab to move items   ·   Shift-click for all gold",Rect2(LEFT,535,743,30),16,Style.IVORY)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_refresh()

func _heading(x: int, width: int, title: String, subtitle: String) -> Label:
	var heading := Style.label(frame,title,Rect2(x,10,width-100,47),32,Style.IVORY,true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if not subtitle.is_empty():
		var sub := Style.label(frame,subtitle,Rect2(x,53,width-5,25),15,Style.SILVER)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var count := Style.label(frame,"",Rect2(x+width-94,17,94,34),17,Style.GOLD)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return count

func _build_tabs() -> void:
	tab_label = Style.label(frame,"",Rect2(RIGHT+207,17,280,34),16,Style.SILVER)
	tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for i in Stash.MAX_TABS:
		var button := Style.button(frame,str(i+1),Rect2(RIGHT+i*48,52,42,32),_select_tab.bind(i))
		button.name = "Tab%d" % (i+1)
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size",18)
		for state in ["pressed","hover_pressed"]:
			button.add_theme_stylebox_override(state,Style.box(Style.GOLD,Style.IVORY))
			button.add_theme_color_override("font_"+state+"_color",Style.INK)
		button.set_drag_forwarding(Callable(),_can_drop_on_tab.bind(i),_drop_on_tab.bind(i))
		tab_buttons.append(button)
	buy_button = Style.button(frame,"",Rect2(RIGHT+488,52,215,32),_buy_tab)
	buy_button.name = "BuyTab"
	buy_button.add_theme_font_size_override("font_size",17)
	buy_button.add_theme_color_override("font_color",Style.GOLD)

func _refresh_tabs() -> void:
	var count := Stash.tab_count(session.staged)
	tab_label.text = "%d of %d tabs unlocked" % [count,Stash.MAX_TABS]
	for i in tab_buttons.size():
		var button := tab_buttons[i]
		button.disabled = i>=count
		button.set_pressed_no_signal(i==session.active_tab)
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
		if button.disabled:
			button.tooltip_text = "Locked"
		else:
			var free: int = session.tab(i).slots.count("")
			button.tooltip_text = "Tab %d   ·   %d free slots" % [i+1,free]
	var full := count==Stash.MAX_TABS
	buy_button.disabled = full or session.gold(false)<Stash.TAB_PRICE
	buy_button.text = "All tabs unlocked" if full else "+ Buy tab  ·  %d gold" % Stash.TAB_PRICE
	buy_button.tooltip_text = "" if full else "Spend %d backpack gold to add %d shared slots. Save & Close to confirm." % [Stash.TAB_PRICE,Stash.CAPACITY]

func _select_tab(index: int) -> void:
	if session.select_tab(index):
		_refresh()

func _buy_tab() -> void:
	if session.buy_tab():
		_refresh()

func _can_drop_on_tab(_at: Vector2, data: Variant, index: int) -> bool:
	return data is Slot and data.session==session and session.tab_target(data.in_stash,data.index,index)>=0

func _drop_on_tab(_at: Vector2, data: Slot, index: int) -> void:
	if session.move_to_tab(data.in_stash,data.index,index):
		_refresh()

func _lines() -> void:
	frame.draw_line(Vector2(461,29),Vector2(461,440),Color("675c45"),1)
	frame.draw_line(Vector2(LEFT,520),Vector2(1188,520),Color("675c45"),1)

func _grid(stored: bool, x: int, columns: int, cell: Vector2, cells: Array[Slot]) -> void:
	var capacity := Stash.CAPACITY if stored else Inventory.CAPACITY
	for i in capacity:
		var slot := Slot.new()
		slot.session = session
		slot.comparison_hero = session.hero
		slot.comparison_bag = panels.player.bag
		slot.in_stash = stored
		slot.index = i
		slot.name = ("Stash" if stored else "Bag")+"Slot%d" % (i+1)
		slot.pressed.connect(_click.bind(slot))
		slot.context_pressed.connect(_right_click.bind(slot))
		slot.moved.connect(_move)
		var origin := Vector2(x,91)+Vector2(i%columns,floori(float(i)/columns))*(cell+Vector2(7,7))
		Style.place(frame,slot,Rect2(origin,cell))
		cells.append(slot)

func _refresh() -> void:
	selected_slot = null
	_refresh_tabs()
	for slot in bag_slots:
		slot.refresh()
	for slot in chest_slots:
		slot.refresh()
	bag_count.text = "%d / %d" % [bag_slots.size()-session.backpack.count(""),bag_slots.size()]
	chest_count.text = "%d / %d" % [chest_slots.size()-session.slots(true).count(""),chest_slots.size()]
	bag_gold.text = "Gold   %d" % session.gold(false)
	chest_gold.text = "Gold   %d" % session.gold(true)
	deposit.disabled = session.gold(false)==0
	withdraw.disabled = session.gold(true)==0
	save_button.disabled = not session.changed()
	var price := Stash.tab_cost(session.original,session.staged)
	if price>0:
		_message("New tabs cost %d gold. Save & Close to confirm or Esc to cancel all changes." % price)
	else:
		_message("All characters share these tabs and the gold in the stash." if save_button.disabled else "Unsaved changes. Esc cancels all transfers.")

func _message(message: String, warning := false) -> void:
	status.text = message
	status.add_theme_color_override("font_color",Color("ffaa96") if warning else Style.SILVER)

func _set_amount(amount: int) -> void:
	gold_amount.text = str(amount)

func _gold(from_stash: bool) -> void:
	var amount := session.gold(from_stash)
	if not Input.is_key_pressed(KEY_SHIFT):
		var value := gold_amount.text.strip_edges()
		if not value.is_valid_int() or value.length()>18 or value.to_int()<=0:
			_message("Enter a positive whole number of gold pieces.",true)
			return
		amount = value.to_int()
	if not session.transfer_gold(from_stash,amount):
		_message("Only %d gold available. Shift-click to transfer all." % session.gold(from_stash),true)
		return
	_refresh()

func _click(slot: Slot) -> void:
	if selected_slot:
		selected_slot.set_highlight(false)
	selected_slot = null
	if slot.item!="":
		selected_slot = slot
		slot.set_highlight(true)
		_message("Selected %s. Drag it to transfer." % slot.text)

func _right_click(slot: Slot) -> void:
	if slot.item.is_empty():
		return
	var message := session.transfer(slot.in_stash,slot.index,true)
	if not message.is_empty():
		_message(message,true)
		return
	_refresh()

func _move(source: Slot, target: Slot) -> void:
	session.move(source.in_stash,source.index,target.in_stash,target.index)
	_refresh()

func _save() -> void:
	if Save.save_transfer(panels.ui,session.original,session.staged,session.backpack)==OK:
		close.call()
	else:
		_message("Could not save. Reopen the stash and try again.",true)
