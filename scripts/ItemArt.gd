extends RefCounted

# Small vector illustrations on a 96-unit canvas. Rasterize once per design,
# then reuse the mipmapped texture in the bag, shop, pickup and drag previews.
const INK := "#191522"
const STEEL := "url(#steel)"
const GOLD := "url(#gold)"
const HIDE := "url(#hide)"
const MAIL := "url(#mail)"
const DYE := "url(#dye)"
const LIGHT := "#fff1bd"
const ICE := "#e6faff"
static var textures: Dictionary[String,Texture2D] = {}

var body := ""
var accent := Color("40bace")

func _gradient(id: String, colors: Array) -> String:
	var result := '<linearGradient id="%s" x1="0" y1="0" x2="90%%" y2="65%%">' % id
	for i in colors.size():
		result += '<stop offset="%s" stop-color="#%s"/>' % [float(i)/(colors.size()-1),colors[i]]
	return result+"</linearGradient>"

func cache_texture(key: String) -> void:
	var defs := _gradient("steel",["53617e","efffff","93b5cc","4c6284","263851"])
	defs += _gradient("gold",["965024","fff3a7","efb448","a05422","ffce66"])
	defs += _gradient("hide",["f0aa60","c46c36","8d4127","4d251f"])
	defs += _gradient("mail",["acbfcd","6b809c","384765","243149"])
	defs += _gradient("dye",[accent.lightened(0.55).to_html(false),accent.to_html(false),
		accent.darkened(0.35).to_html(false),accent.darkened(0.72).to_html(false)])
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96"><defs>'+defs+'</defs>'
	svg += '<g stroke-linecap="round" stroke-linejoin="round">'+body+'</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg,2.0)!=OK:
		push_error("Cannot render item icon "+key)
		return
	image.fix_alpha_edges()
	image.generate_mipmaps()
	textures[key] = ImageTexture.create_from_image(image)

func shape(path: String, fill: String, edge := INK, width := 3.0) -> void:
	body += '<path d="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [path,fill,edge,width]

func line(path: String, color: String, width := 2.0) -> void:
	shape(path,"none",color,width)

func dot(x: float, y: float, radius: float, fill: String, edge := "none", width := 2.0) -> void:
	body += '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [x,y,radius,fill,edge,width]

func gem(x: int, y: int, radius: int) -> void:
	body += '<g transform="translate(%d %d) scale(%s)">' % [x,y,radius/10.0]
	shape("M0 -13 L11 -3 8 7 0 13 -9 6 -11 -3Z",GOLD,INK,2)
	shape("M0 -10 L8 -2 6 5 0 10 -6 4 -8 -2Z",DYE,LIGHT,1.3)
	line("M-6 -2 L0 -7 4 -3 -3 -1Z",ICE,1.8)
	body += "</g>"
