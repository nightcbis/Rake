extends "res://scripts/ItemArt.gd"

const Catalog = preload("res://scripts/CraftingCatalog.gd")

# The upper corner of the cutting edge is (7, 25) on the 160-unit canvas.
const SALVAGE_HOTSPOT := Vector2(3,10)
const SALVAGE_SVG := """
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 160 160">
<defs>
<linearGradient id="steel" x1="0%" y1="0%" x2="95%" y2="70%">
  <stop offset="0%" stop-color="#f4ffff"/>
  <stop offset="25%" stop-color="#bbd6e5"/>
  <stop offset="50%" stop-color="#6f91aa"/>
  <stop offset="75%" stop-color="#435d79"/>
  <stop offset="100%" stop-color="#193353"/>
</linearGradient>
<linearGradient id="gilt" x1="0%" y1="0%" x2="95%" y2="70%">
  <stop offset="0%" stop-color="#fff1a4"/>
  <stop offset="25%" stop-color="#f4b843"/>
  <stop offset="50%" stop-color="#99511b"/>
  <stop offset="75%" stop-color="#c17424"/>
  <stop offset="100%" stop-color="#fff09c"/>
</linearGradient>
<linearGradient id="edge" x1="0%" y1="0%" x2="95%" y2="70%">
  <stop offset="0%" stop-color="#f9ffff"/>
  <stop offset="33%" stop-color="#d0f5ff"/>
  <stop offset="67%" stop-color="#ffffff"/>
  <stop offset="100%" stop-color="#95bed1"/>
</linearGradient>
<linearGradient id="wood" x1="10%" y1="95%" x2="86%" y2="8%">
  <stop offset="0%" stop-color="#f3b760"/>
  <stop offset="25%" stop-color="#c7752d"/>
  <stop offset="50%" stop-color="#ac5122"/>
  <stop offset="75%" stop-color="#703017"/>
  <stop offset="100%" stop-color="#49201c"/>
</linearGradient>
<linearGradient id="leather" x1="0%" y1="0%" x2="95%" y2="70%">
  <stop offset="0%" stop-color="#391e1a"/>
  <stop offset="33%" stop-color="#9c5e3d"/>
  <stop offset="67%" stop-color="#522624"/>
  <stop offset="100%" stop-color="#341b20"/>
</linearGradient>
<linearGradient id="night" x1="0%" y1="0%" x2="95%" y2="70%">
  <stop offset="0%" stop-color="#6487a3"/>
  <stop offset="33%" stop-color="#354d6b"/>
  <stop offset="67%" stop-color="#152439"/>
  <stop offset="100%" stop-color="#405471"/>
</linearGradient>
</defs>
<g stroke="#0b101e" stroke-linecap="round" stroke-linejoin="round" stroke-width="4.3">
<!-- Curved ash haft and hand-wrapped grip -->
<path fill="url(#wood)" d="M37 24 L50 14 Q66 37 75 55 C92 84 107 99 129 114 Q138 121 150 122 L154 134 L142 150 L130 151 C127 139 118 132 108 124 Q76 99 60 66 Z"/>
<path fill="none" stroke="#ffcb76" stroke-width="3.5" d="M63 62 Q80 100 116 124 M82 84 Q89 96 99 102"/>
<path fill="none" stroke="#703320" stroke-width="2.5" d="M74 67 Q87 90 108 106 M72 78 L81 92"/>
<path fill="url(#leather)" d="M102 116 L117 102 Q127 113 145 121 L132 141 Q117 128 102 116Z"/>
<path fill="none" stroke="#d49764" stroke-width="3" d="M112 123 L121 107 M119 129 L129 112 M126 134 L137 117"/>
<path fill="url(#gilt)" stroke-width="3.3" d="M98 113 L113 99 119 104 104 120Z M128 141 L144 119 152 123 136 148Z"/>
<!-- Steel butt, socket and broad flared edge -->
<path fill="url(#gilt)" d="M53 61 L72 47 82 62 61 78Z"/>
<path fill="url(#night)" d="M37 31 L74 5 97 30 85 43 75 45 63 58 45 67Z"/>
<path fill="url(#steel)" stroke-width="3.2" d="M64 13 L76 5 97 30 86 39Z"/>
<path fill="#effaff" stroke="none" d="M67 13 L76 7 92 27 76 14 71 17Z"/>
<path fill="url(#steel)" d="M7 25 Q32 35 48 22 L59 18 79 46 63 63 Q52 70 56 94 L54 107 Q13 90 7 25Z"/>
<path fill="#243f58" stroke="none" d="M42 43 L59 28 75 46 59 59 Q49 68 51 84 L38 67Z"/>
<path fill="url(#edge)" stroke="#273d54" stroke-width="2.4" d="M7 25 L18 31 Q25 69 54 88 L54 107 Q12 90 7 25Z"/>
<path fill="none" stroke="#ffffff" stroke-width="3.4" d="M10 31 Q14 72 49 101"/>
<path fill="none" stroke="#f8ffff" stroke-width="2.8" d="M22 33 Q37 36 49 25 M30 41 L44 38"/>
<path fill="url(#night)" d="M39 24 L57 13 83 44 64 61Z"/>
<path fill="none" stroke="#91b4ca" stroke-width="3" d="M43 25 L56 18 76 42"/>
<circle cx="60" cy="36" r="8" fill="url(#gilt)" stroke-width="2.7"/>
<circle cx="58.5" cy="34" r="2.8" fill="#fff6c1" stroke="none"/>
</g>
</svg>
"""

