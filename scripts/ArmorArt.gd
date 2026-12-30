extends "res://scripts/ItemArt.gd"

# Material is the primary silhouette. Individual pieces have their own trim.
func paint(id: String, slot: String, material: String) -> void:
	match slot:
		"Helmet": _helmet(material,id)
		"Armor": _chest(material,id)
		"Legs": _legs(material,id)
		"Shoes": _boot(material,id)

# Staggered rows of scalloped links, sized to the panel they are sewn into.
func _links(x: int, y: int, columns: int, rows: int) -> void:
	for row in rows:
		var path := "M%d %d" % [x+4*(row%2),y+row*6]
		for col in columns-row%2:
			path += "q4 8 8 0"
		line(path,"#192635",4)
		line(path,"#bfd4e4",1.9)

func _helmet(material: String, id: String) -> void:
	match material:
		"Leather":
			# Segmented hide skullcap, open face, padded ear flaps and chin strap.
			shape("M16 51 Q22 86 53 83 L77 59 71 52 50 76 Q29 77 23 48Z",HIDE)
			shape("M12 47 Q10 13 43 9 Q83 6 84 47 L78 73 64 79 56 48 30 43 23 70 13 64Z",HIDE)
			shape("M15 37 Q20 13 44 12 Q31 20 33 37Z","#e99a53","none")
			shape("M33 40 Q32 17 45 9 L54 10 Q44 22 46 41Z",HIDE,"#4f2b20",2)
			line("M38 35 Q38 21 46 13 M19 53 L18 61","#ffcf83",2.5)
			shape("M10 36 Q49 30 85 43 L83 54 Q48 41 10 47Z","#642d20","#321d19",3)
			line("M13 38 Q50 33 82 45","#ffbe71",2.4)
			for i in 5:
				dot(17+14*i,40+absf(i-1)*1.6,2.1,LIGHT)
			shape("M57 47 L80 50 76 72 65 77 57 66Z",HIDE,"#401f18",2)
			line("M61 52 L63 64 67 70 73 67 75 55","#ffbf6b",2)
			gem(48,42,7)
			if id=="thorn_circlet":
				shape("M65 36 Q66 17 87 10 Q84 31 65 36Z",DYE)
				line("M65 36 L80 18","#c6ee9e")
		"Cloth":
			# Deep hood, draped shoulders and a folded contrasting lining.
			shape("M5 77 Q17 60 17 42 Q17 20 51 5 L74 18 Q83 24 79 48 L89 76 64 89 47 81 30 90Z",DYE)
			shape("M17 70 Q23 55 25 37 L48 17 67 37 74 68 48 79Z","#110f22","#ffd680",3)
			shape("M21 63 Q28 49 29 38 L48 23 41 37 34 62 47 77Z","#39305d","none")
			shape("M51 9 L72 22 77 45 65 28Z",DYE,"none")
			line("M12 76 L32 83 48 78 65 84 82 75 M27 29 Q36 17 49 12",LIGHT,2.6)
			if id=="twin_suns":
				shape("M19 30 L31 33 37 20 47 29 55 16 61 30 75 24 68 39 48 31 26 42Z",GOLD)
			gem(48,78,8)
		"Chain":
			shape("M5 76 L14 55 15 34 Q17 9 46 8 Q79 8 80 38 L82 59 91 77 68 89 44 83 22 89Z",MAIL)
			_links(23,24,6,2)
			_links(17,41,2,6)
			_links(63,41,2,6)
			_links(14,72,8,2)
			shape("M28 34 Q46 27 66 36 L62 61 48 69 32 61Z","#111422","#a1bacd",3)
			shape("M13 36 Q13 10 45 8 Q76 8 81 38 Q43 23 13 36Z",STEEL)
			line("M22 24 Q30 12 46 12",ICE,3)
			shape("M12 31 Q42 20 82 33 L81 41 Q43 29 13 39Z",GOLD)
			if id in ["helm","lion_crest"]:
				shape("M37 24 C31 4 57 -3 77 13 L89 33 Q69 16 56 23 L49 28Z",DYE)
				line("M43 18 Q49 4 70 13","#ffcc8a",3)
			if id!="watch_cap":
				shape("M39 29 L53 29 50 54 44 59 41 52Z",STEEL)
			if id=="oak_crown":
				shape("M14 32 L12 18 29 26 43 9 59 25 80 16 77 34 45 29Z",GOLD)
			gem(47,30,6)
		"Plate":
			shape("M12 44 Q10 9 47 6 Q82 9 84 40 L77 73 48 90 18 76Z",STEEL)
			shape("M12 36 L48 43 84 34 80 53 48 58 15 52Z",INK)
			shape("M13 49 L47 54 83 46 77 74 48 90 18 76Z",STEEL)
			shape("M41 8 L52 6 54 40 48 57 41 39Z",GOLD)
			line("M18 53 L48 60 78 51 M48 60 V85",ICE,3)
			for i in 3:
				line("M%d 64 l1 9 M%d 64 l-1 9" % [25+i*6,71-i*6],INK,3)

