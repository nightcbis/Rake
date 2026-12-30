extends Node

const SkillLoadout = preload("res://scripts/SkillLoadout.gd")

var arena
var hero
var ui
var hud
var panels
var loadout: SkillLoadout
var pointer: Vector2
var ranks: Array[int] = [0,0,0]
var cooldowns := {}
var message := ""
var message_time := 0.0

func show_message(text: String, duration := 0.9) -> void:
	message = text
	message_time = duration

func update_pointer(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = event.position

func reset_cooldowns(book: Dictionary) -> void:
	for key in book:
		cooldowns[key] = 0.0
