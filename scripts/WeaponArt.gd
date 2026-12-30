extends "res://scripts/ItemArt.gd"

func paint(id: String, kind: String) -> void:
	match kind:
		"Staff": _staff(id)
		"Scythe": _scythe(id)
		"Sword": _sword(id)
		"Knife": _knife()

func _staff(id: String) -> void:
	# A long slender shaft and a large, open crown around a focus crystal.
	shape("M9 84 L61 24 68 30 16 91 9 91Z",HIDE)
	line("M13 85 L63 28","#ffd790",2.5)
	line("M25 67 L33 73 M31 60 L39 66 M50 38 L58 44","#4a2118",5)
	line("M25 66 L33 72 M31 59 L39 65 M50 37 L58 43",LIGHT,2.4)
	dot(12,86,5,GOLD,INK)
	body += '<g transform="translate(69 23) rotate(41) scale(0.82)">'
	match id:
		"birch_rod":
			shape("M-4 23 Q-5 15 -18 6 Q-25 -5 -16 -18 Q-16 1 -3 8 L5 7 Q19 -1 15 -19 Q27 -5 19 5 L5 22Z",HIDE)
			shape("M-11 13 Q-28 15 -29 1 Q-17 1 -11 13Z","#86c962")
			line("M-16 3 L-4 13 M17 0 L6 11",LIGHT,2.6)
		"storm_rod":
			shape("M-6 21 L-24 3 -18 -3 -20 -19 -9 -6 -14 0 0 11 14 0 8 -6 22 -21 19 -4 24 2 6 21Z",STEEL)
			line("M-21 2 L-5 17 M21 2 L6 17",ICE,2.5)
		_:
			shape("M-5 22 Q-28 12 -23 -9 L-14 -22 Q-20 1 0 12 Q20 1 14 -22 L23 -9 Q28 11 5 22Z",GOLD)
			shape("M-10 -9 L-2 -27 8 -9Z",GOLD)
			line("M-21 0 Q-18 12 -6 15 M21 0 Q18 12 6 15",LIGHT,2.5)
	gem(0,-4,12)
	shape("M-9 16 H9 L5 26 H-5Z",GOLD)
	line("M-6 18 H6",LIGHT)
	body += "</g>"

func _scythe(id: String) -> void:
	shape("M12 85 L32 48 41 13 50 12 41 52 20 90Z",HIDE)
	line("M16 84 L35 48 43 18","#ffcf8d",2.5)
	line("M22 65 L30 69 M26 58 L34 62 M34 37 L42 39",INK,5)
	line("M22 64 L30 68 M26 57 L34 61 M34 36 L42 38",LIGHT,2)
	# A deep concave cutting edge that sweeps back towards the grip.
	shape("M21 13 L42 8 C76 4 98 37 81 79 Q76 36 45 30 L31 28 18 34 27 21Z",STEEL)
	shape("M32 22 Q75 12 83 65 Q74 34 46 30 L31 28 18 34Z",ICE,"none")
	line("M43 13 Q74 9 83 38","#faffff",3)
	shape("M39 7 L52 9 48 34 33 32Z",GOLD)
	if id=="bone_lance":
		shape("M29 17 Q31 4 46 6 Q61 9 55 23 L48 27 44 36 33 33 33 26Z","#f3dfb2")
		dot(36,18,4,INK)
		dot(48,20,4,INK)
		line("M38 31 L39 27 M42 32 L43 28",INK,2)
	else:
		gem(42,19,10)

func _sword(id: String) -> void:
	shape("M7 80 L30 56 41 65 15 89Z",HIDE)
	line("M12 75 L21 82 M18 69 L27 76 M24 63 L33 70",LIGHT,2.5)
	shape("M24 55 L65 13 90 5 82 31 40 72Z",STEEL)
	shape("M27 56 L66 15 87 8 33 63Z",ICE,"none")
	line("M37 59 L75 21","#395770",2.5)
	if id=="sunbreaker":
		shape("M9 32 L28 41 31 53 44 65 55 66 66 88 43 80 14 51Z",GOLD)
		line("M33 44 L52 62 M52 44 L64 32",LIGHT,4)
	elif id=="redbrand":
		shape("M33 57 L69 20 80 16 41 63Z",DYE)
		shape("M9 41 L27 46 48 69 55 88 37 78 17 58Z",GOLD)
	else:
		shape("M7 48 L11 40 24 47 49 72 56 85 48 89 41 77 19 55Z",GOLD)
	gem(32,64,9)
	shape("M5 80 L13 77 20 84 16 91 6 90Z",GOLD)

func _knife() -> void:
	shape("M7 76 Q21 77 38 51 L48 62 Q37 82 14 89 L6 85Z",HIDE)
	line("M16 75 L21 84 M23 71 L29 80 M30 65 L36 74","#ffbf75",3)
	shape("M30 46 Q69 37 87 8 Q90 58 51 68Z",STEEL)
	shape("M44 57 Q73 52 85 23 Q78 55 53 65Z",ICE,"none")
	line("M42 49 Q66 43 78 29","#435072",3)
	shape("M18 45 L26 38 43 51 58 66 57 78 49 73 35 56Z",GOLD)
	gem(39,55,8)
	dot(12,81,5,GOLD,INK)
