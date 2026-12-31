extends Control

const Catalog = preload("res://scripts/ItemCatalog.gd")
const Art = preload("res://scripts/ItemArt.gd")
const Armor = preload("res://scripts/ArmorArt.gd")
const Weapon = preload("res://scripts/WeaponArt.gd")
const Jewelry = preload("res://scripts/JewelryArt.gd")
const GemIcon = preload("res://scripts/GemIcon.gd")

# Dye and stones distinguish individual pieces without recoloring their material.
const ACCENTS := {
	"ring":"ed4b23", "vest":"51d2d4", "boots":"ffb134", "charm":"18ce94",
	"sword":"1dd3ee", "leggings":"bbd8ee", "helm":"e63c29",
	"ash_pike":"b3ee71", "hide_coat":"e89344", "ridge_pants":"75bdab",
	"iron_treads":"a6dcff", "watch_cap":"d09161", "copper_band":"e28045",
	"rowan_token":"91c539", "birch_rod":"8fed59", "bronze_mail":"e39445",
	"reed_sandals":"efac39", "redbrand":"ff381c", "bramble_mail":"48984a",
	"duelist_legs":"df3531", "wolf_tracks":"8398ba", "drill_helm":"e62d24",
	"bloodstone":"ce173e", "spring_drop":"29c4ff", "oak_crown":"85b524",
	"quilted_legs":"b25a3e", "sun_medal":"ff8c17", "bone_lance":"bdff72",
	"bastion":"2a85ed", "razor_silk":"b87dff", "fern_stride":"84ef31",
	"sky_crown":"328dff", "glacier":"3cd6ff", "blackthorn":"9129bc",
	"iron_oath":"ea421d", "storm_rod":"27beff", "shade_coat":"814de1",
	"night_edge":"a475ff", "rootguard":"93c837", "grave_walk":"7356be",
	"cinder_steps":"d53e26", "lion_crest":"ffab22", "fox_ring":"ff6925",
	"moonwell":"61bcff", "wind_steps":"7bdfff", "thorn_circlet":"83c737",
	"gilded_legs":"ff9d22", "sunbreaker":"ff7117", "deathless":"2ba79b",
	"shadowstep":"23dcca", "wild_hunt":"9bdd47", "twin_suns":"e45530",
	"wyrm_band":"e12236", "green_moon":"18ed92", "last_breath":"ceb883",
	"starfall":"6355ff", "dawnstar":"ffb221"
}

var rarity_color: Color
var illustration: Texture2D
var sockets := PackedStringArray()

func _init(id: String, empty_slot := "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Empty slots must work before the player has rolled any gear of that kind.
	var slot: String = empty_slot if empty_slot else Catalog.ITEMS[id].slot
	if empty_slot:
		id = "empty_"+empty_slot
	else:
		sockets = Catalog.gem_slots(id)
		id = Catalog.base_item(id)
	rarity_color = Color("7e8993") if empty_slot else Catalog.tint(id)
	if not Art.textures.has(id):
		var art: Art
		match slot:
			"Weapon":
				var weapon := Weapon.new()
				weapon.paint(id,"Sword" if empty_slot else Catalog.gear_type(id))
				art = weapon
			"Ring","Charm":
				var jewelry := Jewelry.new()
				jewelry.paint(id,slot)
				art = jewelry
			_:
				var armor := Armor.new()
				armor.paint(id,slot,"Plate" if empty_slot else Catalog.gear_type(id))
				art = armor
		art.accent = Color(ACCENTS.get(id,"58bade"))
		art.cache_texture(id)
	illustration = Art.textures.get(id)

func socket_center(index: int) -> Vector2:
	var radius := clampf(size.x*0.135,4,10)
	return Vector2(size.x-radius-1,size.y-radius-1-index*(2*radius+2))

func empty_socket_at(at: Vector2) -> int:
	var radius := clampf(size.x*0.135,4,10)
	for i in sockets.size():
		if at.distance_to(socket_center(i))<=radius:
			return i if sockets[i].is_empty() else -1
	return sockets.find("")

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO,size)
	draw_rect(rect,rarity_color.darkened(0.55))
	if illustration:
		draw_texture_rect(illustration,rect,false)
	var radius := clampf(size.x*0.135,4,10)
	for i in sockets.size():
		var at := socket_center(i)
		draw_circle(at,radius,Color("060d16"),true,-1,true)
		draw_circle(at,radius,Color("edcf91"),false,1.3,true)
		if not sockets[i].is_empty():
			GemIcon.paint(self,at,radius*0.88,Catalog.Gems.color_of(sockets[i]))
