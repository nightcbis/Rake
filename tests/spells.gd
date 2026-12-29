extends SceneTree

const Effect = preload("res://scripts/SpellEffects.gd")
const Catalog = preload("res://scripts/SpellCatalog.gd")
const BASE_DAMAGE := {
	"Fire Blast":15, "Fireball":25, "Fire Shield":0, "Inferno":45,
	"Earth Shield":0, "Stone Wall":0, "Cataclysm":24,
	"Healing Waters":0, "Water Stream":8, "Tidal Wave":20, "Wind Gust":5, "Tempest":33
}
var failed := false
var world
var mage
var boss
var start: Vector3
var target: Vector3

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func key(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func click(where: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = where
		root.push_input(event,true)
		await process_frame

func cast(keys: String, point: Vector3) -> void:
	for letter in keys:
		await key(letter.unicode_at(0))
	await click(root.get_camera_3d().unproject_position(point))

func reset_target() -> void:
	world.player.position = start
	world.foe.position = target
	world.life = world.MAX_LIFE-2
	world.enemy_life = 100
	boss.hp = 100
	boss.stun = 0
	boss.delay = 99
	mage.ui.mana = 100
	mage.levels.assign([0,0,0,0])
	mage.clear()

func run() -> void:
	world = load("res://scenes/Main.tscn").instantiate()
	world.get_node("Court").map_id = 0
	world.get_node("Court").map_seed = 57315
	root.add_child(world)
	current_scene = world
	for option in world.find_children("*","Button",true,false):
		if option.text.begins_with("Mage"):
			option.pressed.emit()
			break
	await frames(3)
	mage = world.mage
	mage.battle.level = mage.battle.unlocks.size()
	boss = mage.battle.boss
	start = world.player.position
	target = start.slide(Vector3.UP)+Vector3.FORWARD*4.2
	# Keep targets stationary so each test measures only the selected spell.
	for enemy in mage.battle.enemies:
		enemy.delay = 9999
		if enemy != boss:
			enemy.body.position += Vector3.FORWARD*14
	var old_size: int = world.get_child_count()
	var pieces: int = world.get_node("Court").get_child_count()
	# Empty world clicks must be inert even at maximum level.
	var screen := root.get_camera_3d().unproject_position(target+Vector3.UP)
	for i in 3:
		await click(screen)
		check(mage.casts.is_empty() and world.get_child_count()==old_size,"Unprepared click spawned a spell")
	await frames(36)
	check(boss.hp==40 and mage.ui.mana==100 and mage.hud.buttons.M1.disabled,"Empty primary attack affected combat")
	# One key can start the next pair, but must never arm or cast a spell.
	for letter in Catalog.KEYS:
		reset_target()
		await cast(letter,target)
		check(mage.chain==letter and mage.prepared_spell.is_empty(), "Single key armed a spell: "+letter)
		check(mage.hud.buttons.M1.disabled and mage.hud.costs.M1.text.is_empty() and not mage.hud.help.text.contains("Cast"), "Single key showed cast prompt")
		check(mage.ui.mana==100 and world.life==world.MAX_LIFE-2 and boss.hp==100 and mage.blocks==0, "Single key changed combat: "+letter)
		check(mage.casts.is_empty() and world.get_child_count()==old_size, "Single key spawned effects: "+letter)
		await key(letter.unicode_at(0))
		check(not mage.prepared_spell.is_empty(), "A repeated key did not finish a pair")
		await key(KEY_Q)
		check(mage.chain=="Q" and mage.prepared_spell==Catalog.for_chain(letter+letter), "First rune displaced the active spell")
	var used := {}
	for spell in BASE_DAMAGE:
		reset_target()
		var data: Dictionary = Catalog.SPELLS[spell]
		var aim := start.lerp(target,0.5) if spell=="Stone Wall" else target
		await cast(data["keys"][0],aim)
		var fx := world.get_child(-1) as Effect
		if not fx or fx.spell != spell:
			push_error("Missing visual for "+spell)
			quit(1)
			return
		var animation: String = world.player.animator.current_animation
		check(animation=="Magic/"+spell and not used.has(animation),"Missing dedicated gesture "+spell)
		used[animation] = true
		check(fx.surface.get_surface_count()==1 and fx.age>0.0, "No animated geometry for "+spell)
		check(absf(mage.ui.mana-(100-data.mana))<0.7,"Incorrect cost for "+spell)
		var age := fx.age
		paused = true
		for i in 3:
			await process_frame
		check(fx.age==age,"Effect continued while paused")
		paused = false
		match spell:
			"Fireball":
				check(boss.hp == 100,"Damage before impact")
			"Fire Shield":
				check(fx.lifetime==60.0 and mage.hud.status.text.contains("60 s"),"EQ shield does not last 60 seconds")
				var before: float = mage.fire_time()
				mage.take_hit()
				check(world.life==97.25 and is_equal_approx(mage.fire_time(),before-3.0),"EQ failed to halve a 1.5 HP hit or lost the wrong duration")
				check(world.floating_labels[-1].label.text=="0.75","Fractional hit displayed incorrectly")
				mage.take_hit()
				check(is_equal_approx(mage.fire_time(),before-3.0),"Ignored hit shortened the shield")
				await frames(32)
				before = mage.fire_time()
				mage.take_hit(7.0)
				check(world.life==93.75 and is_equal_approx(mage.fire_time(),before-3.0),"Second hit did not remove three seconds")
			"Earth Shield":
				check(world.life==world.MAX_LIFE and mage.blocks==1,"Missing healing or ward")
				mage.take_hit()
				check(world.life==world.MAX_LIFE and mage.blocks==0,"Shield did not absorb damage")
			"Stone Wall":
				boss.delay = 0
				await frames(44)
				check(world.foe.position.distance_to(target)<0.05,"Enemy walked through barrier")
			"Healing Waters":
				check(world.life==world.MAX_LIFE and mage.blocks==0,"Self heal should cap at maximum life without shielding")
			"Water Stream":
				var hand := fx.origin
				world.player.position.x += 0.8
				await frames(4)
				check(fx.origin.distance_to(hand)>0.42 and fx.target.distance_to(target)<0.08,"Stream lost its source or aim")
			"Wind Gust","Tempest","Cataclysm":
				await frames(60 if spell=="Wind Gust" else 30)
				check(boss.stun>0,"No stun from "+spell)
		await frames(ceili(Effect.LIFETIMES[spell]*60)+12)
		check(100-boss.hp==BASE_DAMAGE[spell],"%s damage expected %d got %d" % [spell,BASE_DAMAGE[spell],100-boss.hp])
		if spell=="Tidal Wave":
			check(world.foe.position.z<target.z-2.2,"Wave failed to push")
		if spell=="Stone Wall":
			check(world.foe.position.z>target.z+0.5,"Enemy stayed blocked after wall expired")
		check(not is_instance_valid(fx) and mage.casts.is_empty(),"Persistent effect "+spell)
		check(world.player.animator.current_animation=="Idle","Gesture failed to finish "+spell)
		print("Checked ",spell,"  •  ",100-boss.hp," damage")
	check(Catalog.for_chain("EQ")=="Fire Shield" and Catalog.for_chain("QQ")=="Fireball","Wrong fire recipes")
	reset_target()
	await cast("EQ",target)
	var first = mage.fire_ward
	await frames(210)
	await cast("EQ",target)
	check(mage.fire_time()>59.8 and not is_instance_valid(first),"Recasting did not refresh the shield")
	await frames(3450)
	check(mage.fire_time()>2.0 and mage.fire_time()<3.0,"Fire Shield ended early")
	mage.take_hit()
	check(world.life==97.25 and mage.fire_time()==0,"Final hit was not reduced or failed to deplete the shield")
	await frames(32)
	mage.take_hit()
	check(world.life==95.75 and mage.hud.status.text.is_empty(),"Reduction persisted after expiry")
	reset_target()
	world.life = 1
	await cast("RR",target)
	check(world.life==1+world.max_life*0.25 and boss.hp==100 and mage.casts.is_empty(),"RR failed to heal the caster for 25% of maximum life")
	await frames(92)
	check(world.life==1+world.max_life*0.25,"Mage gained life passively")
	world.life = world.MAX_LIFE
	mage.ui.mana = 100
	await cast("RR",target)
	check(mage.prepared_spell=="Healing Waters" and mage.ui.mana==100,"Full life wasted RR or mana")
	check(Catalog.for_chain("RQ")=="Water Stream","RQ lost Water Stream")
	reset_target()
	await cast("EE",target)
	check(is_instance_valid(mage.ward) and mage.ward.lifetime==15.0 and mage.hud.status.text.contains("15 s"),"Shield is not a 15 second ward")
	await frames(860)
	check(is_instance_valid(mage.ward) and mage.blocks==1 and mage.ward.light.light_energy>0,"Ward expired early")
	await frames(45)
	check(not is_instance_valid(mage.ward) and mage.blocks==0 and mage.hud.status.text.is_empty(),"Ward outlasted 15 seconds")
	reset_target()
	await cast("QQ",start+Vector3.RIGHT*3.0)
	await frames(73)
	check(boss.hp==100,"A missed Fireball damaged the guardian")
	for spell in Catalog.SPELLS:
		for recipe in Catalog.SPELLS[spell]["keys"]:
			check(recipe.length()==2, "Spellbook lists an incomplete recipe: "+recipe)
			mage.clear()
			for k in recipe:
				await key(k.unicode_at(0))
			check(mage.prepared_spell==spell,"Wrong spell for "+recipe)
	await click(Vector2(640,350),MOUSE_BUTTON_RIGHT)
	check(mage.chain.is_empty(),"Right click failed to clear")
	await click(mage.hud.buttons.E.get_global_rect().get_center())
	await click(mage.hud.buttons.R.get_global_rect().get_center())
	check(mage.prepared_spell=="Stone Wall" and mage.casts.is_empty(),"Clicking rune slots cast a spell")
	await key(KEY_X)
	check(paused and mage.hud.rows.size()==Catalog.SPELLS.size() and mage.hud.selected=="Stone Wall","Book lost the selection")
	await click(mage.hud.rows["Inferno"].get_global_rect().get_center())
	check(mage.hud.selected=="Inferno" and mage.casts.is_empty(),"Preview affected gameplay")
	await key(KEY_ESCAPE)
	await key(KEY_K)
	check(paused and mage.hud.page=="Talents","Talent menu did not open")
	mage.hud.overlay.get_child(0).learn.pressed.emit()
	check(Catalog.stats("Fireball",mage.levels).damage==30 and mage.points()==mage.battle.level-10,"Talent did not change live spell stats")
	await key(KEY_K)
	check(not paused,"Menu did not close")
	check(world.get_child_count()==old_size and world.get_node("Court").get_child_count()==pieces,"Leaked geometry")
	world.life = 2
	world.intro = false
	mage.battle.hurt(boss,boss.hp)
	await frames(125)
	check(world.cleared==1 and world.life==2,"Mage healed on gate clear or while idle")
	if not failed:
		print("PASS: single keys inert, twelve Mage spells, all two-key recipes, cast poses, aim, effects, damage, defenses, talents, menus, pause and cleanup")
	quit(1 if failed else 0)