func _chest(material: String, id: String) -> void:
	match material:
		"Plate":
			shape("M19 19 L34 9 Q48 25 62 9 L79 18 69 57 79 79 48 89 17 79 26 57Z",STEEL)
			var plate := GOLD if id=="bronze_mail" else STEEL
			shape("M15 24 L28 13 48 25 68 13 81 24 72 51 48 65 24 51Z",plate)
			shape("M48 27 L70 19 68 46 48 60Z","#864221" if id=="bronze_mail" else "#354763","none")
			line("M27 21 L48 31 69 21 M48 31 V59 M23 66 L48 77 73 66",ICE,3)
			for side in 2:
				body += '<g transform="translate(96 0) scale(-1 1)">' if side else "<g>"
				shape("M5 39 L7 21 18 10 32 8 35 17 24 36Z",plate)
				line("M6 38 L23 34 34 16","#f5c670",4)
				line("M10 24 L20 14 29 12",ICE,3)
				body += "</g>"
			shape("M23 56 L48 66 73 56 74 65 48 75 22 65Z",GOLD)
			if id=="bastion":
				shape("M28 31 L48 39 68 31 60 45 48 54 35 44Z",GOLD)
			gem(48,43,9)
		"Chain":
			shape("M5 43 L9 21 31 10 Q48 27 65 10 L87 21 91 43 74 48 71 39 73 83 48 88 23 83 25 39 22 48Z",MAIL)
			_links(27,30,5,8)
			_links(10,26,2,3)
			_links(70,26,2,3)
			shape("M29 10 L36 7 Q48 17 60 7 L67 10 Q48 39 29 10Z",GOLD)
			line("M23 81 L48 85 73 81 M7 42 L20 46 M76 46 L89 42",LIGHT,2.5)
			_belt(23,54,50)
		"Leather":
			shape("M13 13 L32 7 47 26 62 7 82 13 Q69 30 77 41 L68 57 76 81 55 87 47 76 40 87 18 81 26 57 17 42 Q24 26 13 13Z",HIDE)
			shape("M14 13 L33 7 48 28 38 40 25 26Z","#71331e","#ffba71",2)
			shape("M62 7 L81 13 66 31 47 44 40 40Z",HIDE,"#ffd08a",2)
			line("M26 40 L32 59 M67 39 L61 58 M47 41 V76","#4d2018",3)
			line("M40 43 l14 7 -14 5 14 5 M26 77 L39 80 M57 80 L68 77","#ffd28c",2)
			if id=="rootguard":
				shape("M7 29 L16 14 29 5 38 7 28 24 14 39Z",DYE)
				shape("M58 6 L72 9 86 21 90 38 77 30 76 41 66 29Z",DYE)
				line("M15 30 L31 12 M67 14 L81 27",LIGHT)
				gem(48,40,7)
			elif id=="bramble_mail":
				shape("M7 32 Q12 6 36 7 L33 22 19 36 18 28Z",DYE)
				line("M12 28 L30 13",LIGHT)
			_belt(22,59,50)
		"Cloth":
			shape("M6 54 L11 22 32 9 Q48 20 64 9 L85 22 91 54 74 59 67 40 65 47 79 84 48 90 17 84 31 47 29 40 22 59Z",DYE)
			shape("M30 9 L40 8 55 32 48 42Z","#291d47","#ffda86",2)
			shape("M64 9 L56 8 33 44 45 46Z",DYE,"#ffda86",2)
			line("M12 29 L10 49 21 53 M83 29 L86 49 75 53 M24 80 Q48 87 72 80",LIGHT,2.6)
			line("M38 54 L29 78 M55 54 L65 78 M47 55 L46 86","#302448",4)
			shape("M28 43 L66 42 67 51 28 53Z",GOLD)
			if id=="deathless":
				shape("M34 52 L59 51 56 75 47 86 38 76Z","#24213e","#ffce7b",2)
			gem(47,48,7)

