extends RefCounted
## Le terrain englobe les quatre pieds et le plant, y compris si la trompe
## passe la limite d’un tronçon. Le corps est porté par la section centrale.

const Road := preload("res://arcade/road.gd")
const Savanna := preload("res://view/biomes/savanna.gd")
const Model := preload("res://view/giants/elephant.gd")
const APPROACH := 158.0
const EXIT := 96.0
const DISTANCE := 49.0
const RIDGE := 2.7
const YAW := 0.61

var center: float
var elephant: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	var across := smoothstep(11.0, 17.0, -offset) * (1.0 - smoothstep(94.0, 123.0, -offset))
	return lerpf(y, RIDGE, across * (1.0 - smoothstep(36.0, 76.0, absf(z - center))))


func populate(plot) -> void:
	var local: float = center - plot.start
	var origin := Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, RIDGE - 0.04, -local)
	plot.layout.reserve_landform(AABB(origin - Vector3(31, 1, 29), Vector3(62, 33, 58)))
	if local >= 0.0 and local < plot.CHUNK:
		elephant = Model.new()
		elephant.name = "Éléphant"
		elephant.position = origin
		elephant.rotation.y = YAW
		plot.add_child(elephant)
	await Savanna.populate(plot, center)


func sample(time: float, reduced_motion: bool) -> void:
	if elephant:
		elephant.sample(time, reduced_motion)
