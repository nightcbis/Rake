extends "res://scripts/FieldMesh.gd"

# Buildings and their fittings share the field material and camera cutaway.
const DARK := Color(0.085, 0.036, 0.024)
const LIME := Color(0.82, 0.61, 0.38)
const STONE := Color(0.34, 0.31, 0.28)
const GLASS := Color(1.0, 0.47, 0.095)

func panel(center: Vector3, u: Vector3, v: Vector3, color: Color, glow := 0.0) -> void:
	var mask := Vector2(3, glow) if glow > 0 else TIMBER
	tri(center-u-v, center-u+v, center+u+v, color, mask)
	tri(center+u+v, center+u-v, center-u-v, color, mask)

func box(center: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY) -> void:
	var x := rotation.x * size.x * 0.5
	var y := rotation.y * size.y * 0.5
	var z := rotation.z * size.z * 0.5
	panel(center+x, y, z, color)
	panel(center-x, z, y, color)
	panel(center+y, z, x, color)
	panel(center-y, x, z, color)
	panel(center+z, x, y, color)
	panel(center-z, y, x, color)

func cottage(p: Vector3, roof: Color, plaster: Color) -> void:
	box(p+UP*1.52, Vector3(5,3.04,4.4), plaster)
	box(p+UP*0.23, Vector3(5.18,0.46,4.54), STONE)
	for side in [-1, 1]:
		var face := p+Vector3(0,0,2.21*side)
		tri(face+Vector3(-2.5*side,3,0), face+UP*4.9, face+Vector3(2.5*side,3,0), plaster, TIMBER)
		for x in [-2.4,-0.75,0.75,2.4]:
			box(face+Vector3(x,1.56,0), Vector3(0.16,3.1,0.16), DARK)
		box(face+UP*2.99, Vector3(5.18,0.21,0.2), DARK)
		box(face+UP*3.94, Vector3(0.16,1.85,0.16), DARK)
		for direction in [-1,1]:
			var foot := face+Vector3(direction*1.52,3.04,side*0.04)
			beam(foot,face+Vector3(0,4.27,side*0.04),0.105,0.105,DARK,4)
		var flank := p+Vector3(side*2.51,0,0)
		box(flank+UP*1.6, Vector3(0.14,3.12,0.15), DARK)
		box(flank+UP*2.94, Vector3(0.17,0.19,4.5), DARK)
		for z in [-1.12,1.12]:
			_window(flank+Vector3(0,1.68,z), Basis(UP,side*PI/2))
		_window(p+Vector3(side*1.57,1.68,2.22), Basis.IDENTITY)
		# Overlapping tile courses, ridge, carved eaves and contrasting verge boards.
		var slope := Basis(Vector3.BACK, -side*atan(0.76))
		var ridge := p+UP*4.96
		for row in 9:
			var at: Vector3 = ridge+slope.x*side*(0.2+row*0.41)
			box(at, Vector3(0.46,0.17,5.25), roof*rng.randf_range(0.81,1.14), slope)
			for edge in [-1,1]:
				box(at+Vector3(0,0,edge*2.64), Vector3(0.43,0.22,0.12), DARK, slope)
	box(p+UP*5.06, Vector3(0.25,0.23,5.52), DARK)
	var chimney := p+Vector3(1.46,4.12,-0.93)
	box(chimney, Vector3(0.64,2.44,0.66), STONE)
	box(chimney+UP*1.22, Vector3(0.82,0.23,0.83), DARK)
	var door := p+Vector3(0,1.15,2.29)
	box(door, Vector3(1.27,2.3,0.18), DARK)
	for i in 5:
		box(door+Vector3((i-2)*0.216,0,0.11), Vector3(0.2,2.02,0.07), WOOD*rng.randf_range(0.7,1.05))
	for y in [-0.65,0.65]:
		box(door+UP*y+Vector3.BACK*0.16, Vector3(1.12,0.095,0.065), DARK)
	box(door+Vector3(0.38,0,0.18), Vector3(0.14,0.14,0.12), Color("e4ac45").srgb_to_linear())
	box(door+Vector3(0,-1.05,0.33), Vector3(1.72,0.2,0.69), STONE)
	box(door+Vector3(0,1.31,0.32), Vector3(1.96,0.16,1.15), roof, Basis(Vector3.RIGHT,0.23))
	lantern(door+Vector3(-0.83,0.46,0.32))

