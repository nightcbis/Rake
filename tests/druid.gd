extends SceneTree

const Main = preload("res://scenes/Main.tscn")
const FX = preload("res://scripts/DruidFX.gd")
const Save = preload("res://scripts/RunSave.gd")
var world
var a
var hero
var hud
var origin: Vector3
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func frames(count: int) -> void:
	for i in count:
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

func mouse(button: MouseButton, point: Vector3, hold := 0) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_camera_3d().unproject_position(point+Vector3.UP)
		event.button_index = button
		event.pressed = down
		# Use game viewport coordinates even with the tiny headless display.
		root.push_input(event,true)
		if down and hold:
			Input.action_press("ability_1")
			await frames(hold)
			Input.action_release("ability_1")
		await process_frame

func effect(id: String) -> void:
	for node in a.get_children():
		if node is FX and node.spell==id and node.surface.get_surface_count()==1:
			return
	check(false,"Missing effect "+id)

func reset() -> void:
	hero.position = origin
	world.life = 100
	a.ui.mana = 90
	a.invulnerable = 0.0
	for unit in a.battle.enemies:
		unit.body.position = origin+Vector3.FORWARD*17
		unit.hp = 40 if unit.seal>=0 else 30
		unit.delay = 9999
		unit.stun = 0
	for id in a.cooldowns:
		a.cooldowns[id] = 0.0
	world.enemy_life = 40
	world._refresh()

func test_form() -> void:
	var boss = a.battle.boss
	var second = a.battle.enemies[0]
	await key(KEY_Q)
	check(not a.wolf_form and a.human.visible and not a.wolf.visible,"Early wolf form")
	boss.body.position = origin+Vector3.FORWARD*4.5
	second.body.position = origin+Vector3.FORWARD*6
	await mouse(MOUSE_BUTTON_LEFT,boss.body.position,29)
	await frames(18)
	check(boss.hp==20 and second.hp==30 and a.shots.is_empty(),"Hold for two single-target thorns")
	check(a.ui.mana==90,"Basic attack cost mana")
	a.battle.level = 2
	await key(KEY_Q)
	check(a.wolf_form and hero.hero_model==a.wolf and a.wolf.visible and not a.human.visible,"Wrong active model")
	effect("Shift")
	check(hud.titles.M1.text=="Fang" and hud.titles.M2.text=="Rend" and hud.titles.Q.text=="Human Form","Stale wolf skills")
	check(not a.attack("Q",hero.position) and not a.attack("M2",hero.position),"Early return or locked Rend")
	Input.action_press("forward")
	await frames(5)
	check(is_equal_approx(hero.velocity.length(),7.5) and hero.animator.current_animation=="Stride","Wolf run speed or animation")
	Input.action_release("forward")
	await frames(2)
	reset()
	a.battle.level = 7
	boss.body.position = origin+Vector3.FORWARD*1.6
	second.body.position = origin+Vector3.FORWARD*2.35
	var behind = a.battle.enemies[1]
	behind.body.position = origin+Vector3.BACK*1.9
	world.life = 80
	await mouse(MOUSE_BUTTON_LEFT,boss.body.position)
	effect("Fang")
	check(boss.hp==27 and second.hp==30 and hero.animator.current_animation=="Strike","Fang did not bite one target")
	await mouse(MOUSE_BUTTON_RIGHT,boss.body.position)
	effect("Rend")
	check(boss.hp==5 and second.hp==8 and behind.hp==30 and world.life==85,"Rend arc or heal")
	await key(KEY_Q)
	check(not a.wolf_form and a.human.visible and hud.titles.M1.text=="Thorn Dart","Failed to return to human")
	check(a.cooldowns.M2>4 and not a.attack("M2",boss.body.position),"Switch erased cooldown")
	Input.action_press("forward")
	await frames(5)
	check(is_equal_approx(hero.velocity.length(),6.0),"Human speed was changed")
	Input.action_release("forward")
	await frames(2)

