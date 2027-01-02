extends "res://scripts/mobs/Fighter.gd"

const REVENANT = preload("res://assets/models/revenant-game.glb")

var attack_interval: float
var run_speed := 6.6
var notice := 9.5
var reach := 1.59
var patrol_radius := 6.5
var in_patrol := false
var base_hp: int
var patrol_leader: RefCounted

func place(at: Vector3, rng: RandomNumberGenerator) -> void:
	body.position = at
	home = at
	destination = at
	anim = body.find_child("AnimationPlayer", true, false)
	for clip in ["Idle", "Stride"]:
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	anim.seek(rng.randf() * anim.current_animation_length)
	delay = 1.6 if seal == 0 else rng.randf_range(0.0, 0.65)

func react_to_hit() -> void:
	var clip := "Fall" if hp == 0 else "Stagger"
	if anim.has_animation(clip):
		anim.play(clip, 0.065)
	elif hp > 0:
		anim.play("Guard", 0.065)
	else:
		anim.stop()
		body.create_tween().tween_property(body, "rotation:x", -PI * 0.47, 0.34)

func chase(battle, goal: Vector3, dt: float) -> void:
	if battle._move(self, goal, dt * run_speed):
		anim.play("Stride", 0.11, 1.85)
	else:
		anim.play("Idle", 0.15)

func strike(battle, goal: Vector3) -> void:
	var direction: Vector3 = battle.flat(goal - body.position)
	if direction.length_squared() > 0.001:
		body.rotation.y = atan2(-direction.x, -direction.z)
	anim.play("Strike", 0.08)
	anim.seek(0)
	delay = attack_interval * battle._attack_interval(self)

# Recheck range and line of sight at impact. Windups can be dodged, and
# the original target may have disappeared while the attack was in progress.
func hit_nearest(battle, radius: float, forward_only := false) -> bool:
	var target = null
	var found := false
	var forward := -body.basis.z.normalized()
	for candidate in battle.allies + [null]:
		var point: Vector3 = candidate.body.position if candidate else battle.flat(battle.hero.position)
		var offset := point - body.position
		if offset.length() > radius or not battle.can_cross(body.position, point):
			continue
		if forward_only and offset.dot(forward) < 0:
			continue
		radius = offset.length()
		target = candidate
		found = true
	if found:
		battle.hit_target(target)
	return found

func advance_attack(_battle, _dt: float) -> bool:
	return false

func engage(battle, goal: Vector3, distance: float, victim, dt: float) -> void:
	if distance > reach:
		chase(battle, goal, dt)
	else:
		strike(battle, goal)
		attack(battle, goal, victim)

func attack(battle, _goal: Vector3, victim) -> void:
	battle.hit_target(victim)
