extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const LABELS := {
	"Druid":["Thorn Dart","Entangle"],
	"Mage":["No spell","Clear spell"],
	"Necromancer":["Bone Spear","Blood Drain"],
	"Warrior":["Sword Strike","Shield Bash"],
	"Rogue":["Quick Slash","Piercing Knife"]
}
var failed := false
var reference := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func click(slot: Button, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = slot.get_global_rect().get_center()
		root.push_input(event,true)
		await process_frame
	await process_frame

func run() -> void:
	for who in LABELS:
		var w := Main.instantiate()
		w.get_node("Court").map_id = 0
		w.get_node("Court").map_seed = 57315
		root.add_child(w)
		current_scene = w
		w.get_node("GameUI").choose(who)
		var a = w.active_controller()
		var hud = a.hud
		a.ui.mana_regen = 0.0
		for unit in a.battle.enemies:
			unit.delay = 9999
		a.battle.boss.body.position = a.hero.position+Vector3.FORWARD*2
		await process_frame
		await process_frame
		check(hud.buttons.keys()==["Q","E","R","T","M1","M2"],who+" dock order")
		for i in 2:
			var id := "M"+str(i+1)
			var b: Button = hud.buttons[id]
			var rect := b.get_global_rect()
			if who=="Druid":
				reference[id] = rect
			check(rect==reference[id] and hud.dock.get_global_rect().encloses(rect),who+" mouse slot geometry "+id)
			check(b.visible and hud.titles[id].text==LABELS[who][i] and hud.icons[id].is_visible_in_tree(),who+" mouse title or icon "+id)
			check(b.find_children("*","Label",true,false).any(func(label): return label.text==id),who+" missing "+id)
		check(hud.buttons.M1.disabled==(who=="Mage") and hud.buttons.M2.disabled,who+" opening state")
		await click(hud.buttons.M1)
		match who:
			"Mage":
				check(a.casts.is_empty() and a.ui.mana==100 and hud.timers.M1.value==0 and hud.costs.M1.text.is_empty(),"Unprepared Mage slot fired or showed a cost")
				a.dock_cast()
				check(a.casts.is_empty(),"Dock cast without elements")
				await click(hud.buttons.Q)
				check(hud.buttons.M1.disabled and not hud.buttons.M2.disabled,"Incomplete pair slots")
				await click(hud.buttons.M1)
				check(a.casts.is_empty() and a.chain=="Q" and a.ui.mana==100,"First rune triggered a cast")
				await click(hud.buttons.M2,MOUSE_BUTTON_RIGHT)
				check(a.chain.is_empty() and a.ui.mana==100,"Right-click clear")
				await click(hud.buttons.Q)
				await click(hud.buttons.Q)
				check(hud.titles.M1.text=="Fireball" and hud.costs.M1.text=="20 MP" and hud.prepared_icon.visible,"Missing prepared spell")
				await click(hud.buttons.M1)
				check(a.chain=="QQ" and a.ui.mana==80 and a.casts.back().spell=="Fireball" and not hud.buttons.M1.disabled and hud.titles.M1.text=="Fireball","Fireball lost after casting")
				await click(hud.buttons.M1)
				check(a.casts.size()==2 and a.ui.mana==60,"Repeat click did not cast Fireball")
				await click(hud.buttons.E)
				check(a.prepared_spell=="Fireball" and a.chain=="E","Partial recipe replaced Fireball")
				await click(hud.buttons.Q)
				check(hud.buttons.M1.disabled and hud.costs.M1.text=="Lv 2","Locked Fire Shield")
				await click(hud.buttons.M2)
				check(a.chain.is_empty() and a.ui.mana==60,"Left-click clear")
			"Necromancer":
				check(a.shots.size()==1 and hud.costs.M1.text=="Free","Bone Spear slot")
			_:
				check(a.cooldowns.M1>0,who+" primary click")
		a.battle.level = a.battle.unlocks.size()
		if who=="Warrior":
			a.gain_rage(a.skill_stats("M2").cost)
		await process_frame
		await process_frame
		if who=="Mage":
			await click(hud.buttons.R)
			await click(hud.buttons.R)
			check(hud.buttons.M1.disabled and hud.titles.M1.text=="Healing Waters","Full health cast prompt")
			w.life = 50
			await process_frame
			await process_frame
			await click(hud.buttons.M1)
			check(w.life==50+w.max_life*0.25 and a.ui.mana==45 and a.prepared_spell=="Healing Waters","Healing Waters mouse slot")
		else:
			check(not hud.buttons.M2.disabled,who+" secondary still locked")
			await click(hud.buttons.M2,MOUSE_BUTTON_RIGHT)
			if who=="Necromancer":
				check(a.ui.mana==71 and a.battle.boss.hp<=8,"Blood Drain slot cost or hit")
				a.souls = 100
				await process_frame
				await click(hud.buttons.T)
				check(a.lich_time>0 and hud.costs.M2.text=="Free","Lich Form drain status")
				for i in 14:
					await physics_frame
				var target: Vector3 = w.foe.position
				check(a.cast("M1",target),"Lich spear failed")
				for i in 23:
					await physics_frame
				check(not a.cast("M1",target),"Spear ready before 400 ms")
				await physics_frame
				check(a.cast("M1",target),"Spear still locked after 400 ms at 60 Hz")
			else:
				check(a.cooldowns.M2>0,who+" secondary click")
		root.remove_child(w)
		w.free()
	if not failed:
		print("PASS: all five mouse slot pairs, layout, clicks, Mage recipes, Blood Drain and Lich Form")
	quit(1 if failed else 0)
