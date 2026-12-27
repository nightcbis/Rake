extends Node3D
# Small articulated models use shared geometry, including the skulls
# scattered on the ground. The feet sit at local Y = 0.
const IVORY := Color("e5d7ac")
const INK := Color("171327")
const BRASS := Color("d59949")
const MINT := Color("56ffbf")
static var shapes := {}
static var finishes := {}

var kind: String
var body: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var age := 0.0
var swing := 0.0
var walking := false
var dead := false

static func joint(parent: Node3D, at: Vector3) -> Node3D:
	var part := Node3D.new()
	parent.add_child(part)
	part.position = at
	return part

static func piece(parent: Node3D, at: Vector3, size: Vector3, tint: Color, shape := "round", glow := 0.0) -> MeshInstance3D:
	if not shapes.has(shape):
		var mesh: PrimitiveMesh
		match shape:
			"box": mesh = BoxMesh.new()
			"round":
				mesh = SphereMesh.new()
				mesh.radial_segments = 10
				mesh.rings = 5
				mesh.height = 1.0
			_:
				mesh = CylinderMesh.new()
				mesh.radial_segments = 8
				mesh.height = 1.0
				mesh.top_radius = 0.0 if shape == "point" else (0.28 if shape == "robe" else 0.5)
		shapes[shape] = mesh
	var key := Vector2i(tint.to_rgba32(), roundi(glow*100))
	if not finishes.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.65
		if glow > 0.0:
			mat.emission_enabled = true
			mat.emission = tint
			mat.emission_energy_multiplier = glow
		finishes[key] = mat
	var part := MeshInstance3D.new()
	part.mesh = shapes[shape]
	part.material_override = finishes[key]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at
	part.scale = size
	return part

static func rod(parent: Node3D, a: Vector3, b: Vector3, width: float, tint: Color, shape := "shaft", glow := 0.0) -> Node3D:
	var p := piece(parent, (a+b)*0.5, Vector3(width, a.distance_to(b), width), tint, shape, glow)
	p.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
	return p

static func skull(parent: Node3D, at: Vector3, bone := IVORY, eyes := MINT) -> Node3D:
	var head := joint(parent, at)
	piece(head, Vector3.ZERO, Vector3(0.5,0.46,0.45), bone, "round", 0.21)
	piece(head, Vector3(0,-0.16,-0.065), Vector3(0.305,0.19,0.25), bone, "box", 0.16)
	for side in [-1,1]:
		var x: float = side*0.095
		piece(head, Vector3(x,-0.032,-0.198), Vector3(0.172,0.148,0.067), INK).rotation.z = 0.28*side
		piece(head, Vector3(x,-0.035,-0.228), Vector3(0.081,0.067,0.042), eyes, "round", 4.5)
		piece(head, Vector3(x*0.62,-0.202,-0.191), Vector3(0.024,0.074,0.02), INK, "box")
	piece(head, Vector3(0,-0.114,-0.202), Vector3(0.06,0.085,0.036), INK, "point")
	return head