func _belt(x: int, y: int, width: int) -> void:
	body += '<g transform="translate(%d %d)">' % [x,y]
	shape("M0 0 H%d V10 H0Z" % width,"#522d27")
	line("M2 2 H%d" % (width-2),"#ee974e")
	line("M%d 0 h14 v10 h-14Z m5 5 h8" % (width/2-7), "#ffd17c",3)
	body += "</g>"

func _legs(material: String, id: String) -> void:
	if material=="Cloth":
		shape("M23 10 H73 Q74 19 82 44 Q84 61 72 75 L73 86 53 89 51 77 48 39 44 77 42 89 21 86 23 75 Q10 55 15 38Z",DYE)
		line("M32 23 Q14 53 31 71 M59 24 Q76 54 62 70 M41 24 L36 57","#cbc1ff",3)
		line("M22 75 L44 78 M53 78 L72 75","#edbd65",5)
		shape("M26 14 L68 14 60 47 48 59 36 47Z",DYE,"#ffce87",2.5)
		gem(48,34,8)
	else:
		for side in 2:
			body += '<g transform="translate(96 0) scale(-1 1)">' if side else "<g>"
			match material:
				"Leather":
					shape("M22 12 H49 L48 33 42 51 39 86 20 85 17 51 14 30Z",HIDE)
					line("M22 26 L25 51 26 80","#f8b973",2)
					shape("M15 29 L43 38 41 45 16 37Z","#542819","#361917",2)
					line("M33 36 L39 38 37 43 31 41Z",LIGHT)
					shape("M18 53 L29 47 42 52 38 63 28 67 19 62Z",HIDE)
					line("M20 74 L39 77 M21 81 L39 83","#48231c",4)
					if id!="duelist_legs":
						gem(29,56,5)
					if id=="shadowstep":
						shape("M14 21 L35 24 29 35 17 43Z","#39263f","#ffd679",2)
						line("M22 71 L31 76 38 70","#59e9cd",3)
				"Chain":
					shape("M22 13 H49 L48 33 42 54 39 85 17 85 17 54 13 32Z",MAIL)
					_links(18,25,3,4)
					_links(20,59,2,4)
					shape("M15 47 L44 47 41 56 18 58Z",GOLD if id=="gilded_legs" else STEEL)
					line("M19 82 L37 82",LIGHT,3)
					if id=="quilted_legs":
						shape("M14 24 L43 22 42 33 15 38Z",DYE)
					elif id=="ridge_pants":
						line("M16 46 L43 39","#9b562e",5)
				"Plate":
					shape("M17 15 H49 L44 49 40 86 16 84 19 49 11 25Z",STEEL)
					shape("M13 21 L45 24 40 42 26 47 14 37Z",STEEL)
					shape("M12 48 L28 40 44 48 36 61 23 61Z",STEEL)
					line("M17 50 L28 45 38 49 M28 61 L27 82",ICE,3)
					line("M18 80 L39 82","#ffcd77",4)
			body += "</g>"
	_belt(19,8,58)
	gem(48,13,5)

