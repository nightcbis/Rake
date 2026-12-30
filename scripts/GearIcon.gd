extends Control

# Draw in a 64-pixel square so the slot and the drag preview share the same art.
var item: String
const Catalog = preload("res://scripts/ItemCatalog.gd")
var accent: Color
var rarity_color: Color
var gear_kind := ""
var gear_slot := ""
var custom := false

func _init(id: String) -> void:
	item = Catalog.art(id)
	custom = id not in Catalog.STARTERS
	rarity_color = Catalog.tint(id)
	gear_kind = Catalog.gear_type(id)
	gear_slot = Catalog.ITEMS[id].slot
	# A dyed body and a rarity-colored rim distinguish pieces of the same type.
	accent = Color.from_hsv(float(Catalog.ITEMS.keys().find(id)*7%31)/31.0,0.65,0.94)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _face(coords: Array, fill: String, edge := "") -> void:
	var points := PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	var paint := Color(fill)
	if custom:
		paint = paint.lerp(accent*paint.v,0.58)
	draw_colored_polygon(points,paint)
	if edge:
		points.append(points[0])
		draw_polyline(points,Color(edge),1.6,true)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),rarity_color.darkened(0.55),true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*size.x/64.0)
	match item:
		"pike":
			draw_line(Vector2(7,57),Vector2(45,19),Color("965331"),6,true)
			draw_line(Vector2(5,56),Vector2(44,17),Color("f7c778"),1.8,true)
			_face([31,26,38,12,60,4,52,26,38,33],"9bbddd","d5faff")
			_face([31,26,38,12,59,5,36,29],"ecfaff")
			_face([26,26,29,23,41,35,38,39],"eab253","ffef9f")
			_face([30,31,20,28,8,35,16,35,12,43,22,38],"cb5b37","ffee8f")
		"wand":
			draw_line(Vector2(10,55),Vector2(42,22),Color("805030"),8,true)
			draw_line(Vector2(8,54),Vector2(40,22),Color("ffcf78"),2,true)
			_face([30,12,31,24,40,33,54,33,45,40,32,37,24,25],"d58b39","ffdd93")
			_face([36,19,43,6,56,6,59,19,49,28,40,26],"447ac4","fff2c7")
			_face([36,19,43,6,56,6,46,16],"f3ffff")
			_face([46,16,56,6,59,19,49,28],"87d3ff")
			draw_circle(Vector2(10,55),5,Color("ffd987"),false,2,true)
		"sword":
			_face([16,39,45,9,60,4,55,19,25,48],"6c93b1","cceaff")
			_face([16,39,45,9,60,4,21,43],"d6f1ff")
			_face([21,43,60,4,50,17,25,44],"8cc4dc")
			_face([7,54,18,40,24,46,10,58],"69393f","d5954b")
			_face([4,53,10,50,14,55,10,61,4,59],"c77f32","ffe5a0")
			_face([6,30,16,33,23,41,31,48,34,58,27,54,22,47,16,42,10,38],"b37731","ffe197")
			_face([14,42,20,36,28,44,22,50],"229db8","ffe2a1")
			_face([17,41,20,38,23,42,19,43],"b8ffff")
		"leggings":
			_face([13,7,51,7,54,24,49,56,35,57,32,28,28,57,15,56,10,24],"343958","ceb0a4")
			_face([11,9,53,9,52,16,12,16],"825033","e1af65")
			_face([25,8,39,8,38,16,26,16],"d99845","ffe4a3")
			_face([29,10,35,10,35,14,29,14],"664027")
			for side in [-1,1]:
				draw_set_transform(Vector2(32,0)*size.x/64.0,0,Vector2(side,1)*size.x/64.0)
				_face([4,20,21,18,20,31,12,37,4,31],"66669a","aab9e2")
				_face([12,20,21,18,20,29,12,35],"444d7e")
				_face([3,34,12,38,21,33,20,43,12,47,4,43],"526590","ebc080")
				_face([5,45,12,49,19,45,18,57,5,57],"485882","aab9e2")
				_face([6,21,11,21,10,31,6,28],"b8c2f0")
		"helm":
			_face([23,19,21,9,28,3,44,4,54,11,58,20,45,15,38,16,34,23],"a03133","f48762")
			_face([23,13,28,5,41,6,32,9,29,15],"ff9258")
			_face([11,33,14,22,25,14,37,13,49,19,53,33,49,51,37,59,18,54],"41536c","e5c181")
			_face([13,31,17,21,28,15,37,15,35,35],"8cb5c9")
			_face([18,27,22,20,29,18,23,27],"dff8ff")
			_face([11,30,36,36,53,29,52,38,37,44,12,38],"111a2b","ffcf78")
			_face([32,15,37,13,41,16,40,35,37,55,33,35],"c48235","ffe099")
			_face([16,40,28,44,30,55,20,51],"7490a7")
			for i in 3:
				draw_line(Vector2(20+i*4,42+i),Vector2(21+i*4,49+i),Color("22334b"),1.8,true)
		"ring":
			var center := Vector2(30,37)
			draw_circle(center,18,Color("9e562b"),false,9,true)
			draw_circle(center-Vector2(1,2),18,Color("e9ab4e"),false,6,true)
			draw_arc(center-Vector2(1,2),20,1.3,3.8,28,Color("fff2ad"),2.5,true)
			draw_arc(center,15.2,0.2,1.75,16,Color("ffd987"),1.7,true)
			_face([21,17,31,5,47,7,55,18,43,33,27,26],"b0602a","ffe69c")
			_face([25,17,33,8,45,10,51,18,42,29,30,24],"a12b29","ffac55")
			_face([25,17,33,8,45,10,41,17,33,19],"fc6740")
			_face([41,17,51,18,42,29],"ef4428")
			_face([29,15,34,9,40,11,34,13],"fff1c8")
		"vest":
			_face([11,13,22,6,25,12,32,16,39,12,42,6,53,13,48,29,45,40,49,53,32,59,15,53,19,40,16,29],"263d58","dcb275")
			_face([16,17,22,12,32,20,42,12,48,17,45,32,32,39,19,32],"5596b3","bddedf")
			_face([32,20,42,12,48,17,45,32,32,39],"39627f")
			_face([7,13,19,6,24,9,17,22,5,25],"6d98b2","ffda90")
			_face([57,13,45,6,40,9,47,22,59,25],"486e90","ffda90")
			_face([18,37,32,42,46,37,46,43,32,48,18,43],"815332","e3bc76")
			_face([32,21,36,26,32,36,28,26],"ffe39c")
			_face([32,40,37,44,32,49,27,44],"5ac5db","ffdc8c")
			draw_line(Vector2(19,50),Vector2(32,55),Color("85acc4"),2,true)
		"boots":
			for i in 2:
				draw_set_transform(Vector2(3+17*i,2+9*i)*size.x/64.0,0,Vector2.ONE*size.x/64.0)
				var leather := "aa5a34" if i else "743f32"
				_face([12,8,32,6,27,32,34,40,33,48,20,49,18,46,10,51,1,50,1,43,12,34,14,24],leather,"e3a165")
				_face([12,9,23,9,19,34,11,39,15,28],"d48849" if i else "915335")
				_face([9,6,34,4,33,13,11,16],"6c3e2d","ffca78")
				_face([12,29,28,26,28,31,12,34],"57352d","daa760")
				_face([0,47,14,45,22,42,34,43,34,49,22,50,19,47,12,52,1,52],"382429","b37b4c")
				draw_rect(Rect2(15,27,6,6),Color("ffdb82"),false,2)
		"charm":
			draw_arc(Vector2(32,4),21,0.15,PI-0.15,22,Color("c58541"),3,true)
			draw_arc(Vector2(32,4),20,0.15,PI-0.15,22,Color("ffdf8d"),1.3,true)
			draw_circle(Vector2(32,26),5,Color("ffde89"),false,2,true)
			_face([32,25,49,37,45,51,32,61,19,51,15,37],"835932","ffdb8b")
			_face([32,29,45,39,42,49,32,57,22,49,19,39],"0c7763","9ff7c5")
			_face([32,29,19,39,28,41,35,37],"7ceabd")
			_face([32,57,28,41,35,37,42,49],"1ab497")
			_face([32,57,22,49,28,41],"084745")
			_face([22,38,32,30,29,36],"e8ffde")
	# Type marks make armor and weapon families readable at a glance.
	var type_colors: Dictionary = {"Plate":Color("d6e5f0"),"Chain":Color("9cb3c4"),"Leather":Color("c98b5b"),"Cloth":Color("b98de0"),
		"Sword":Color("f5d477"),"Knife":Color("d8e6ff"),"Scythe":Color("b9e3ff"),"Staff":Color("a88cff")}
	var type_color: Color = type_colors.get(gear_kind,Color.TRANSPARENT)
	if type_color.a>0:
		draw_circle(Vector2(56,56),5,type_color)
		draw_circle(Vector2(56,56),5,Color("17202b"),false,1.2,true)
	_draw_material_detail()

