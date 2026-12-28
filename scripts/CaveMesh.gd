extends RefCounted

# A chunk shares one draw call. UV.x selects stone, floor, crystal or organic
# material, UV.y controls moisture or light. Geometry is in court coordinates.
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var masks := PackedVector2Array()
var rng: RandomNumberGenerator

func _init(random: RandomNumberGenerator) -> void:
	rng = random

func finish(parent: Node3D, material: ShaderMaterial) -> void:
	if vertices.is_empty():
		return
	var instance := MeshInstance3D.new()
	instance.mesh = build_mesh()
	instance.material_override = material
	parent.add_child(instance)

func build_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = masks
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color, mask: Vector2, soften := Vector3.ZERO) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	n = (n + soften).normalized()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	for i in 3:
		normals.append(n)
		colors.append(tint)
		masks.append(mask)

func ground(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, wet: Vector3) -> void:
	var n := ((c-a).cross(b-a).normalized() + Vector3.UP*1.6).normalized()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	colors.append(ca)
	colors.append(cb)
	colors.append(cc)
	for i in 3:
		normals.append(n)
		masks.append(Vector2(0,wet[i]))

# Loft independently fractured rings around a sloping axis. The wide base
# buries the lower seam, while the top ring forms a broken crown or a tip.
func formation(p: Vector3, size: Vector3, tint: Color, kind := 0, lean := Vector3.ZERO, glow := 0.0) -> void:
	var facets := 6 if kind == 2 or kind == 3 else rng.randi_range(5,8)
	var angle := rng.randf_range(0.0,TAU)
	var profile: Array
	match kind:
		1: profile = [Vector2(0,1.12),Vector2(0.32,1.0),Vector2(0.74,0.89),Vector2(0.94,0.68),Vector2(1,0.02)]
		2: profile = [Vector2(0,1),Vector2(0.78,0.85),Vector2(1,0.01)]
		3: profile = [Vector2(0,1.03),Vector2(0.94,1),Vector2(1,0.88),Vector2(1.01,0.01)]
		4: profile = [Vector2(0,1),Vector2(0.44,0.61),Vector2(0.83,0.22),Vector2(1,0.01)]
		_: profile = [Vector2(0,1),Vector2(0.63,0.86),Vector2(1,0.08)]
	var directions: Array[Vector3] = []
	for i in facets:
		var t := angle+TAU*i/facets
		var r := 1.0 if kind in [2,3] else rng.randf_range(0.76,1.2)
		directions.append(Vector3(cos(t)*size.x,0,sin(t)*size.z)*r)
	var prev: Array[Vector3] = []
	for k in profile.size():
		var level: Vector2 = profile[k]
		var row: Array[Vector3] = []
		for i in facets:
			var jitter := 0.0 if kind in [2,3] or k == 0 else rng.randf_range(-0.09,0.09)
			var width := level.y * (1.0 if kind in [2,3] else rng.randf_range(0.85,1.14))
			row.append(p + directions[i]*width + lean*level.x + Vector3.UP*size.y*(level.x+jitter))
		if k > 0:
			var shade := lerpf(0.52,1.12,level.x)
			var mask := Vector2(2,glow*level.x) if kind == 2 else Vector2(1,0.49-level.x*0.24)
			for i in facets:
				var j := (i+1)%facets
				var col := tint*shade*rng.randf_range(0.84,1.12)
				var soft := directions[i].normalized()*0.32 if kind == 1 else Vector3.ZERO
				tri(prev[i],prev[j],row[i],col,mask,soft)
				tri(row[i],prev[j],row[j],col,mask,soft)
		prev = row
	for i in range(1,facets-1):
		tri(prev[0],prev[i],prev[i+1],tint,Vector2(2,glow) if kind == 2 else Vector2(1,0.0))

func fern(p: Vector3, height: float, tint: Color) -> void:
	for i in 8:
		var angle := TAU*i/8.0 + rng.randf_range(-0.2,0.2)
		var d := Vector3(sin(angle),0,cos(angle))
		var h := height*rng.randf_range(0.52,1.1)
		var spread := d.cross(Vector3.UP)*h*0.072
		var col := tint*rng.randf_range(0.48,1.1)
		var low := p
		var last_width := spread*0.08
		var rise := rng.randf_range(0.3,1.0)
		for j in range(1,5):
			var t := j*0.25
			var high := p+d*h*t+Vector3.UP*h*(t*rise+sin(t*PI)*0.43)
			var width := spread*(sin(t*PI)+0.01)
			var mask := Vector2(3,0.03)
			var green := col*(0.46+t*0.63)
			tri(low-last_width,high-width,low+last_width,green,mask)
			tri(low+last_width,high-width,high+width,green,mask)
			last_width = width
			low = high