static func salvage_cursor() -> Texture2D:
	if not textures.has("craft:salvage"):
		var image := Image.new()
		if image.load_svg_from_string(SALVAGE_SVG)!=OK:
			push_error("Cannot render the salvage axe")
			return null
		textures["craft:salvage"] = ImageTexture.create_from_image(image)
	return textures["craft:salvage"]

static func icon(id: String) -> TextureRect:
	var key := "craft:"+id
	if not textures.has(key):
		var art := new()
		art.accent = Catalog.color(id)
		art._paint(id)
		art.cache_texture(key)
	var view := TextureRect.new()
	view.texture = textures.get(key)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

func _paint(id: String) -> void:
	match id:
		"Common Material": _ingots()
		"Uncommon Material": _crystals()
		"Rare Material": _sun()
		"Unique Material": _rune()
		"Legendary Material": _feather()
		"ember_core": _ember()
		"moon_shard": _moon()
		"horn_of_thor": _horn()

func _ingots() -> void:
	for offset in [Vector2(3,30),Vector2(31,40),Vector2(17,14)]:
		body += '<g transform="translate(%d %d)">' % [offset.x,offset.y]
		shape("M3 27 L8 13 34 2 54 8 59 22 25 42 1 32Z",STEEL)
		shape("M8 13 L34 2 54 8 26 21 Z",DYE,ICE,1.8)
		shape("M26 21 L54 8 59 22 25 42Z",MAIL,INK,1.5)
		line("M5 29 L23 36 M28 23 L53 11",ICE,2.2)
		line("M23 13 L32 9 39 11 30 15Z","#627492",1.5)
		body += "</g>"

func _crystals() -> void:
	for crystal in [[28,74,-29,0.78],[66,79,31,0.75],[46,86,6,1.06]]:
		body += '<g transform="translate(%d %d) rotate(%d) scale(%s)">' % crystal
		shape("M-12 -6 L-16 -55 0 -75 15 -52 11 -9 0 0Z",DYE,"#142449")
		shape("M-16 -55 L0 -75 -3 -48Z",ICE,"none")
		shape("M-3 -48 L15 -52 11 -9 0 0Z","#3574cd","none")
		line("M-15 -55 L-3 -48 14 -52 M-3 -48 L0 -2","#b4edff",2)
		line("M-10 -46 L-9 -24",ICE,3)
		body += "</g>"
	line("M68 13 V29 M60 21 H76",ICE,3)

func _sun() -> void:
	for i in 8:
		body += '<g transform="rotate(%d 48 48)">' % (45*i)
		shape("M37 31 L48 4 59 31Z" if i%2==0 else "M37 31 L48 12 59 31Z",DYE,"#754311",2.5)
		line("M42 25 L48 13","#fff9bf",2.8)
		body += "</g>"
	dot(48,48,25,GOLD,"#6e3f15",3)
	shape("M48 27 L65 37 66 57 48 69 30 57 31 37Z",DYE,"#fff9b0",2)
	shape("M48 27 L53 43 66 57 47 54 30 57 42 42Z","#ffe555","none")
	shape("M48 32 L52 44 61 48 52 51 48 63 44 51 35 48 44 44Z","#fffdd2","none")