func _window(p: Vector3, basis: Basis) -> void:
	box(p, Vector3(1.1,1.31,0.12), DARK, basis)
	panel(p+basis.z*0.075, basis.x*0.45, UP*0.54, GLASS, 1.65)
	box(p+basis.z*0.097, Vector3(0.064,1.15,0.07), DARK, basis)
	box(p+basis.z*0.097, Vector3(0.91,0.07,0.07), DARK, basis)
	box(p+basis.z*0.1-UP*0.65, Vector3(1.27,0.12,0.34), WOOD, basis)
	var planter := p+basis.z*0.16-UP*0.62
	box(planter,Vector3(1.16,0.2,0.34),BARK,basis)
	for i in 5:
		var sprig := planter+basis.x*((i-2)*0.21)+UP*0.14
		crown(sprig,Vector3(0.17,0.14,0.15),Color("52752c").srgb_to_linear())
		formation(sprig+UP*0.09,Vector3(0.08,0.13,0.08),Color("ef6339" if i%2 else "ffd56a").srgb_to_linear())

func crate(p: Vector3) -> void:
	box(p+UP*0.45,Vector3(0.88,0.9,0.88),WOOD)
	for side in [-1,1]:
		var edge := p+Vector3(0.41*side,0.45,0)
		box(edge+Vector3.BACK*0.45,Vector3(0.09,0.84,0.08),BARK)
		box(edge+UP*0.46,Vector3(0.08,0.07,0.89),BARK)
		box(p+UP*0.45+Vector3(0,0.41*side,0.45),Vector3(0.9,0.09,0.08),BARK)
	box(p+Vector3(0,0.45,0.46),Vector3(1.06,0.1,0.06),BARK,Basis(Vector3.BACK,PI/4))

func workbench(p: Vector3) -> void:
	var iron := Color("465268").srgb_to_linear()
	var steel := Color("9cafbb").srgb_to_linear()
	var brass := Color("d9953d").srgb_to_linear()
	for side in [-1,1]:
		for end in [-1,1]:
			var leg := p+Vector3(side*0.62,0.41,end*0.4)
			box(leg,Vector3(0.17,0.82,0.17),DARK)
			box(leg-UP*0.29,Vector3(0.19,0.11,0.19),brass)
		box(p+Vector3(0,0.66,side*0.44),Vector3(1.42,0.19,0.12),BARK)
		box(p+Vector3(side*0.62,0.83,0),Vector3(0.09,0.18,1.17),brass)
	for i in 5:
		box(p+Vector3(0,0.82,(i-2)*0.23),Vector3(1.6,0.16,0.22),WOOD*(0.78+0.13*(i%3)))
	# Anvil, hammer and a cluster of blue crystals on the tabletop.
	var anvil := p+Vector3(-0.2,0.9,-0.13)
	box(anvil+UP*0.05,Vector3(0.55,0.1,0.4),iron)
	box(anvil+UP*0.19,Vector3(0.32,0.19,0.27),iron)
	box(anvil+UP*0.33,Vector3(0.68,0.14,0.36),iron)
	box(anvil+UP*0.42,Vector3(0.72,0.05,0.37),steel)
	beam(anvil+Vector3(-0.33,0.36,0),anvil+Vector3(-0.59,0.42,0),0.14,0.015,steel)
	var hammer := p+Vector3(0.07,0.99,0.34)
	var tilt := Basis(UP,0.24)
	box(hammer,Vector3(0.72,0.075,0.075),BARK,tilt)
	box(hammer-tilt.x*0.26,Vector3(0.18,0.18,0.35),steel,tilt)
	box(hammer-tilt.x*0.26,Vector3(0.19,0.19,0.09),brass,tilt)
	var base := p+Vector3(0.46,0.9,-0.19)
	for i in [-1,0,1]:
		var tip := base+Vector3(i*0.16,0.29 if i else 0.43,i*0.06)
		beam(base,tip,0.11,0.075,Color(0.05,0.43,0.94),5)
		beam(tip,tip+UP*0.1,0.075,0.001,Color(0.37,0.86,1),5)

func gem_station(p: Vector3) -> void:
	var brass := Color("e6ad50").srgb_to_linear()
	var slate := Color("334055").srgb_to_linear()
	beam(p,p+UP*0.19,1.12,1.04,slate,12)
	beam(p+UP*0.19,p+UP*0.26,1.04,1.04,brass,12)
	beam(p+UP*0.26,p+UP*0.86,0.88,0.61,slate,12)
	beam(p+UP*0.86,p+UP*0.95,1.03,1.03,brass,12)
	beam(p+UP*0.95,p+UP,0.96,0.96,slate,12)
	# A tilted brass ring surrounds the floating, double-ended crystal.
	var center := p+UP*1.72
	var axis := Vector3(0,0.72,-0.69)
	for i in 24:
		var a := i*TAU/24
		var b := (i+1)*TAU/24
		beam(center+(Vector3.RIGHT*cos(a)+axis*sin(a))*0.91,
			center+(Vector3.RIGHT*cos(b)+axis*sin(b))*0.91,0.038,0.038,brass,5)
	for i in 6:
		var a := center+Vector3.RIGHT.rotated(UP,i*TAU/6)*0.46
		var b := center+Vector3.RIGHT.rotated(UP,(i+1)*TAU/6)*0.46
		var hue := Color("42ccff").srgb_to_linear().lerp(Color("ac7aff").srgb_to_linear(),i%3*0.38)
		tri(a,b,center+UP*0.79,hue,Vector2(3,1.3))
		tri(b,a,center-UP*0.54,hue*0.56,Vector2(3,0.65))
	var colors := preload("res://scripts/Gemcraft.gd").COLORS.values()
	for i in colors.size():
		var foot := p+UP+Vector3.BACK.rotated(UP,i*TAU/colors.size())*0.79
		beam(foot,foot+UP*0.08,0.17,0.15,brass)
		formation(foot+UP*0.08,Vector3(0.13,0.34,0.13),Color(colors[i]).srgb_to_linear(),2,Vector3.ZERO,1.3)

