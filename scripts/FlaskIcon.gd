extends Control

const Art = preload("res://scripts/ItemArt.gd")
const TINTS := [Color("ff8396"),Color("78c9ff"),Color("ffab54")]
var tint := Color.WHITE:
	set(value):
		tint = value
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	var kind := TINTS.find(tint)
	var key := "potion_"+str(kind)
	if not Art.textures.has(key):
		var art := Art.new()
		art.accent = tint if kind<0 else Color(["fa1746","177bff","ff7209"][kind])
		var outline: String
		var liquid: String
		match kind:
			1:
				outline = "M37 22 H59 V34 L77 59 71 81 48 91 25 81 19 59 37 34Z"
				liquid = "M33 48 Q48 54 63 48 L71 60 66 77 48 85 30 77 25 60Z"
			2:
				outline = "M36 22 H60 V33 L79 42 73 83 48 89 23 83 17 42 36 33Z"
				liquid = "M23 47 Q48 53 73 47 L68 78 48 83 28 78Z"
			_:
				outline = "M36 22 H60 V32 A31 31 0 1 1 36 32Z"
				liquid = "M24 49 Q48 55 72 49 A26 26 0 1 1 24 49Z"
		art.shape(outline,"#132237",Art.INK,8)
		art.line(outline,Art.ICE,3)
		art.shape(liquid,Art.DYE,"#"+tint.to_html(false),3)
		art.shape("M33 6 H63 L59 21 H37Z",Art.HIDE)
		art.shape("M29 16 H67 V27 H29Z",Art.GOLD)
		art.line("M34 19 H55",Art.LIGHT,3)
		art.line("M31 62 Q30 52 38 44",Art.ICE,5)
		art.dot(55,71,4,"#"+tint.lightened(0.45).to_html(false))
		art.cache_texture(key)
	if Art.textures.has(key):
		draw_texture_rect(Art.textures[key],Rect2(Vector2.ZERO,size),false)