func _draw_material_detail() -> void:
	if gear_kind not in ["Plate","Chain","Leather","Cloth"]:
		return
	var dark := Color("1b2430")
	var light := Color("f4d18a")
	match gear_kind:
		"Plate":
			if gear_slot=="Helmet":
				draw_line(Vector2(15,31),Vector2(49,31),light,2.2,true)
				draw_line(Vector2(21,19),Vector2(19,49),dark,2,true)
				draw_line(Vector2(43,18),Vector2(46,49),dark,2,true)
			elif gear_slot=="Armor":
				draw_line(Vector2(32,20),Vector2(32,53),light,2.3,true)
				draw_line(Vector2(18,34),Vector2(46,34),dark,2,true)
			else:
				draw_line(Vector2(21,16),Vector2(18,52),light,2,true)
				draw_line(Vector2(43,16),Vector2(46,52),light,2,true)
		"Chain":
			for y in [25,33,41,49]:
				for x in [22,30,38,46]:
					draw_arc(Vector2(x,y),3,0,TAU,10,Color("d4e5ef"),1.2,true)
		"Leather":
			if gear_slot=="Helmet":
				draw_line(Vector2(19,23),Vector2(46,48),Color("e3a165"),2.4,true)
				draw_line(Vector2(45,23),Vector2(19,48),Color("6e3828"),2.4,true)
			else:
				draw_line(Vector2(18,18),Vector2(46,53),Color("e3a165"),2.5,true)
				draw_line(Vector2(46,18),Vector2(18,53),Color("6e3828"),2.5,true)
		"Cloth":
			for x in [21,28,35,42]:
				draw_line(Vector2(x,17),Vector2(x-3,53),Color("e0b8ec"),1.8,true)
