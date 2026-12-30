extends RefCounted

const FX = preload("res://scripts/SpellEffects.gd")

# Resolve hit lists against the surviving enemies in this save. An enemy already
# hit by a moving attack must not take another hit when the attack resumes.
static func _indices(hits: Array, enemies: Array) -> Array:
	var indices := []
	for victim in hits:
		var id := enemies.find(victim)
		if id>=0:
			indices.append(id)
	return indices

static func _pack(actions: Array, enemies: Array) -> Array:
	var result := []
	for action in actions:
		var entry: Dictionary = action.duplicate()
		var key := "visual" if action.has("visual") else "fx"
		var fx = entry[key]
		if not is_instance_valid(fx) or fx.is_queued_for_deletion():
			continue
		entry.erase(key)
		if entry.has("hits"):
			entry.hits = _indices(action.hits,enemies)
		entry.view = {"origin":fx.origin,"dir":fx.direction,"age":fx.age,"duration":fx.lifetime}
		result.append(entry)
	return result

static func capture(a, data: Dictionary) -> void:
	var enemies: Array = a.battle.enemies
	data.invulnerable = a.invulnerable_time if data.hero=="Necromancer" else a.invulnerable
	match data.hero:
		"Mage":
			data.actions = _pack(a.casts,enemies)
		"Necromancer":
			data.actions = _pack(a.shots,enemies)
			data.fields = _pack(a.fields,enemies)
		"Warrior":
			data.actions = [] if a.toss.is_empty() else _pack([a.toss],enemies)
			data.strikes = a.strikes
		"Druid":
			data.actions = _pack(a.shots,enemies)
			data.moons = _pack(a.moons,enemies)
		"Rogue":
			data.actions = _pack(a.shots,enemies)
			data.spin_time = a.spin_time
			data.spin_stats = a.spin_stats
			data.dash_hits = _indices(a.dash_hits,enemies)

static func restore(a, data: Dictionary) -> void:
	var enemies: Array = a.battle.enemies
	var hero = a.hero
	if data.hero=="Necromancer":
		a.invulnerable_time = data.invulnerable
		for field in data.fields:
			field.fx = a.effect("Storm",field.p,field.p,field.view.duration)
			field.fx.sample(field.view.age)
			field.erase("view")
			a.fields.append(field)
	else:
		a.invulnerable = data.invulnerable
	if data.hero=="Warrior":
		a.strikes.assign(data.strikes)
		for strike in a.strikes:
			var slam: bool = strike.data.has("stun")
			var fx = a._effect("E" if slam else "T",strike.pos,strike.pos,0.87 if slam else 1.58)
			fx.sample(maxf(0,0.23+0.45*((1 if slam else 3)-strike.hits)-strike.time))
	elif data.hero=="Druid":
		for moon in data.moons:
			moon.fx = a._effect(moon.data.id,moon.pos,moon.pos,moon.view.duration)
			moon.fx.sample(moon.view.age)
			moon.erase("view")
			a.moons.append(moon)
		for unit in enemies:
			if unit.stun>0:
				a._effect("Snare",unit.body.position,unit.body.position,unit.stun)
		if hero.travel_time>0:
			hero.hero_model.position.y = sin(PI*(1.0-hero.travel_time/hero.BOUND_TIME))*0.98
	elif data.hero=="Rogue":
		a.spin_time = data.spin_time
		a.spin_stats = data.spin_stats
		for id in data.dash_hits:
			a.dash_hits.append(enemies[id])
		if hero.travel_time>0:
			a._effect("Dash",hero.travel_start,hero.travel_end,hero.DASH_TIME+0.18).sample(hero.DASH_TIME-hero.travel_time)
	elif data.hero=="Necromancer" and hero.travel_time>0:
		a.effect("Mist",hero.travel_start,hero.travel_end,hero.FOG_TIME+0.26).sample(hero.FOG_TIME-hero.travel_time)
	var fan_hits := []
	for action in data.actions:
		var view: Dictionary = action.view
		action.erase("view")
		if action.has("hits"):
			action.hits = action.hits.map(func(id): return enemies[id])
		var fx
		match data.hero:
			"Mage":
				fx = FX.new()
				a.arena.add_child(fx)
				fx.play(action.spell,hero,action.end)
				fx.origin = view.origin
				fx.direction = view.dir
				fx.across = fx.direction.cross(Vector3.UP)
				action.fx = fx
				a.casts.append(action)
			"Necromancer":
				fx = a.effect("Spear",action.from,action.to,action.duration)
				action.visual = fx
				a.shots.append(action)
			"Warrior":
				fx = a._effect("R",view.origin,action.pos,view.duration)
				fx.set_process(false)
				action.fx = fx
				a.toss = action
			"Druid":
				fx = a._effect("Thorn",view.origin,action.end,view.duration)
				fx.set_process(false)
				action.fx = fx
				a.shots.append(action)
			"Rogue":
				fx = a._effect(action.key,view.origin,action.end,view.duration)
				fx.set_process(false)
				if action.key=="Q":
					# All blades from a single Fan of Knives share one hit list.
					if fan_hits.is_empty():
						fan_hits.assign(action.hits)
					action.hits = fan_hits
				action.fx = fx
				a.shots.append(action)
		fx.sample(view.age)