func test_skills() -> void:
	reset()
	var boss = a.battle.boss
	var other = a.battle.enemies[0]
	boss.body.position = origin+Vector3.FORWARD*4
	other.body.position = boss.body.position+Vector3.RIGHT*2
	await mouse(MOUSE_BUTTON_RIGHT,boss.body.position)
	effect("Roots")
	effect("Snare")
	check(boss.hp==28 and other.hp==18 and boss.stun>2.3,"Entangle damage or duration")
	boss.delay = 0
	var held: Vector3 = boss.body.position
	await frames(70)
	check(boss.body.position.is_equal_approx(held),"Entangled enemy moved")
	boss.delay = 9999
	check(not a.attack("E",origin) and a.cooldowns.E==0,"Regrowth spent at full health")
	world.life = 50
	await key(KEY_E)
	effect("Bloom")
	check(world.life==70 and a.ui.mana==58,"Regrowth healing or cost")
	await key(KEY_R)
	effect("Bark")
	a.take_hit(10)
	check(a.bark_time>7.8 and world.life==65,"Barkskin damage reduction")
	await key(KEY_Q)
	await frames(32)
	a.take_hit(10)
	check(a.wolf_form and world.life==60 and a.ui.mana==43,"Shift lost shield or resources")
	await key(KEY_T)
	effect("Moon")
	check(a.moons.size()==1 and a.ui.mana==13,"Moonfall activation")
	await frames(17)
	check(boss.hp==10 and a.moons[0].remaining==2,"Moonfall first pulse")
	var saved: Dictionary = bytes_to_var(var_to_bytes(Save.capture(a.ui)))
	var old = world
	root.remove_child(old)
	old.free()
	set_meta("rake_resume",saved)
	world = Main.instantiate()
	root.add_child(world)
	current_scene = world
	a = world.druid
	hero = a.hero
	hud = a.hud
	a.ui.mana_regen = 0
	check(a.moons.size()==1 and a.moons[0].remaining==2 and a.wolf_form,"Moonfall or wolf lost on load")
	await frames(70)
	check(a.moons.is_empty() and not world.guarding,"Moonfall did not finish on load")
	await frames(420)
	check(a.bark_time==0,"Barkskin never expired")
	var hp: float = world.life
	a.take_hit(10)
	check(world.life==hp-10,"Barkskin reduction after expiration")

func test_bound() -> void:
	reset()
	var target = a.battle.enemies[0]
	var forward := -root.get_camera_3d().global_basis.z.slide(Vector3.UP).normalized()
	target.body.position = origin+forward*4
	hero.travel_cooldown = 0
	await frames(2)
	Input.action_press("forward")
	Input.action_press("special_ability")
	await frames(7)
	Input.action_release("special_ability")
	Input.action_release("forward")
	check(hero.travel_time>0 and hero.hero_model.position.y>0.38 and hero.visible,"Bound did not leave the ground")
	a.take_hit(20)
	check(world.life==100 and not a.attack("Q",origin),"Vulnerable or able to shift mid-Bound")
	await frames(18)
	effect("Bound")
	check(hero.position.distance_to(hero.travel_end)<0.02 and is_equal_approx(hero.travel_start.distance_to(hero.travel_end),4.0) and hero.hero_model.position.y==0 and target.hp==20,"Bound landing or damage")
	check(hero.travel_cooldown>1.5,"Bound cooldown")

func test_panels() -> void:
	world.life = 20
	a.ui.mana = 10
	await key(KEY_1)
	await key(KEY_2)
	check(world.life==95 and a.ui.mana==77.5 and hud.flask_counts[0].text=="4" and hud.flask_counts[1].text=="2","Flasks")
	for pair in [[KEY_X,"Spells"],[KEY_K,"Talents"],[KEY_I,"Bag"]]:
		await key(pair[0])
		check(paused and hud.page==pair[1],"Panel "+pair[1])
		if pair[1]=="Spells":
			check(hud.preview_wolf,"Wolf guide missing")
			hud.preview.find_children("*","Button",true,false)[0].pressed.emit()
			check(not hud.preview_wolf and a.wolf_form and hud.titles.M1.text=="Fang","Guide changed the live form")
		await key(KEY_ESCAPE)
		check(not paused,"Panel remained open")
	check(a.points()==0,"No talents before level 10")
	a.battle.level = 18
	for offset in [0,1,34,67,3,36,69,73,40]:
		check(a.hero.passives.take(offset,18),"Druid path unavailable")
	a.hero.passives.sync_training(a)
	var skills = a.Skills
	check(skills.stats("M1",a.ranks,false).damage==13 and skills.stats("M1",a.ranks,true).damage==21,"Hunt damage")
	check(a.bound_damage()==18 and skills.stats("M2",a.ranks,true).heal==10,"Hunt upgrades")
	check(skills.stats("M2",a.ranks).stun==3.5 and skills.stats("M2",a.ranks,true).mana==6 and skills.stats("T",a.ranks).damage==26,"Moonlight upgrades")
	check(skills.stats("R",a.ranks).duration==12 and skills.stats("E",a.ranks).heal==30 and skills.stats("E",a.ranks).cooldown==7,"Old Growth upgrades")

func run() -> void:
	world = Main.instantiate()
	world.get_node("Court").map_id = 5
	world.get_node("Court").map_seed = 57320
	root.add_child(world)
	current_scene = world
	world.get_node("GameUI").choose("Druid")
	a = world.druid
	hero = a.hero
	hud = a.hud
	a.ui.mana_regen = 0
	await frames(3)
	origin = hero.position
	reset()
	await test_form()
	await test_skills()
	await test_bound()
	await test_panels()
	if not failed:
		print("PASS: Druid inputs, both forms, speed, combat, Bound, effects, healing, flasks, talents and mid-spell save")
	quit(1 if failed else 0)
