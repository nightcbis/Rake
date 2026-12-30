extends "res://scripts/ItemArt.gd"

func paint(id: String, slot: String) -> void:
	if slot=="Ring":
		_ring(id)
	else:
		_pendant(id)

func _ring(id: String) -> void:
	var metal := STEEL if id in ["glacier","iron_oath","starfall"] else GOLD
	var shine := ICE if metal==STEEL else LIGHT
	body += '<g transform="rotate(22 48 48)">'
	dot(48,55,27,"none",INK,18)
	dot(48,55,27,"none",metal,12)
	line("M17 56 A31 31 0 0 0 48 86 M69 56 Q68 72 52 76",shine,3)
	shape("M15 42 L23 23 43 23 38 32Z M81 42 L73 23 53 23 58 32Z",metal)
	match id:
		"copper_band","iron_oath":
			shape("M26 16 L34 9 H62 L70 16 66 32 30 32Z",metal)
			line("M31 17 H65 M33 26 H63",shine,3)
			if id=="iron_oath":
				gem(48,21,10)
		"wyrm_band":
			shape("M15 16 L33 19 28 7 47 17 64 6 62 19 81 13 70 29 56 34 48 43 33 33 23 31Z",metal)
			line("M24 22 L36 26 M72 21 L61 27",INK,3)
			gem(48,24,12)
		"fox_ring":
			shape("M24 7 L43 17 H53 L72 7 66 31 48 45 30 31Z",metal)
			line("M28 17 L39 26 M68 17 L57 26",shine,3)
			gem(48,24,13)
		"starfall":
			_star(48,23,21)
		"bloodstone":
			dot(48,23,18,metal,INK)
			dot(48,23,13,DYE,INK)
			line("M39 22 Q39 15 48 14",ICE,3)
		"glacier":
			shape("M19 11 L43 20 48 35 33 34Z M77 11 L53 20 48 35 63 34Z",STEEL)
			gem(48,21,15)
		_:
			gem(48,21,16)
			for x in [23,73]:
				dot(x,35,4,shine,INK)
	body += "</g>"

func _star(x: int, y: int, radius: int) -> void:
	body += '<g transform="translate(%d %d) scale(%s)">' % [x,y,radius/20.0]
	shape("M0 -21 L6 -8 16 -16 10 -4 22 0 9 5 15 16 5 10 0 22 -6 9 -17 15 -10 5 -22 0 -10 -5 -15 -16 -6 -9Z",GOLD)
	gem(0,0,9)
	body += "</g>"

func _pendant(id: String) -> void:
	var chain := "M10 9 Q14 34 48 41 Q81 34 86 9"
	line(chain,INK,7)
	line(chain,GOLD,4)
	line("M12 9 Q16 31 47 39",LIGHT,2)
	dot(48,40,8,"none",INK,7)
	dot(48,40,8,"none",GOLD,3.8)
	match id:
		"green_moon":
			shape("M21 53 Q46 81 75 53 Q73 84 48 87 Q23 84 21 53Z",GOLD)
			gem(48,54,13)
		"moonwell":
			shape("M56 42 A24 24 0 1 0 72 73 Q33 81 56 42Z",GOLD)
			gem(59,58,11)
		"blackthorn":
			shape("M22 44 L42 50 48 40 56 51 75 45 64 61 71 74 59 72 48 90 38 73 24 74 32 60Z",MAIL)
			gem(48,62,13)
		"sun_medal":
			_star(48,64,24)
		"last_breath":
			shape("M28 58 Q29 43 48 44 Q69 45 68 61 L65 70 57 74 56 84 39 84 38 74 29 69Z","#ffe2ac")
			dot(39,62,6,INK)
			dot(57,62,6,INK)
			line("M44 83 V77 M51 83 V77",INK,3)
		"rowan_token":
			shape("M48 43 Q83 62 48 88 Q14 63 48 43Z",DYE,"#ffdc87",4)
			line("M48 81 V53 M38 59 L48 69 60 56",LIGHT,3)
		"charm":
			shape("M48 46 Q73 30 71 60 Q68 72 48 87 Q26 71 25 57 Q24 32 48 46Z",DYE,"#ffdc87",4)
			line("M33 59 Q29 42 45 52",ICE,3)
		_:
			gem(48,64,20)