func _rune() -> void:
	shape("M12 27 L28 10 69 6 84 23 78 71 59 88 23 82 10 68Z",DYE)
	shape("M22 30 L33 17 65 13 77 25 70 66 56 77 27 72 18 62Z","#3f286c","#c081ff",3)
	line("M23 81 L29 72 M56 78 L59 87 M78 70 L69 65 M69 8 L65 15","#8442b0",3)
	for stroke in [["#a042ec",10],["#f2cdff",4]]:
		line("M48 23 L61 39 46 55 33 39Z M46 55 L45 68 M33 55 L45 63 60 54",stroke[0],stroke[1])
	dot(47,39,4,ICE)

func _feather() -> void:
	shape("M13 78 Q9 59 23 37 L25 51 Q27 25 48 17 L44 30 Q62 12 89 6 Q89 29 76 41 L61 46 79 46 Q70 61 50 64 L60 68 Q45 81 13 78Z",DYE,"#652518",3)
	shape("M16 74 Q46 35 87 9 Q83 32 67 39 L48 46 63 46 Q52 56 35 61 L48 61 Q36 72 16 74Z","#ff9228","none")
	line("M8 89 Q40 44 79 16","#813d1b",7)
	line("M8 89 Q40 44 79 16 M27 66 L33 42 M42 50 L66 42 M45 47 L53 27 M27 66 L49 61","#fff1a7",3)
	line("M17 16 V31 M10 23 H24 M78 63 V78 M71 70 H85","#ffca68",3)

func _ember() -> void:
	shape("M48 91 Q8 87 12 48 L23 57 Q15 32 38 16 L36 36 Q53 24 48 3 Q75 20 68 44 L81 31 Q96 83 48 91Z",DYE,"#7f271a")
	shape("M46 86 Q11 73 32 42 L36 57 Q57 36 56 23 Q70 43 60 55 L74 47 Q85 82 46 86Z","#ffb022","none")
	shape("M26 64 L39 46 59 45 74 64 63 83 43 88 28 79Z","#552332","#ffdb69",3)
	shape("M35 64 L49 49 64 65 50 81Z","#fff4a8","#ff7623",4)
	line("M34 64 L26 61 M41 52 L37 44 M63 67 L73 62 M50 81 L53 87","#ffb347",3)
	dot(24,22,3,"#ffab3b")
	dot(73,15,2.5,"#ffd368")

func _moon() -> void:
	shape("M61 6 Q25 28 46 57 Q64 77 89 56 Q80 91 41 87 Q8 81 7 47 Q9 10 61 6Z",DYE,"#264676",3)
	shape("M58 8 L28 28 23 53 39 73 66 76 85 61 Q68 97 29 81 L12 58 16 31Z","#539ad1","none")
	line("M57 8 L28 28 23 53 39 73 66 76 86 59 M28 28 L16 29 M23 53 L11 58 M39 73 L29 80 M66 76 L70 81",ICE,2)
	shape("M65 19 L70 34 84 39 70 44 65 58 60 44 46 39 60 34Z",ICE,"#74bef7",2)
	dot(84,17,3,LIGHT)
	dot(44,23,2,ICE)

func _horn() -> void:
	shape("M12 36 L54 10 Q51 52 68 63 Q78 71 89 56 Q86 91 55 86 Q22 80 12 36Z","#eed09c")
	shape("M16 39 L28 35 Q43 84 77 78 Q42 99 16 39Z","#a76638","none")
	line("M47 24 Q44 59 65 72","#fffae0",5)
	shape("M12 33 Q7 19 29 10 Q46 2 55 11 L58 26 Q43 21 20 46Z",GOLD)
	shape("M12 33 Q5 20 30 9 Q49 2 55 11 Q58 22 36 31 Q16 41 12 33Z","#45232a",GOLD,5)
	line("M17 28 Q20 20 36 14","#ac6033",3)
	shape("M26 60 Q36 42 55 42 L58 52 Q44 53 34 70Z",GOLD,INK,2)
	shape("M61 83 L68 63 Q81 70 89 55 Q91 79 73 86Z",GOLD,INK,2)
	accent = Color("4cc6ff")
	gem(40,54,8)
