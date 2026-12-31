extends RefCounted

var kind: String
var body: Node3D
var bar: ProgressBar
var anim: AnimationPlayer
var hp: float
var maximum: int
var delay := 0.0
var stun := 0.0
var plague := 0.0
var plague_tick := 0.0
var expiry := -1.0
var alert := false
var ranged := false
var raise_bonus := 0
# -1 is a sentry, 0 is the opening guardian, 1..5 protect their own seals.
var seal := -1
var home: Vector3
var destination: Vector3
var rest := 0.0
var elapsed := 0.0

func _init(model: Node3D, role: String, health: int):
	body = model
	kind = role
	hp = health
	maximum = health
	ranged = role == "Archer"

func bar_height() -> float:
	return 2.04

func capture_action(_state: Dictionary) -> void:
	pass

func restore_action(_state: Dictionary) -> void:
	pass
