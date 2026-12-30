extends Node3D

const Catalog = preload("res://scripts/ItemCatalog.gd")
const Parts = preload("res://scripts/Undead.gd")
const REACH := 3.0
var item: String
var marker: Node3D
var age := 0.0

func _init(id: String) -> void:
	item = id
	name = "GearDrop"
	var tint := Catalog.tint(id)
	# A leather bag sits below a floating, rarity-colored crystal.
	Parts.piece(self,Vector3.UP*0.25,Vector3(0.66,0.5,0.58),Color("884723"))
	Parts.piece(self,Vector3.UP*0.47,Vector3(0.38,0.1,0.38),Parts.BRASS,"shaft")
	Parts.piece(self,Vector3.UP*0.56,Vector3(0.39,0.16,0.39),Color("68371d"),"robe").rotation.x = PI
	Parts.rod(self,Vector3.UP*0.55,Vector3.UP*1.35,0.04,tint,"shaft",1.3)
	marker = Parts.joint(self,Vector3.UP*1.35)
	for direction in [Vector3.UP,Vector3.DOWN]:
		Parts.rod(marker,Vector3.ZERO,direction*0.29,0.39,tint,"point",1.1)

func _process(delta: float) -> void:
	age += delta
	marker.position.y = 1.35+0.1*sin(age*3.0)
	marker.rotation.y += delta
