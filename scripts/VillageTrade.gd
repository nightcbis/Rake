extends Control

const Village = preload("res://scripts/Village.gd")
const Style = preload("res://scripts/MenuStyle.gd")
const Catalog = preload("res://scripts/ItemCatalog.gd")
const MarketPanel = preload("res://scripts/MarketPanel.gd")
const StashPanel = preload("res://scripts/StashPanel.gd")
const CraftingPanel = preload("res://scripts/CraftingPanel.gd")

@onready var panels = get_parent()
@onready var player = panels.player
var hints := {}
var waypoint_hint: Label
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
		var hint := Style.label(self,"",Rect2(0,0,158,32),15,Style.GOLD)
		hint.add_theme_stylebox_override("normal",Style.box(Style.INK,Color("947c50")))
		hint.hide()
		hints[site] = hint
	waypoint_hint = Style.label(self,"",Rect2(0,0,158,32),15,Style.GOLD)
	waypoint_hint.hide()

func _process(_dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var pointer: Vector2 = panels.arena.aim_pointer(get_viewport().get_mouse_position())
	var court = panels.arena.get_node("Court")
	var waypoint_near: bool = player.position.distance_squared_to(court.waypoint_position) <= 3.25*3.25
	var waypoint_pointed: bool = court.village_portal_at(pointer)
	waypoint_hint.visible = waypoint_near or waypoint_pointed
	if waypoint_hint.visible and not get_tree().paused:
		waypoint_hint.position = camera.unproject_position(court.portal.global_position+Vector3.UP*0.55)-Vector2(79,44)
		waypoint_hint.text = "Open world map" if waypoint_near else "Move closer"
	if get_tree().paused:
		waypoint_hint.hide()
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
			hint.text = "Open shop" if site=="Market" else ("Craft items" if site=="Crafting" else ("Restore health" if site=="Well" else "Shared stash"))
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
			if site=="Market":
				_open_market()
			elif site=="Crafting":
				_open_crafting()
			elif site=="Well":
				_restore_at_well()
			else:
				_open_stash()
		return true
	return false

func close() -> void:
	dialog.hide()
	dialog.queue_free()
	dialog = null
	get_tree().paused = false

func _open_market() -> void:
	get_tree().paused = true
	var market := MarketPanel.new()
	dialog = market
	add_child(market)
	market.open(panels,close)

func _open_stash() -> void:
	get_tree().paused = true
	var stash := StashPanel.new()
	dialog = stash
	add_child(stash)
	stash.open(panels,close)

func _open_crafting() -> void:
	get_tree().paused = true
	var crafting := CraftingPanel.new()
	dialog = crafting
	add_child(crafting)
	crafting.open(panels,close)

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