func _boot(material: String, id: String) -> void:
	match material:
		"Plate":
			shape("M32 9 L83 13 73 55 79 75 73 86 55 86 52 79 32 87 7 85 6 72 33 55 39 37Z",STEEL)
			shape("M34 14 L84 15 76 31 54 37 37 28Z",STEEL)
			shape("M37 33 L55 40 75 34 71 50 53 59 35 50Z",STEEL)
			line("M13 70 L28 67 35 80 M27 61 L42 61 50 76 M38 53 L55 56 63 72",INK,3)
			line("M10 80 H31 L57 72 74 75 M41 25 L55 30 77 25",LIGHT,3)
		"Chain":
			shape("M34 11 L81 11 73 54 79 73 75 85 57 85 53 78 30 86 8 83 7 71 33 55 39 39Z",MAIL)
			_links(40,25,4,5)
			_links(29,57,5,3)
			shape("M30 8 L85 8 81 24 35 23Z",STEEL)
			line("M35 13 H79",ICE,3)
			shape("M7 72 L24 63 38 76 53 71 78 71 76 84 58 84 53 79 30 87 8 84Z",STEEL)
			shape("M33 49 L75 52 74 61 30 57Z",HIDE)
			if id=="reed_sandals":
				line("M34 58 L51 74 M52 60 L42 76","#ffcf7e",4)
			elif id=="iron_treads":
				shape("M30 7 L85 7 79 29 55 37 34 29Z",STEEL)
				line("M36 22 L55 28 79 22 M20 68 L24 82 M30 70 L34 81",INK,3)
			gem(53,55,6)
		"Leather":
			shape("M32 11 L80 7 72 33 67 51 74 70 73 84 54 84 51 77 27 86 8 82 Q4 69 18 66 L33 56 40 39Z",HIDE)
			shape("M28 10 L84 6 79 26 53 30 48 24 34 30Z",HIDE)
			line("M34 14 L78 11 M13 75 Q31 72 40 63","#ffcc85",3)
			shape("M8 77 L28 79 53 70 74 71 73 85 54 85 52 79 29 88 8 84Z","#3f2420")
			line("M39 32 L70 42 M37 45 L65 52 M31 56 L62 64","#451c15",6)
			line("M40 30 L68 40 M37 43 L63 50 M32 54 L60 62","#e6984d",2)
			line("M43 44 L52 46 50 54 41 52Z",LIGHT,3)
			if id=="wild_hunt":
				shape("M27 8 L42 11 56 5 70 9 84 4 82 22 74 31 71 24 64 34 55 24 47 32 38 21 34 27Z","#ffe2b0")
				line("M39 14 L44 22 M53 12 L57 19 M74 12 L71 18","#ae6944",3)
			elif id=="wind_steps":
				shape("M61 49 L84 31 81 43 88 40 78 56 64 61Z",DYE)
				line("M65 55 L79 45",LIGHT)
			elif id=="fern_stride":
				shape("M59 37 Q58 12 89 14 Q84 36 59 37Z",DYE)
				line("M59 38 L79 21",LIGHT)
			gem(61,18,6)
		"Cloth":
			shape("M35 8 Q57 17 78 8 L74 24 78 34 69 43 72 51 65 61 Q81 85 57 85 L25 87 Q5 82 6 62 Q20 73 35 55 L42 44 35 34 41 26Z",DYE)
			line("M39 15 Q55 22 74 14 M41 33 Q54 40 72 34 M43 45 L66 51","#e6ccff",3)
			line("M31 60 Q49 73 68 65 M10 72 Q18 84 35 82 L60 80","#ffcd70",4)
			gem(51,62,7)
