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