func chest(p: Vector3) -> void:
	var brass := Color("e6ad50").srgb_to_linear()
	var oak := Color("853b24").srgb_to_linear()
	box(p+UP*0.43,Vector3(1.82,0.77,1.04),DARK)
	for i in 3:
		box(p+UP*(0.23+i*0.214),Vector3(1.83,0.2,1.06),oak*(0.84+i*0.13))
	for y in [0.12,0.8]:
		box(p+UP*y,Vector3(1.88,0.1,1.13),brass)
	for side in [-1,1]:
		box(p+Vector3(side*0.69,0.46,0),Vector3(0.145,0.72,1.11),brass)
		for y in [0.24,0.67]:
			box(p+Vector3(side*0.69,y,0.565),Vector3.ONE*0.067,DARK)
	# Barrel lid with two brass bands following the curve.
	var axis := p+UP*0.84
	for i in 8:
		var turn := Basis(Vector3.RIGHT,(i-3.5)*PI/8)
		box(axis+turn.y*0.25,Vector3(1.82,0.49,0.203),oak*(1.0 if i%2 else 0.79),turn)
		for side in [-1,1]:
			box(axis+turn.y*0.51+Vector3.RIGHT*side*0.69,Vector3(0.15,0.065,0.22),brass,turn)
	var lock := p+Vector3(0,0.77,0.58)
	box(lock,Vector3(0.36,0.4,0.1),brass)
	box(lock+Vector3.BACK*0.06,Vector3(0.21,0.21,0.04),DARK,Basis(Vector3.BACK,PI/4))
	panel(lock+Vector3.BACK*0.084,Vector3(0.065,0.065,0),Vector3(-0.065,0.065,0),Color("36ffc8"),1.8)

func well(p: Vector3) -> void:
	for row in 3:
		for i in 12:
			var basis := Basis(UP, (i+0.5*row)*TAU/12)
			var radius := 0.89 if row == 2 else 0.85
			box(p+basis.z*radius+UP*(0.145+row*0.29), Vector3(0.45,0.28,0.33), STONE*rng.randf_range(0.7,1.25), basis)
	panel(p+UP*0.51, Vector3.BACK*0.72, Vector3.RIGHT*0.72, Color("369597").srgb_to_linear(), 0.5)
	for side in [-1,1]:
		box(p+Vector3(side*0.88,1.56,0), Vector3(0.17,2.12,0.18), DARK)
		box(p+Vector3(0,2.48,side*0.52), Vector3(2.6,0.16,1.26), BARK, Basis(Vector3.RIGHT,side*0.49))
	beam(p+Vector3(-1.16,1.8,0),p+Vector3(1.16,1.8,0),0.14,0.14,WOOD)
	beam(p+UP*1.8, p+UP*0.53, 0.025,0.025,LIME)

func stall(p: Vector3) -> void:
	for side in [-1,1]:
		for z in [-0.63,0.63]:
			box(p+Vector3(side*1.51,1.15,z), Vector3(0.12,2.35,0.12), BARK)
	box(p+UP*0.44, Vector3(3.21,0.86,1.5), BARK)
	box(p+UP*0.9, Vector3(3.48,0.14,1.7), WOOD)
	for i in 9:
		var tint := LIME if i%2 else Color("ad3b29").srgb_to_linear()
		var at := p+Vector3((i-4)*0.4,2.45,0)
		box(at, Vector3(0.4,0.09,2.18), tint, Basis(Vector3.RIGHT,0.18))
		box(at+Vector3(0,-0.31,1.05), Vector3(0.39,0.29,0.065), tint)
	for i in 3:
		var crate := p+Vector3(i-1,1,0.34)
		box(crate, Vector3(0.96,0.22,0.68), WOOD*1.2)
		for j in 10:
			var fruit := crate+Vector3(rng.randf_range(-0.34,0.34),0.12,rng.randf_range(-0.23,0.23))
			formation(fruit,Vector3(0.12,0.17,0.12),Color(["bf2917","9cac32","ed9521"][i]).srgb_to_linear())
