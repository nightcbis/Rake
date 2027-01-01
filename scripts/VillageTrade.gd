extends Control

const Village = preload("res://scripts/Village.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const MarketPanel = preload("res://scripts/MarketPanel.gd")
const StashPanel = preload("res://scripts/StashPanel.gd")
const CraftingPanel = preload("res://scripts/CraftingPanel.gd")
const GemStation = preload("res://scripts/GemStation.gd")
const VillageDialog = preload("res://scripts/VillageDialog.gd")
const HINTS := {"Market":"Open shop","Crafting":"Craft items","Well":"Restore health","Stash":"Shared stash","Gems":"Gem Station"}
const NPC_HINT := "Talk"

@onready var panels = get_parent()
@onready var player = panels.player
var hints := {}
var dialog: ColorRect
var stock: Array[String]

func _ready() -> void:
	name = "VillageTrade"
	# The village lives for one visit. Reopening its dialog must never roll new offers.
	var saved = panels.arena.resume.get("market_stock")
	var visit = panels.arena.destination.get("visit_stock")
	if visit is Array:
		stock.assign(visit)
	elif Catalog.valid_market_stock(saved):
		stock.assign(saved)
	else:
		var arriving: Dictionary = panels.arena.destination.get("carry",panels.arena.resume)
		var level: int = arriving.get("level",1)
		stock = Catalog.market_stock(level)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for site in Village.TARGETS:
		hints[site] = Style.interaction_hint(self)

func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var pointer: Vector2 = panels.arena.aim_pointer(get_viewport().get_mouse_position())
	for site in hints:
		var hint: Label = hints[site]
		var bounds: AABB = Village.TARGETS[site]
		var top := bounds.get_center()+Vector3.UP*bounds.size.y*0.5
		if get_tree().paused or panels.arena.won or camera.is_position_behind(top):
			hint.hide()
			continue
		var near := Village.in_reach(bounds,player.position)
		hint.visible = near or _points_at(bounds,pointer)
		if hint.visible:
			hint.position = camera.unproject_position(top)-Vector2(79,44)
			hint.text = NPC_HINT if site == "Cartographer" else HINTS[site]
			if not near:
				hint.text = "Move closer"

func _points_at(bounds: AABB, pointer: Vector2) -> bool:
	var camera := get_viewport().get_camera_3d()
	return bounds.intersects_ray(camera.project_ray_origin(pointer),camera.project_ray_normal(pointer)) != null

func interact(pointer: Vector2) -> bool:
	for site in hints:
		var bounds: AABB = Village.TARGETS[site]
		var hint: Label = hints[site]
		if not _points_at(bounds,pointer) and not (hint.visible and hint.get_global_rect().has_point(pointer)):
			continue
		# Clicking a distant stall should never fire the player's primary ability.
		if Village.in_reach(bounds,player.position):
			match site:
				"Cartographer": _open_dialog()
				"Market": _open_market()
				"Crafting": _open_crafting()
				"Well": _restore_at_well()
				"Stash": _open_stash()
				"Gems": _open(GemStation.new())
		return true
	return false

func close() -> void:
	if dialog is StashPanel and not dialog.commit_changes():
		return
	dialog.hide()
	dialog.queue_free()
	dialog = null
	get_tree().paused = false

func _open_market() -> void:
	_open(MarketPanel.new())

func _open_dialog() -> void:
	_open(VillageDialog.new())

func _open_stash() -> void:
	_open(StashPanel.new())

func _open_crafting() -> void:
	_open(CraftingPanel.new())

func _open(view: ColorRect) -> void:
	get_tree().paused = true
	dialog = view
	add_child(view)
	view.open(panels,close)

func _restore_at_well() -> void:
	var arena = panels.arena
	arena.life = arena.max_life
	if not arena.warrior:
		panels.ui.mana = panels.ui.max_mana
	arena._refresh()
	panels.ui.autosave_now()
	var active = arena.active_controller()
	if active and active.hud:
		active.hud._refresh()
