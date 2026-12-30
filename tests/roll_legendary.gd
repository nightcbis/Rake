extends SceneTree

const Catalog = preload("res://scripts/ItemCatalog.gd")

func _initialize() -> void:
	for i in 4:
		var id := Catalog.random_legendary()
		var item: Dictionary = Catalog.ITEMS[id]
		print("Legendary %d: %s | %s - %s" % [i+1,item.name,item.slot,Catalog.gear_type(id)])
		for key in item.mods:
			print("  %s: %d" % [key,item.mods[key]])
	quit()
