extends RefCounted
## Le Papillon et les baies partagent le plan local Z = 0, sur le boulevard de droite.

const Road := preload("res://arcade/road.gd")
const City := preload("res://view/biomes/city_layout.gd")
const Office := preload("res://view/giants/office_tower.gd")
const Moth := preload("res://view/giants/moth.gd")
const APPROACH := 156.0
const EXIT := 36.0
const BASE_Y := 5.6
const YAW := PI * 0.5 + deg_to_rad(11.0)

var center: float
var tower: Model


class Model extends Node3D:
	static var building: Mesh
	var moth := Moth.new(Office.OFFICE_Y - BASE_Y)

	func _init() -> void:
		name = "TourPapillon"
		if not building:
			building = Office.new().build(Moth.FEET, BASE_Y)
		var facade := MeshInstance3D.new()
		facade.name = "Façade"
		facade.mesh = building
		facade.extra_cull_margin = 48.0
		add_child(facade)
		moth.name = "Papillon"
		moth.position.y = BASE_Y
		add_child(moth)


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, _offset: float, _z: float) -> float:
	return y


static func facade_x(center_z: float, run) -> float:
	# La profondeur de la tour et sa rotation laissent le trottoir de la première avenue libre.
	var avenue: float = City.AVENUES[0] - City.AVENUE_HALF_WIDTH - City.SIDEWALK_WIDTH
	return minf(Road.road_x(center_z) + 32.0, avenue - 11.7) + City.widening(run)


func populate(plot) -> void:
	var local: float = center - plot.start
	var origin := Vector3(facade_x(center, plot.run), 0.0, -local)
	if local >= 0.0 and local < plot.CHUNK:
		tower = Model.new()
		tower.position = origin
		tower.rotation.y = YAW
		plot.add_child(tower)
		if plot.budget_spent():
			await plot.placement_resumed
	# Réserver aussi les coins qui débordent sur le tronçon voisin. Le socle
	# et l'auvent occupent moins de 4 m côté rue et 11 m côté avenue.
	plot.layout.reserve_landform(AABB(origin - Vector3(4, 1, 14), Vector3(15, 70, 26)))
	# La trouée ne concerne que les étages. Garder les passants, les feux et
	# les arbres. La caméra suit le boulevard du côté opposé.
	for i in range(0, plot.CHUNK, plot.Grid.STEP):
		var z: float = plot.start + i + plot.Grid.STEP * 0.5
		if z < center - APPROACH or z > center + 19.0:
			continue
		var axis := Road.road_x(z)
		var curb: float = axis + plot.run.drivable_half_width
		var reach := smoothstep(-APPROACH, -40.0, z - center)
		var right := lerpf(curb - 9.0, maxf(curb + 5.0, origin.x + 4.0), reach)
		var low := 5.5 if absf(z - center) < 14.0 else 6.6
		plot.layout.reserve_landform(AABB(Vector3(axis, low, -i - plot.Grid.STEP),
			Vector3(right - axis, 64.0, plot.Grid.STEP)))
	await plot.CityPopulation.populate(plot)
	# Les bacs du parvis passent après les réservations des piétons et du mobilier.
	for z: float in [7.0, 18.0, 47.0, 62.0]:
		if absf(z - local + 26.0) > 47.0:
			continue
		var offset: float = plot.run.drivable_half_width + 7.4
		var x: float = plot.Grid.center_at(plot.start + z) + offset
		var y: float = plot.grid.height(x, plot.start + z)
		plot.CityPopulation.add_prop(plot, "cityTreeBloom", z, offset, z, y)
		plot.CityPopulation.add_prop(plot, "cityBench0", z, offset + 2.3, PI * 0.5, plot.grid.height(x + 2.3, plot.start + z))
		var back := x + 7.5
		var level: float = plot.grid.height(back, plot.start + z)
		plot.CityPopulation.add_prop(plot, "cityTreeBloom", z, offset + 7.5, -z, level)


func sample(time: float, reduced_motion: bool) -> void:
	if tower:
		tower.moth.sample(time, reduced_motion)
