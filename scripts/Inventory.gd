extends Node3D

# Inventory system for the player character
var items = []
var max_slots = 20
var equipped_items = {}

func _ready() -> void:
	# Initialize inventory with some starter items
	add_item("Health Potion", 5)
	add_item("Mana Potion", 3)
	add_item("Iron Sword", 1)

func add_item(item_name: String, quantity: int = 1) -> bool:
	if get_item_count(item_name) + quantity > max_slots:
		return false
	
	# Check if item already exists
	for item in items:
		if item.name == item_name:
			item.quantity += quantity
			return true
	
	# Add new item
	items.append({"name": item_name, "quantity": quantity})
	return true

func remove_item(item_name: String, quantity: int = 1) -> bool:
	for i in range(items.size()):
		if items[i].name == item_name:
			if items[i].quantity >= quantity:
				items[i].quantity -= quantity
				if items[i].quantity <= 0:
					items.remove_at(i)
				return true
	return false

func get_item_count(item_name: String) -> int:
	for item in items:
		if item.name == item_name:
			return item.quantity
	return 0

func is_full() -> bool:
	var total = 0
	for item in items:
		total += item.quantity
	return total >= max_slots

func equip_item(item_name: String) -> bool:
	if get_item_count(item_name) <= 0:
		return false
	
	equipped_items[item_name] = true
	remove_item(item_name, 1)
	return true

func get_items() -> Array:
	return items

func get_equipped_items() -> Dictionary:
	return equipped_items