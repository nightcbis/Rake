extends SceneTree

const Skills = preload("res://scripts/WarriorSkills.gd")
const FX = preload("res://scripts/WarriorFX.gd")
var failed := false
var world
var hero
var warrior
var boss
var origin: Vector3

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await physics_frame

func aim(p: Vector3) -> void:
	var move := InputEventMouseMotion.new()
	move.position = root.get_camera_3d().unproject_position(p+Vector3.UP)
	root.push_input(move,true)

func mouse(button: MouseButton, point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func reset() -> void:
	world.life = 100
	world.enemy_life = 100
	warrior.rage = 100
	hero.position = origin
	for unit in warrior.battle.enemies:
		unit.body.position = origin+Vector3.FORWARD*16.0
		unit.delay = 9999
		unit.stun = 0.0
	boss.hp = 100
	boss.body.position = origin+Vector3.FORWARD*2
	for id in warrior.cooldowns:
		warrior.cooldowns[id] = 0.0
	aim(boss.body.position)
	world._refresh()

func block(down: bool) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_SPACE
	press.keycode = KEY_SPACE
	press.pressed = down
	Input.parse_input_event(press)
	await frames(5)

func run() -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	world.get_node("Court").map_id = 0
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	for button in world.find_children("*","Button",true,false):
		if button.text.begins_with("Warrior"):
			button.pressed.emit()
			break
	await frames(4)
	hero = world.player
	origin = hero.position
	warrior = world.warrior
	warrior.battle.level = warrior.battle.unlocks.size()
	boss = warrior.battle.boss
	var hud = warrior.hud
	for unit in warrior.battle.enemies: unit.delay = 9999
	check(hud.buttons.size()==6 and hud.stats[1].text.contains("Rage") and hud.bars[1].max_value==100,"Rage dock")
	await frames(120)
	check(warrior.rage==0 and warrior.ui.mana==0,"Rage should start at zero without regeneration")
	for id in ["Q","E","R","T","M2"]:
		check(not warrior.attack(id,world.foe.position) and warrior.cooldowns[id]==0,"Empty Rage allowed "+id)
	world.life = 40
	await key(KEY_1)
	await key(KEY_2)
	check(world.life==100 and warrior.rage==25,"Health and Rage potions")
	warrior._decay_rage(1.5)
	check(warrior.rage==25,"Potion did not delay decay")
	warrior.gain_rage(5)
	warrior._decay_rage(2.0)
	check(warrior.rage==30,"Gain did not restart delay")
	for i in 60:
		warrior._decay_rage(1.0/60.0)
	check(warrior.rage==25,"Expected five Rage lost per second")
	warrior.gain_rage(1)
	warrior._decay_rage(2.2)
	check(warrior.rage==25,"Decay did not resume after gain")
	await key(KEY_I)
	check(paused and warrior.panels.inventory_panel.visible,"Warrior inventory")
	await key(KEY_ESCAPE)
	await key(KEY_X)
	check(paused and hud.page=="Spells","Skill guide missing")
	await key(KEY_Q)
	check(warrior.rage==25,"Skill fired through guide")
	warrior._decay_rage(10.0)
	check(warrior.rage==0,"Decay went below zero")
	await key(KEY_ESCAPE)
	reset()
	warrior.rage = 0
	boss.body.position = origin+Vector3.FORWARD*5
	await mouse(MOUSE_BUTTON_LEFT,warrior.pointer)
	await frames(28)
	check(warrior.rage==0,"Miss gave Rage")
	boss.body.position = origin+Vector3.FORWARD*2
	aim(boss.body.position)
	var other = warrior.battle.enemies[0]
	other.body.position = boss.body.position+Vector3.RIGHT
	await mouse(MOUSE_BUTTON_LEFT,warrior.pointer)
	check(boss.hp==92 and other.hp==30 and warrior.rage==5,"M1 hit a second enemy or gained incorrect Rage")
	await frames(28)
	aim(other.body.position)
	await mouse(MOUSE_BUTTON_LEFT,warrior.pointer)
	check(boss.hp==92 and other.hp==22 and warrior.rage==10,"M1 did not follow the cursor to the other enemy")
	warrior.rage = 20
	aim(boss.body.position)
	await frames(28)
	await mouse(MOUSE_BUTTON_RIGHT,warrior.pointer)
	check(boss.hp==80 and other.hp==10 and warrior.rage==5 and boss.stun>1,"Shield Bash failed")
	reset()
	warrior.rage = 0
	for down in [true,false]:
		var strike := InputEventMouseButton.new()
		strike.button_index = MOUSE_BUTTON_LEFT
		strike.position = root.get_screen_transform()*warrior.pointer
		strike.pressed = down
		Input.parse_input_event(strike)
		await frames(36 if down else 31)
	check(warrior.rage==10 and boss.hp==84,"Holding Mouse 1 should repeat attacks until release")
	warrior.gain_rage(125)
	check(warrior.rage==100,"Rage exceeded cap")
	await key(KEY_2)
	check(warrior.panels.flasks[1].charges==2,"Wasted full Rage flask")
	reset()
	await block(true)
	check(hero.holding_block() and hero.is_on_floor() and hero.animator.current_animation=="Warrior/Brace","Space should raise the shield")
	boss.delay = 0
	boss.body.position = origin+Vector3.FORWARD
	await frames(15)
	check(boss.delay>0 and world.life==100 and warrior.message=="Blocked","Shield failed to intercept enemy attack")
	await key(KEY_Q)
	check(warrior.rage==100 and boss.hp==100,"Attack or Rage drain during block")
	Input.action_press("right")
	await frames(8)
	Input.action_release("right")
	check(hero.animator.current_animation=="Warrior/BraceWalk" and hero.position.y<0.05,"Walking guard")
	await block(false)
	boss.delay = 9999
	warrior.take_hit()
	check(not hero.holding_block() and world.life==98.5 and not is_instance_valid(warrior.guard),"Block persisted after release")
	await frames(34)
	for id in ["Q","E","R","T"]:
		reset()
		var data := Skills.stats(id,warrior.ranks)
		await key(id.unicode_at(0))
		check(warrior.rage==100-data.cost and warrior.cooldowns[id]>0,"Wrong cost for "+id)
		check(hero.animator.current_animation=="Warrior/"+id,"Gesture missing for "+id)
		var fx = warrior.get_child(-1)
		check(fx is FX and fx.spell==id and fx.surface.get_surface_count()==1,"No effect for "+id)
		check(not warrior.attack(id,boss.body.position),"Cooldown bypass "+id)
		await frames(20)
		if id=="E": check(boss.stun>0,"Missing Ground Slam stun")
		if id=="R": check(boss.hp==90,"Shield did not hit on the outward pass")
		await frames(95)
		var damage: int = {"Q":21,"E":18,"R":20,"T":42}[id]
		check(boss.hp==100-damage and not is_instance_valid(fx),"Damage or cleanup for "+id)
		print("Checked ",id,"   ",100-boss.hp," damage")
	await key(KEY_K)
	warrior.battle.level = 10
	hud.overlay.get_child(0)._refresh()
	check(paused and warrior.points()==1,"Talents or point count")
	hud.overlay.get_child(0).learn.pressed.emit()
	check(warrior.points()==0 and hud.details.M1.damage==11 and hud.overlay.get_child(0).learn.disabled,"Warrior talent upgrade")
	await key(KEY_ESCAPE)
	for branch in 3:
		world.cleared = 2
		warrior.ranks.assign([0,0,0])
		warrior.ranks[branch] = 3
		match branch:
			0: check(Skills.stats("Q",warrior.ranks).damage==29 and Skills.stats("Q",warrior.ranks).reach==4.8,"Sword tree")
			1: check(Skills.stats("R",warrior.ranks).damage==14 and Skills.stats("E",warrior.ranks).stun==2.0 and Skills.stats("M2",warrior.ranks).stun==2.6,"Shield tree")
			2: check(Skills.stats("M1",warrior.ranks).gain==10 and Skills.stats("T",warrior.ranks).cost==45 and Skills.stats("T",warrior.ranks).damage==19,"Fury tree")
	if not failed:
		print("PASS: Warrior skill costs, Rage generation, block, flasks, six attacks, damage, talents, menus and cooldowns")
	quit(1 if failed else 0)
