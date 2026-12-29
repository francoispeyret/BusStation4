extends RefCounted
## La traversée et le levage partagent le même tronçon, même si le bras
## et le bateau passent la limite de la section voisine.

const Model := preload("res://view/giants/octopus.gd")
const Harbor := preload("res://view/biomes/harbor.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Road := preload("res://arcade/road.gd")
const APPROACH := 158.0
const EXIT := 131.0
const DISTANCE := 53.0
const YAW := -0.84
const WATER_Y: float = Terrain.WATER_LEVELS.harbor + Terrain.GROUND_Y

var center: float
var octopus: Model
var _plot: WeakRef


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, _offset: float, _z: float) -> float:
	return y


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		_plot = weakref(plot)
		octopus = Model.new()
		octopus.name = "Pieuvre"
		octopus.position = Vector3(Road.road_x(center) + DISTANCE + plot.road_expansion, WATER_Y, -local)
		octopus.rotation.y = YAW
		plot.add_child(octopus)
	await Harbor.populate(plot, center)


func sample(time: float, reduced_motion: bool) -> void:
	if octopus:
		# Le tronçon est conservé quand le second pilote prend le relais.
		var plot = _plot.get_ref()
		var ahead := Road.metres_at_z(center) - Road.metres_at_z(plot.run.course_z())
		octopus.sample(time, reduced_motion, ahead)
