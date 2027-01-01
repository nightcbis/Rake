extends "res://tests/trade.gd"

func frame(label: String) -> void:
	if DisplayServer.get_name()=="headless" or "preview" not in OS.get_cmdline_user_args():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := "user://stash-"+label+".png"
	check(root.get_texture().get_image().save_png(path)==OK,"Capture "+label)
	print(ProjectSettings.globalize_path(path))

func open_stash():
	var trade = current_scene.get_node("GameUI").panels.trade
	trade._open_stash()
	return trade.dialog

func right_click(slot: Button) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = down
		event.position = slot.get_global_rect().get_center()
		root.push_input(event,true)
		await process_frame

func first_purchase() -> void:
	await start("Mage")
	var hero = current_scene.player
	var ui = current_scene.get_node("GameUI")
	hero.gold = 99
	hero.bag.slots[2] = "triune_ember"
	hero.bag.slots[3] = "Blue2"
	hero.bag.slots[4] = "Rune"
	var first := Save.read_stash()
	check(current_scene.population.level==1 and Stash.tab_count(first)==1,"New stash must have one free tab at level one")
	var forged := first.duplicate(true)
	forged.extra_tabs = [{"potions":[0,0,0],"slots":Stash.initial_slots([0,0,0])}]
	check(Save.save_transfer(ui,first,forged)!=OK and hero.gold==99,"Tab purchase overdraft")
	check(Save._write_file(Save.stash_path(),{"gold":1,"potions":[2,0,0]})==OK,"Pre-grid stash fixture")
	first = Save.read_stash()
	check(first.slots[0]=="health" and Stash.tab_count(first)==1,"Pre-grid migration")
	first.slots[18] = "ashen_cathedral"
	check(Save._write_file(Save.stash_path(),first)==OK,"Single tab fixture")
	var chest = open_stash()
	check(chest.chest_slots.size()==50 and chest.chest_slots[18].item=="ashen_cathedral","Single tab migration")
	check(chest.buy_button.disabled and not chest.session.buy_tab() and not chest.session.select_tab(1),"99 gold bought a tab")
	check(chest.tab_buttons[0].button_pressed and chest.tab_buttons[1].disabled,"Initial tab states")
	await frame("first")
	await button(chest.withdraw)
	check(not chest.buy_button.disabled and chest.session.gold(false)==100,"Withdraw to afford a tab")
	await button(chest.buy_button)
	check(chest.session.active_tab==1 and chest.session.gold(false)==0 and chest.buy_button.disabled,"Exact purchase price")
	check(not chest.undo_button.disabled and chest.chest_count.text=="0 / 50","New tab is not empty")
	await right_click(chest.bag_slots[2])
	await button(chest.undo_button)
	await key(KEY_ESCAPE)
	check(Save.read_stash()==first and hero.gold==99 and hero.bag.slots[2]=="triune_ember","Escape charged for a tab or moved gear")
	chest = open_stash()
	await button(chest.withdraw)
	await button(chest.buy_button)
	await drag(chest.bag_slots[2],chest.chest_slots[49].get_global_rect().get_center())
	check(chest.chest_slots[49].item=="triune_ember","Last cell of tab two")
	await right_click(chest.bag_slots[0])
	check(chest.session.tab(1).potions==[5,0,0] and chest.session.tab(0).potions==[2,0,0],"Potion stacks crossed tabs")
	await drag(chest.chest_slots[0],chest.tab_buttons[0].get_global_rect().get_center())
	check(chest.session.active_tab==0 and chest.session.tab(0).potions==[7,0,0] and chest.session.tab(1).potions==[0,0,0],"Tab drop failed to merge potions")
	await drag(chest.bag_slots[3],chest.tab_buttons[1].get_global_rect().get_center())
	check(chest.session.active_tab==1 and chest.chest_slots[0].item=="Blue2","Bag to tab drag")
	await right_click(chest.bag_slots[4])
	await right_click(chest.bag_slots[1])
	await button(chest.tab_buttons[0])
	check(chest.chest_slots[18].item=="ashen_cathedral" and chest.chest_count.text=="2 / 50","Tab one changed")
	await button(chest.tab_buttons[1])
	check(chest.chest_slots[1].item=="Rune" and chest.chest_slots[2].item=="mana","Right click did not target active tab")
	await frame("purchase")
	await key(KEY_ESCAPE)
	check(not paused and hero.gold==0 and Save.saved_runs().Mage.gold==0,"Tab cost not committed")
	var saved := Save.read_stash()
	check(Stash.tab_count(saved)==2 and saved.gold==0 and saved.extra_tabs[0].slots[49]=="triune_ember","Second tab did not persist")
	check(saved.potions==[7,0,0] and saved.extra_tabs[0].potions==[0,3,0],"Potion totals did not persist")
	check(Save.save_transfer(ui,first,first)!=OK,"Stale stash replaced the purchased tab")
	await resume("Mage")
	chest = open_stash()
	await button(chest.tab_buttons[1])
	check(chest.chest_slots[49].item=="triune_ember" and chest.undo_button.disabled,"Switching tabs made changes on reload")
	await key(KEY_ESCAPE)

