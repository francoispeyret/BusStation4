extends RefCounted
## Chaque décor prend la main sur les tronçons qui touchent sa zone.
## Le catalogue de la simulation ne charge aucun maillage.

const Giants := preload("res://arcade/giants.gd")
const Road := preload("res://arcade/road.gd")
const BY_ID := {
	"ram": preload("res://view/giants/ram_meadow.gd"),
	"cat": preload("res://view/giants/cat_rooftops.gd"),
	"stag": preload("res://view/giants/stag_clearing.gd"),
	"turtle": preload("res://view/giants/turtle_lake.gd"),
	"fennec": preload("res://view/giants/fennec_oasis.gd"),
	"hermit_crab": preload("res://view/giants/hermit_shore.gd"),
	"whale": preload("res://view/giants/whale_bridge.gd"),
	"moth": preload("res://view/giants/moth_tower.gd"),
	"rabbit": preload("res://view/giants/rabbit_hill.gd"),
	"hen": preload("res://view/giants/hen_field.gd"),
	"butterfly": preload("res://view/giants/butterfly_gorge.gd"),
	"salamander": preload("res://view/giants/salamander_cliff.gd"),
	"bat": preload("res://view/giants/bat_vault.gd"),
	"flamingo": preload("res://view/giants/flamingo_pond.gd"),
	"elephant": preload("res://view/giants/elephant_plain.gd"),
	"octopus": preload("res://view/giants/octopus_harbor.gd"),
}


static func for_section(run, start: int, length: int) -> RefCounted:
	var marker := Road.lap_at_z(start + length * 0.5)
	var giant: Dictionary = run.giant_for_lap(marker)
	if giant.is_empty():
		return null
	var center := Giants.center_z(marker)
	var scenery: Script = BY_ID[giant.id]
	if start + length <= center - scenery.APPROACH or start >= center + scenery.EXIT:
		return null
	return scenery.new(center)


static func add_previews(parent: Node3D) -> void:
	for scenery: Script in BY_ID.values():
		var model: Node3D = scenery.Model.new()
		model.scale = Vector3.ONE * 0.12
		model.position = Vector3(0, 0, 6)
		parent.add_child(model)
