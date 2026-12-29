extends "res://scripts/InventorySlot.gd"

const Stash = preload("res://scripts/Stash.gd")
var session: Stash
var in_stash: bool

func refresh() -> void:
	var id: String = session.slots(in_stash)[index]
	var flask := session.stack(in_stash,index)
	display_item(id,flask)
	tooltip_text = Inventory.Catalog.tooltip(id,session.hero) if Inventory.GEAR.has(id) else text
	if in_stash and flask and flask.kind!=Flask.Kind.HEALTH and flask.kind!=session.carried[1].kind:
		tooltip_text += "\nThis character cannot use this potion."
		glyph.modulate = Color("84919e")

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Button and data.get_script()==get_script() and data.session==session \
		and session.can_drop(data.in_stash,data.index,in_stash,index)