func remaining_tabs() -> void:
	await start("Warrior")
	var hero = current_scene.player
	var ui = current_scene.get_node("GameUI")
	hero.gold = 1000
	var chest = open_stash()
	check(Stash.tab_count(chest.session.staged)==2,"Tabs aren't shared")
	await button(chest.tab_buttons[1])
	await right_click(chest.chest_slots[2])
	check(chest.chest_slots[2].item=="mana" and chest.undo_button.disabled,"Warrior took mana from a paid tab")
	for i in range(2,10):
		await button(chest.buy_button)
		check(chest.session.active_tab==i and chest.session.gold(false)==1000-i*100+100,"Wrong tab or price")
	check(chest.buy_button.disabled and not chest.session.buy_tab() and chest.session.gold(false)==200,"Bought an eleventh tab")
	await button(chest.tab_buttons[1])
	await drag(chest.chest_slots[49],chest.tab_buttons[9].get_global_rect().get_center())
	check(chest.session.active_tab==9 and chest.chest_slots[0].item=="triune_ember","Stash-to-stash gear drop")
	await right_click(chest.bag_slots[1])
	chest.gold_amount.text = "75"
	await button(chest.deposit)
	await button(chest.escape_button)
	check(not paused and hero.gold==125 and Save.saved_runs().Warrior.gold==125,"Multiple tab charge and deposit")
	var saved := Save.read_stash()
	check(Stash.tab_count(saved)==10 and saved.gold==75 and saved.extra_tabs[8].potions==[0,0,3],"Last page not saved")
	var forged := saved.duplicate(true)
	forged.extra_tabs.append(forged.extra_tabs[1].duplicate(true))
	check(Save.save_transfer(ui,saved,forged)!=OK,"Over-limit save accepted")
	forged = saved.duplicate(true)
	forged.extra_tabs.remove_at(1)
	check(Save.save_transfer(ui,saved,forged)!=OK,"Removing a tab refunded gold")
	forged = saved.duplicate(true)
	forged.extra_tabs[3].slots[12] = "Rune"
	check(Save.save_transfer(ui,saved,forged)!=OK,"Hidden tab item duplication")
	forged = saved.duplicate(true)
	forged.extra_tabs[4].slots.pop_back()
	check(not Stash.valid_slots(forged) and Save.read_stash()==saved,"Invalid hidden tab accepted")
	var draft := Stash.new(ui.panels,saved)
	draft.tab(3).slots.fill("Rune")
	check(not draft.move_to_tab(true,18,3) and draft.tab(0).slots[18]=="ashen_cathedral","Full target lost an item")
	await resume("Mage")
	chest = open_stash()
	await button(chest.tab_buttons[9])
	check(chest.session.gold(false)==0 and chest.session.gold(true)==75 and chest.chest_slots[0].item=="triune_ember","Cross-character reload")
	await frame("full")
	await right_click(chest.chest_slots[0])
	await button(chest.escape_button)
	check(current_scene.player.bag.slots.has("triune_ember") and Save.read_stash().extra_tabs[8].slots[0]=="","Withdrawal from tab ten")

func run() -> void:
	Save.legacy_slot = "user://test-stash-tabs-%s.save" % Time.get_ticks_usec()
	await first_purchase()
	if not failed:
		await remaining_tabs()
	for data in Save.saved_runs().values():
		Save.delete_run(data)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.stash_path()))
	if not failed:
		print("PASS: free stash, 100 gold purchases, ten-tab cap, drag, stacks, cancellation, migration, save/load and shared storage")
	quit(1 if failed else 0)
