extends RefCounted

const Road := preload("res://arcade/road.gd")
const Caldera := preload("res://view/biomes/caldera.gd")
const Model := preload("res://view/giants/salamander.gd")
const APPROACH := 105.0
const EXIT := 105.0
const YAW := -2.94
const DISTANCE := 44.0
const BASE := 5.2

var center: float
var salamander: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	if offset < 0:
		return y
	var bank := smoothstep(13.0, 27.0, offset) * (1.0 - smoothstep(69.0, 100.0, offset))
	var level := 1.0 - smoothstep(29.0, 65.0, absf(z - center))
	return lerpf(y, 0.6, bank * level)


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		salamander = Model.new()
		salamander.name = "Salamandre"
		salamander.position = Vector3(Road.road_x(center) + DISTANCE + plot.road_expansion, BASE, -local)
		salamander.rotation.y = YAW
		plot.add_child(salamander)
	await Caldera.populate(plot, center)


func sample(time: float, reduced_motion: bool) -> void:
	if salamander:
		salamander.sample(time, reduced_motion)