func build(role: String) -> void:
	kind = role
	body = joint(self, Vector3.ZERO)
	var lich := role == "Lich"
	var bone := IVORY
	var glow := MINT
	var cloth := Color("36264f")
	if lich:
		body.scale = Vector3.ONE*1.22
		piece(body, Vector3(0,0.58,0), Vector3(1.04,1.12,0.82), cloth, "robe")
		piece(body, Vector3(0,0.09,0), Vector3(1.05,0.06,0.84), BRASS, "shaft")
		piece(body, Vector3(0,1.03,0.21), Vector3(0.94,1.14,0.39), INK, "robe")
	piece(body, Vector3(0,0.77,0), Vector3(0.54,0.3,0.39), cloth, "robe")
	piece(body, Vector3(0,0.9,0), Vector3(0.46,0.09,0.36), BRASS, "shaft")
	rod(body, Vector3(0,0.78,0), Vector3(0,1.48,0), 0.105, bone)
	rod(body, Vector3(-0.31,1.31,0), Vector3(0.31,1.31,0), 0.114, bone)
	for row in 3:
		piece(body, Vector3(0,1.04+row*0.117,-0.034), Vector3(0.39+row*0.072,0.078,0.35), bone, "round", 0.16)
	piece(body, Vector3(0,1.23,-0.216), Vector3(0.125,0.206,0.112), glow, "round", 2.45)
	var head := skull(body, Vector3(0,1.616,-0.035), bone, glow)
	if lich:
		piece(head, Vector3(0,0.143,0), Vector3(0.505,0.086,0.475), BRASS, "shaft", 0.28)
		for i in 7:
			var p := Vector3(sin(i*TAU/7),0,-cos(i*TAU/7))*0.21
			rod(head, p+Vector3.UP*0.16, p*1.47+Vector3.UP*(0.565 if i == 0 else 0.412), 0.12, BRASS, "point", 0.43)
	for side in [-1, 1]:
		var leg := joint(body, Vector3(0.15*side,0.76,0))
		legs.append(leg)
		if not lich:
			rod(leg, Vector3.ZERO, Vector3(0,-0.36,-0.08), 0.103, bone)
			rod(leg, Vector3(0,-0.36,-0.08), Vector3(0,-0.69,0), 0.09, bone)
			piece(leg, Vector3(0,-0.68,-0.04), Vector3(0.19,0.155,0.31), INK, "box")
		var arm := joint(body, Vector3((0.33)*side,1.32,0))
		arms.append(arm)
		piece(arm, Vector3.ZERO, Vector3.ONE*(0.265), BRASS)
		var hand := Vector3(0,-0.535,-0.246)
		var elbow := Vector3(0.07*side,-0.32,0.04)
		rod(arm, Vector3.ZERO, elbow, 0.097, bone)
		rod(arm, elbow, hand, 0.106, bone)
		piece(arm, hand, Vector3.ONE*(0.16), bone)
		if side == 1 and role == "Archer":
			for sign_y in [-1,1]:
				var end := hand + Vector3(0,0.53*sign_y,0.24)
				rod(arm, hand, end, 0.062, BRASS)
				rod(arm, hand+Vector3(0,0,0.24), end, 0.018, MINT, "shaft", 1.5)
		elif side == -1 and lich:
			rod(arm, hand-Vector3.UP*0.74, hand+Vector3.UP*1.17, 0.062, BRASS)
			piece(arm, hand+Vector3.UP*1.19, Vector3(0.19,0.33,0.19), MINT, "round", 3.5)
		elif side == -1 and role != "Archer":
			rod(arm, hand+Vector3(0,0,-0.07), hand+Vector3(0,0.48,-0.81), 0.149, Color("b8e4de"), "point", 0.33)
			rod(arm, hand-Vector3.RIGHT*0.19, hand+Vector3.RIGHT*0.19, 0.07, BRASS)

func _process(delta: float) -> void:
	if dead:
		return
	age += delta
	swing = maxf(0, swing-delta)
	var step := sin(age*11.0)*0.61 if walking else 0.0
	var attack := sin(swing*PI/0.43)
	var hovering := kind == "Lich"
	body.position.y = 0.38+sin(age*3.1)*0.125 if hovering else absf(step)*0.078
	body.rotation.x = -0.28*attack
	legs[0].rotation.x = step
	legs[1].rotation.x = -step
	arms[0].rotation.x = -step*0.55 + attack*1.72
	arms[1].rotation.x = step*0.55 + (1.0 if kind == "Archer" else 0.28) + attack*0.39

func fall() -> void:
	dead = true
	var tween := create_tween()
	tween.tween_property(body, "rotation:x", -PI*0.48, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(body, "position:y", -0.75, 0.51)
	tween.tween_callback(queue_free)
