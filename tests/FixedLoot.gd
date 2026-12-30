extends "res://scripts/LootTable.gd"

# Supply only the percentile rolls. The actual catalog selection stays random.
var rolls: Array

func _init(values: Array) -> void:
	super()
	rolls = values.duplicate()

func _percent() -> int:
	assert(not rolls.is_empty(), "Unexpected extra loot roll")
	return rolls.pop_front()
