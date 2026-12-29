extends RefCounted
## Les digues internes s'interrompent sur des limites de bassins entiers.
## La patte, la pointe du bec et les remous gardent une cote commune.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Salines := preload("res://view/biomes/salines.gd")
const Model := preload("res://view/giants/flamingo.gd")
const APPROACH := 128.0
const EXIT := 128.0
const DISTANCE := 47.0
const YAW := -2.50
const WATER_Y: float = Terrain.WATER_LEVELS.salines + Terrain.GROUND_Y

var center: float
var flamingo: Model


func _init(center_z: float) -> void:
	center = center_z


func shore_distance(offset: float, z: float) -> float:
	return Terrain.shore_distance("salines", offset, z)


func height(y: float, offset: float, z: float) -> float:
	if not Salines.in_pond(offset, z, center):
		return y
	return lerpf(y, WATER_Y - Model.WATERLINE, smoothstep(13.0, 18.0, offset))


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		flamingo = Model.new()
		flamingo.name = "Flamant"
		flamingo.position = Vector3(Road.road_x(center) + DISTANCE + plot.road_expansion, WATER_Y - Model.WATERLINE, -local)
		flamingo.rotation.y = YAW
		plot.add_child(flamingo)
	await Salines.populate(plot, center)


func sample(time: float, reduced_motion: bool) -> void:
	if flamingo:
		flamingo.sample(time, reduced_motion)
