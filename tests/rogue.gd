extends SceneTree

const Skills = preload("res://scripts/RogueSkills.gd")
const FX = preload("res://scripts/RogueFX.gd")
var failed := false
var world
var hero
var rogue
var boss
var a
var b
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

func reset_targets() -> void:
	hero.position = origin
	world.life = world.MAX_LIFE
	world.enemy_life = 40
	rogue.ui.mana = 60
	for unit in rogue.battle.enemies:
		unit.body.position = origin+Vector3.FORWARD*17
		unit.hp = 40 if unit.seal>=0 else 30
		unit.delay = 9999
	for id in rogue.cooldowns:
		rogue.cooldowns[id] = 0.0
	boss.body.position = origin+Vector3.FORWARD*4.5
	world._refresh()

func gesture(id: String) -> void:
	check(hero.animator.current_animation=="Rogue/"+id,"Missing Rogue gesture "+id)
	var fx = rogue.get_child(-1)
	check(fx is FX and fx.spell==id and fx.surface.get_surface_count()==1,"Missing animated effect "+id)

func test_controls() -> void:
	var hud = rogue.hud
	check(hud.buttons.keys()==["Q","E","R","T","M1","M2"] and hud.flask_buttons.size()==2,"Dock layout")
	check(rogue.battle.enemies.size()==20 and world.enemy_life==60,"Expected the full encounter")
	reset_targets()
	world.life = 1
	rogue.ui.mana = 0
	await key(KEY_1)
	await key(KEY_2)
	check(world.life==76 and rogue.ui.mana==45,"Flasks did not restore 75%")
	check(hud.flask_counts[0].text=="4" and hud.flask_counts[1].text=="2","Stale flask counts")
	await key(KEY_I)
	check(paused and rogue.panels.inventory_panel.visible,"Bag missing")
	await key(KEY_ESCAPE)
	await key(KEY_X)
	check(paused and hud.page=="Spells","Skill guide missing")
	await key(KEY_Q)
	await key(KEY_SPACE)
	check(rogue.shots.is_empty() and hero.travel_time==0 and rogue.ui.mana==45,"Played through guide")
	await key(KEY_ESCAPE)
	rogue.battle.level = 9 # No passive points before level ten.
	await key(KEY_K)
	check(paused and hud.page=="Talents" and rogue.points()==0,"Talents missing")
	check(hud.overlay.get_child(0).learn.disabled,"Skipped a talent prerequisite")
	await key(KEY_K)
	rogue.battle.level = rogue.battle.unlocks.size()
	await key(KEY_ESCAPE)
	check(paused and rogue.panels.pause_panel.visible,"Escape menu missing")
	await key(KEY_ESCAPE)
	check(not paused,"Escape failed to resume")
	await mouse(MOUSE_BUTTON_LEFT,hud.buttons["Q"].get_global_rect().get_center())
	check(rogue.shots.size()==5 and rogue.cooldowns.M1==0,"Dock click triggered a second skill")
	await frames(44)

func test_attacks() -> void:
	reset_targets()
	boss.body.position = origin+Vector3.FORWARD*1.6
	a.body.position = origin+Vector3.BACK*1.6
	rogue.ui.mana = 0
	aim(boss.body.position)
	await mouse(MOUSE_BUTTON_LEFT,rogue.pointer)
	gesture("M1")
	check(boss.hp==31 and a.hp==30 and rogue.ui.mana==0,"Quick Slash arc or cost")
	await key(KEY_Q)
	check(rogue.shots.is_empty() and rogue.cooldowns.Q==0,"Mana check failed")
	await frames(24)
	reset_targets()
	a.body.position = boss.body.position+Vector3.FORWARD*1.7
	rogue.ui.mana = 0
	aim(boss.body.position)
	await mouse(MOUSE_BUTTON_RIGHT,rogue.pointer)
	gesture("M2")
	check(boss.hp==40 and rogue.shots.size()==1,"Piercing Knife did not travel")
	await frames(33)
	check(boss.hp==32 and a.hp==22 and rogue.ui.mana==0,"Piercing Knife failed to pierce")
	reset_targets()
	a.body.position = origin+Vector3.FORWARD*1.0
	b.body.position = boss.body.position+Vector3.RIGHT*2.15
	aim(boss.body.position)
	await key(KEY_Q)
	gesture("Q")
	check(rogue.shots.size()==5 and rogue.ui.mana==50,"Fan count or cost")
	await key(KEY_Q)
	check(rogue.ui.mana==50 and rogue.hud.buttons.Q.disabled,"Fan cooldown ignored")
	await frames(38)
	check(boss.hp==27 and a.hp==17 and b.hp==17,"Fan missed a lane or stacked multiple hits")
	reset_targets()
	boss.body.position = origin+Vector3.FORWARD*2
	a.body.position = origin+Vector3.BACK*2
	b.body.position = origin+Vector3.LEFT*3.4
	await key(KEY_E)
	gesture("E")
	check(boss.hp==31 and a.hp==21 and b.hp==30 and rogue.ui.mana==48,"Blade Dance first swing")
	await frames(39)
	check(boss.hp==22 and a.hp==12 and b.hp==30,"Blade Dance second swing")
	reset_targets()
	a.body.position = boss.body.position+Vector3.FORWARD*1.1
	aim(boss.body.position)
	await key(KEY_R)
	gesture("R")
	await frames(19)
	check(boss.hp==34 and a.hp==30 and rogue.ui.mana==50,"Dart did not stop at first target")
	await key(KEY_X)
	await frames(62)
	check(boss.hp==34,"Poison ticked through pause")
	await key(KEY_ESCAPE)
	await frames(158)
	check(boss.hp==18 and a.hp==30 and rogue.poisons.is_empty(),"Incorrect poison duration or damage")
	reset_targets()
	aim(boss.body.position)
	await key(KEY_T)
	check(rogue.ui.mana==60 and rogue.cooldowns.T==0,"Out of range Execution wasted mana")
	boss.body.position = origin+Vector3.FORWARD*2.2
	aim(boss.body.position)
	await key(KEY_T)
	gesture("T")
	check(boss.hp==20 and rogue.ui.mana==45,"Execution normal hit")
	await frames(34)
	check(rogue.shots.is_empty() and rogue.poisons.is_empty() and rogue.get_child_count()==2,"Lingering effect")

