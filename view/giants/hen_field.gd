extends RefCounted
## La colline et le moulin laissent toute la silhouette de la Poule se détacher du ciel.

const Road := preload("res://arcade/road.gd")
const Model := preload("res://view/giants/hen.gd")
const APPROACH := 145.0
const EXIT := 87.0
const DISTANCE := 46.0
const RIDGE := 3.8
var center: float
var hen: Model


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, offset: float, z: float) -> float:
	var bank := smoothstep(12.0, 25.0, -offset) * (1.0 - smoothstep(96.0, 135.0, -offset))
	return lerpf(y, RIDGE, bank * (1.0 - smoothstep(25.0, 68.0, absf(z - center))))


func populate(plot) -> void:
	var local: float = center - plot.start
	var origin := Vector3(Road.road_x(center) - DISTANCE - plot.road_expansion, RIDGE - 0.15, -local)
	# Le corps occupe aussi les parcelles voisines lorsque la rencontre est en bout de tronçon.
	plot.layout.reserve_landform(AABB(origin - Vector3(17, 1, 17), Vector3(34, 36, 34)))
	if local >= 0.0 and local < plot.CHUNK:
		hen = Model.new()
		hen.name = "Poule"
		hen.position = origin
		hen.rotation.y = 0.72
		plot.add_child(hen)
	var mill := local + 39.0
	if mill >= 0.0 and mill < plot.CHUNK:
		plot.add_model("windmill", clampf(mill, 10.0, plot.CHUNK - 10.0), -22.0, 1.64, -0.44)
	await plot.FlowerPopulation.populate(plot)


func sample(time: float, reduced_motion: bool) -> void:
	if hen:
		hen.sample(time, reduced_motion)