func mushroom(p: Vector3, height: float, tint: Color) -> void:
	var cap := p+Vector3.UP*height+Vector3.RIGHT*rng.randf_range(-0.15,0.15)*height
	var size := height*rng.randf_range(0.39,0.68)
	var stem := Vector2(3,0.05)
	var white := Color("af9086").srgb_to_linear()
	var rim := cap-Vector3.UP*size*0.55
	var shade := tint*rng.randf_range(0.3,0.68)
	for i in 11:
		var a := Vector3(cos(TAU*i/11.0),0,sin(TAU*i/11.0))*size
		var b := a.rotated(Vector3.UP,-TAU/11.0)
		var top := cap-Vector3.UP*size*0.12
		tri(p+a*0.22,p+b*0.22,rim+a*0.1,white,stem)
		tri(rim+a*0.1,p+b*0.22,rim+b*0.1,white,stem)
		tri(rim+a,rim+b,top+a*0.64,shade,Vector2(3,0.29))
		tri(top+a*0.64,rim+b,top+b*0.64,shade,Vector2(3,0.29))
		tri(top+a*0.64,top+b*0.64,cap,shade*0.8,Vector2(3,0.23))
		var lower := rim-Vector3.UP*size*0.08
		tri(rim+a,lower+a,rim+b,tint,Vector2(3,1.1))
		tri(rim+b,lower+a,lower+b,tint,Vector2(3,1.1))
		tri(lower+a,lower-Vector3.UP*size*0.14,lower+b,tint.lightened(0.08),Vector2(3,1.5))

func arch(center: Vector3, tint: Color) -> void:
	# A broken stone vault around each seal, with radial wedge joints.
	for i in 15:
		var a := PI*i/15.0+0.006
		var b := PI*(i+1)/15.0-0.006
		var outer := rng.randf_range(3.43,3.8)
		var crown := center+Vector3.UP*1.72
		var side := Vector3.BACK*rng.randf_range(0.41,0.58)
		var points: Array[Vector3] = []
		for pair in [Vector2(a,2.77),Vector2(b,2.77),Vector2(b,outer),Vector2(a,outer)]:
			points.append(crown+Vector3(cos(pair.x),sin(pair.x)*0.78,0)*pair.y)
		var color := tint*rng.randf_range(0.68,1.2)
		var mask := Vector2(1,0.08)
		for j in 4:
			var u := points[j]
			var v := points[(j+1)%4]
			tri(u+side,v+side,u-side,color,mask)
			tri(v+side,v-side,u-side,color,mask)
		for sign_z in [-1,1]:
			var offset: Vector3 = side*sign_z
			tri(points[0]+offset,points[1]+offset,points[2]+offset,color,mask)
			tri(points[2]+offset,points[3]+offset,points[0]+offset,color,mask)
	for sign_x in [-1,1]:
		for j in 4:
			formation(center+Vector3(sign_x*3.2,j*0.49-0.12,0),Vector3(0.76,0.64,0.83),tint,3)

func vine(origin: Vector3, length: float, tint: Color) -> void:
	var p := origin
	var width := Vector3.RIGHT*0.026
	for i in 10:
		var q := p+Vector3(rng.randf_range(-0.09,0.09),-length*0.1,rng.randf_range(-0.06,0.06))
		var bark := Color("51482a").srgb_to_linear()
		tri(p-width,p+width,q+width,bark,Vector2(3,0))
		tri(p-width,q+width,q-width,bark,Vector2(3,0))
		var side := 1.0 if i%2 == 0 else -1.0
		var point := q+Vector3(side*rng.randf_range(0.11,0.29),-0.18,0.17)
		var mid := q.lerp(point,0.52)
		var leaf := Vector3(side*0.09,0.09,0)
		tri(q,mid+leaf,point,tint,Vector2(3,0.02))
		tri(q,point,mid-leaf,tint*0.63,Vector2(3,0.02))
		p = q

func lantern(p: Vector3) -> void:
	var iron := Color("422c20").srgb_to_linear()
	var bronze := Color("a5814b").srgb_to_linear()
	for i in 6:
		var a := Vector3(cos(TAU*i/6.0),0,sin(TAU*i/6.0))*0.195
		var b := a.rotated(Vector3.UP,-TAU/6.0)
		var h := Vector3.UP*0.46
		var glass := Color("ffaf48").srgb_to_linear()
		tri(p+a,p+b,p+a+h,glass,Vector2(3,3.8))
		tri(p+a+h,p+b,p+b+h,glass,Vector2(3,3.8))
		tri(p+a*1.52+h,p+b*1.52+h,p+h*1.46,iron,Vector2(3,0))
		formation(p+a*1.04,Vector3(0.026,0.51,0.026),iron,3)
	for y in [-0.06,0.42]:
		formation(p+Vector3.UP*y,Vector3(0.255,0.087,0.255),bronze,3)
	formation(p+Vector3.UP*0.625,Vector3(0.059,0.12,0.059),bronze,3)