func test_dash() -> void:
	reset_targets()
	boss.body.position = origin+Vector3.FORWARD*1.4
	a.body.position = origin+Vector3.FORWARD*3.4+Vector3.RIGHT*0.68
	b.body.position = origin+Vector3.FORWARD*2.0+Vector3.LEFT*1.32
	Input.action_press("forward")
	Input.action_press("right") # Camera faces northwest. Dash due north.
	await key(KEY_SPACE)
	Input.action_release("forward")
	Input.action_release("right")
	gesture("Dash")
	check(hero.visible and hero.travel_time>0 and hero.position.y<0.05,"Dash should stay visible on the floor")
	var pos: Vector3 = hero.position
	paused = true
	await frames(5)
	check(hero.position==pos,"Dash moved through pause")
	paused = false
	await frames(19)
	check(hero.is_on_floor() and hero.travel_time==0 and hero.position.z<origin.z-3.9,"Dash range or grounding")
	check(boss.hp==36 and a.hp==26 and b.hp==30,"Dash failed to hit passed enemies once each")
	check(world.life==world.MAX_LIFE and rogue.ui.mana==60,"Dash charged health or mana")
	var landed: Vector3 = hero.position
	await key(KEY_SPACE)
	await frames(18)
	check(hero.position.distance_to(landed)<0.02 and hero.travel_cooldown>0,"Dash bypassed cooldown")
	# Find the first north-facing cave wall along a clear line of floor.
	var floor_cells = world.get_node("Court").dungeon.floor_cells
	var wall := Vector3.ZERO
	while floor_cells.has(Vector2i(0,int(wall.z)-1)) and floor_cells.has(Vector2i(-1,int(wall.z)-1)):
		wall.z -= 1
	wall.z -= 0.5
	hero.position = wall+Vector3.BACK*2
	a.body.position = wall+Vector3.FORWARD*0.62
	hero.travel_cooldown = 0.0
	await frames(4)
	aim(a.body.position)
	await mouse(MOUSE_BUTTON_RIGHT,rogue.pointer)
	await frames(17)
	check(a.hp==26,"Knife hit through a cave wall")
	Input.action_press("forward")
	Input.action_press("right") # Camera faces northwest. Dash due north.
	await key(KEY_SPACE)
	Input.action_release("forward")
	Input.action_release("right")
	await frames(18)
	check(hero.position.z-wall.z>0.72 and hero.position.z-wall.z<1.12 and a.hp==26,"Dash crossed a wall or damaged through it")

func test_talents() -> void:
	reset_targets()
	# Exercise all three branches as independent builds.
	for branch in 3:
		rogue.ranks.assign([0,0,0])
		world.cleared = 2
		rogue.ranks[branch] = 3
		match branch:
			0: check(Skills.stats("M1",rogue.ranks).damage==12 and Skills.stats("E",rogue.ranks).damage==12 and Skills.stats("T",rogue.ranks).damage==25,"Blade talents")
			1: check(Skills.stats("Q",rogue.ranks).count==7 and Skills.stats("M2",rogue.ranks).damage==11 and rogue.dash_damage()==9,"Throwing talents")
			2: check(Skills.stats("R",rogue.ranks).tick==6 and Skills.stats("Q",rogue.ranks).mana==7 and Skills.stats("T",rogue.ranks).cooldown==4,"Venom talents")
	rogue.ranks.assign([0,0,0])
	world.cleared = 0
	boss.body.position = origin+Vector3.FORWARD*2
	boss.maximum = 60
	boss.hp = 30
	world.enemy_life = 30
	await frames(3)
	aim(boss.body.position)
	await key(KEY_T)
	check(not world.guarding and boss.hp==0 and rogue.battle.boss==null,"Execution failed to finish a wounded guardian")
	rogue.take_hit()
	check(world.life==world.MAX_LIFE-rogue.battle.MOB_DAMAGE,"Rogue incoming damage")
	world.life = 0
	world._refresh()
	await key(KEY_Q)
	check(rogue.shots.is_empty(),"Dead Rogue attacked")

func run() -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	world.get_node("Court").map_id = 0
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	world.get_node("GameUI").choose("Rogue")
	await frames(4)
	hero = world.player
	origin = hero.position
	rogue = world.rogue
	rogue.battle.level = rogue.battle.unlocks.size()
	rogue.ui.mana_regen = 0
	boss = rogue.battle.boss
	a = rogue.battle.enemies[0]
	b = rogue.battle.enemies[1]
	check(world.life==100 and world.MAX_LIFE==100 and rogue.hud.bars[0].max_value==100,"Rogue base health")
	await test_controls()
	await test_attacks()
	await test_dash()
	await test_talents()
	if not failed:
		print("PASS: Rogue, all six attacks, flasks, gestures, targeting, poison, execution, swept dash, cave walls, cooldowns, nine talents and menus")
	quit(1 if failed else 0)
