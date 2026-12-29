extends "res://scripts/CaveMesh.gd"

# Material groups above the shared stonework: timber, leaves, grass, grain, flowers.
const UP := Vector3.UP
const BARK := Color(0.19,0.077,0.036)
const WOOD := Color(0.33,0.164,0.058)
const TIMBER := Vector2(4,0)

func beam(a: Vector3, b: Vector3, r0: float, r1: float, tint: Color, sides := 6) -> void:
	var axis := a.direction_to(b)
	var x := axis.cross(Vector3.RIGHT if absf(axis.x)<0.9 else Vector3.FORWARD).normalized()
	var y := axis.cross(x)
	for i in sides:
		var angle := TAU*i/sides
		var next := TAU*(i+1)/sides
		var u := x*cos(angle)+y*sin(angle)
		var v := x*cos(next)+y*sin(next)
		var col := tint*rng.randf_range(0.72,1.14)
		tri(a+u*r0,b+u*r1,a+v*r0,col,TIMBER)
		tri(a+v*r0,b+u*r1,b+v*r1,col,TIMBER)
		tri(b,b+v*r1,b+u*r1,col*1.24,TIMBER)

func fence(a: Vector3, b: Vector3) -> void:
	var count := ceili(a.distance_to(b)/2.65)
	var last := a
	for i in count+1:
		var at := a.lerp(b,float(i)/count)
		var top := at+Vector3(rng.randf_range(-0.06,0.06),rng.randf_range(1.02,1.26),0.0)
		beam(at-UP*0.12,top,0.126,0.105,WOOD,5)
		if i>0:
			for height in [0.36,0.81]:
				var offset: Vector3 = UP*height
				beam(last+offset,at+offset,0.075,0.082,WOOD,5)
			if i%6==0:
				beam(last+UP*0.28,at+UP*0.93,0.066,0.065,WOOD,4)
		last = at

func crown(center: Vector3, radius: Vector3, tint: Color) -> void:
	var turns := 8
	var shift := rng.randf_range(0,TAU)
	var prev: Array[Vector3] = []
	for row in 5:
		var latitude := -PI/2 + PI*row/4
		var ring: Array[Vector3] = []
		for i in turns:
			var angle := shift+TAU*(i+row*0.33)/turns
			var axis := Vector3(cos(angle)*cos(latitude),sin(latitude),sin(angle)*cos(latitude))
			var span := 1.0 if row==0 or row==4 else rng.randf_range(0.78,1.22)
			ring.append(center+axis*radius*span)
		if row>0:
			for i in turns:
				var j := (i+1)%turns
				var shade := tint*(0.39+0.18*row)*rng.randf_range(0.76,1.21)
				var soft := UP*0.47+(ring[i]-center).normalized()*0.45
				tri(prev[i],prev[j],ring[i],shade,Vector2(5,1),soft)
				tri(ring[i],prev[j],ring[j],shade*1.1,Vector2(5,1),soft)
		prev = ring

func oak(p: Vector3, s: float, tint: Color) -> void:
	var fork := p+Vector3(0.18,1.78,-0.05)*s
	beam(p-UP*0.12,fork,0.36*s,0.23*s,BARK,8)
	beam(fork,fork+Vector3(-0.44,2.1,0.1)*s,0.25*s,0.11*s,BARK)
	for i in 6:
		var dir := Vector3.RIGHT.rotated(UP,TAU*i/6.0+rng.randf_range(-0.28,0.28))
		beam(p+UP*0.4*s,p+dir*0.82*s,0.18*s,0.045*s,BARK,5)
		var branch := fork+(dir*1.17+UP*rng.randf_range(0.72,1.65))*s
		beam(fork,branch,0.17*s,0.075*s,BARK)
		var tip := branch+(dir*0.36+UP*0.6)*s
		beam(branch,tip,0.085*s,0.036*s,BARK,5)
		crown(tip,Vector3(1.38,1.17,1.29)*s,tint*rng.randf_range(0.72,1.08))
		crown(tip+(dir*0.92+UP*0.08)*s,Vector3(0.73,0.70,0.82)*s,tint*rng.randf_range(0.79,1.13))
	crown(p+Vector3(-0.12,4.53,0.08)*s,Vector3(1.85,1.52,1.68)*s,tint*1.16)

func tuft() -> void:
	for i in 7:
		var d := Vector3.RIGHT.rotated(UP,TAU*i/7.0)
		var a := d*rng.randf_range(0,0.18)
		var w := d.cross(UP)*rng.randf_range(0.014,0.037)
		var tip := a+d*rng.randf_range(0.04,0.18)+UP*rng.randf_range(0.11,0.34)
		tri(a-w,tip,a+w,Color("98b856").srgb_to_linear()*rng.randf_range(0.58,1.17),Vector2(6,1),UP*1.6)

func wheat() -> void:
	for i in 4:
		var d := Vector3.RIGHT.rotated(UP,TAU*i/4.0)
		var a := d*rng.randf_range(0.04,0.12)
		var head := a+UP*rng.randf_range(0.52,0.84)+d*0.08
		var w := d.cross(UP)*0.024
		var stalk := Color("bd9b3b").srgb_to_linear()
		var ripe := Color("fbd671").srgb_to_linear()*rng.randf_range(0.73,1.13)
		var kind := Vector2(7,1)
		tri(a-w,head+UP*0.08,a+w,stalk,kind,UP*1.6)
		tri(a+UP*0.16-w,head+d*0.19,a+UP*0.16+w,stalk,kind,UP*1.6)
		var middle := head+UP*0.102+d*0.025
		var tip := head+UP*0.25+d*0.096
		for span in [w*1.7,d*0.036]:
			tri(head,middle+span,middle-span,ripe,kind,UP*1.5)
			tri(middle-span,middle+span,tip,ripe*1.08,kind,UP*1.5)

func flowers() -> void:
	for i in 5:
		var d := Vector3.RIGHT.rotated(UP,TAU*i/5.0)
		var root := d*rng.randf_range(0.11,0.41)
		var top := root+d*0.05+UP*rng.randf_range(0.18,0.40)
		var w := d.cross(UP)*0.018
		tri(root-w,top,root+w,Color("567e36").srgb_to_linear(),Vector2(6,1),UP*1.6)
		for j in 5:
			var petal := Vector3.RIGHT.rotated(UP,TAU*j/5.0)
			var edge := top+petal*0.072+UP*0.032
			var width := petal.cross(UP)*0.034
			tri(top,edge+width,edge-width,Color.WHITE,Vector2(8,1),UP*1.3)
