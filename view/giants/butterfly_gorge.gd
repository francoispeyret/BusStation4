extends RefCounted
## Le même élargissement accueille le papillon et son éperon de grès sur
## toutes les sections qui entourent le milieu du tour.

const Road := preload("res://arcade/road.gd")
const Canyon := preload("res://view/biomes/canyon.gd")
const Model := preload("res://view/giants/butterfly.gd")
const APPROACH := 104.0
const EXIT := 104.0
const DISTANCE := 36.0
const YAW := 1.43

var center: float
var butterfly: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, _offset: float, _z: float) -> float:
	return y


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		butterfly = Model.new()
		butterfly.name = "PapillonDuCanyon"
		butterfly.position = Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, -0.12, -local)
		butterfly.rotation.y = YAW
		plot.add_child(butterfly)
	await Canyon.populate(plot, center)


func sample(time: float, reduced_motion: bool) -> void:
	if butterfly:
		butterfly.sample(time, reduced_motion)
