extends Control

const Gems = preload("res://scripts/Gemcraft.gd")
var item: String

func _init(key: String) -> void:
	item = key
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	paint(self,size*0.5,minf(size.x,size.y)*0.46,item)

static func paint(canvas: Control, center: Vector2, radius: float, key: String) -> void:
	var hue := Gems.tint(key)
	if key==Gems.RUNE:
		var stone := PackedVector2Array()
		for i in 6:
			stone.append(center+Vector2.UP.rotated(i*TAU/6)*radius)
		canvas.draw_colored_polygon(stone,Color("3a2859"))
		stone.append(stone[0])
		canvas.draw_polyline(stone,hue,maxf(1,radius*0.055),true)
		var r := radius*0.48
		var rune := PackedVector2Array([center+Vector2(-r,-r),center+Vector2(r,-r),
			center+Vector2(-r,r),center+Vector2(r,r),center+Vector2(-r,-r)])
		canvas.draw_polyline(rune,hue.lightened(0.35),maxf(1.3,radius*0.1),true)
		return
	var sides: int = {"Green":6,"Blue":8,"Red":4,"Gold":5,"Silver":6}[key]
	var rim := PackedVector2Array()
	var table := PackedVector2Array()
	for i in sides:
		var dir := Vector2.UP.rotated(i*TAU/sides)
		if key=="Silver":
			dir = dir.rotated(PI/6)
		rim.append(center+dir*Vector2(0.91,1)*radius)
		table.append(center+(dir*0.49-Vector2(0.08,0.12))*radius)
	rim.append(rim[0])
	for i in sides:
		var j := (i+1)%sides
		var shade := Vector2.UP.rotated((i+0.5)*TAU/sides).dot(Vector2(-0.65,-0.75))
		var face := hue.lightened(shade*0.56) if shade>0 else hue.darkened(-shade*0.59)
		canvas.draw_colored_polygon(PackedVector2Array([rim[i],rim[i+1],table[i]]),face)
		canvas.draw_colored_polygon(PackedVector2Array([table[i],rim[i+1],table[j]]),face.darkened(0.23))
	canvas.draw_colored_polygon(table,hue.darkened(0.12))
	canvas.draw_polyline(rim,hue.lightened(0.39),maxf(1,radius*0.035),true)
	if radius>12:
		table.append(table[0])
		canvas.draw_polyline(table,Color(1,1,1,0.47),1,true)
		var star := center-Vector2(0.32,0.42)*radius
		for axis in [Vector2.RIGHT,Vector2.UP*1.35]:
			canvas.draw_line(star-axis*radius*0.16,star+axis*radius*0.16,Color.WHITE,radius*0.041,true)
