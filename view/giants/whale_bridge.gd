extends RefCounted
## Garder l’océan du Pont à sa hauteur habituelle. Seul le tronçon du milieu
## porte la Baleine et les deux gerbes, même à la jonction de deux tronçons.

const Road := preload("res://arcade/road.gd")
const Model := preload("res://view/giants/whale.gd")
const APPROACH := 216.0
const EXIT := 168.0
const PORTAL_AHEAD := 106.0
const BEACON_AHEAD := 144.0

var center: float
var whale: Model
var _run


func _init(center_z: float) -> void:
	center = center_z


func height(y: float, _offset: float, _z: float) -> float:
	return y


func populate(plot) -> void:
	var local: float = center - plot.start
	if local >= 0.0 and local < plot.CHUNK:
		_run = plot.run
		whale = Model.new()
		whale.name = "Baleine"
		whale.position = Vector3(Road.road_x(center), 0.0, -local)
		whale.configure(center)
		plot.add_child(whale)
		if plot.budget_spent():
			await plot.placement_resumed
	# Réserver l’arche avant les piles. Ses montants descendent eux-mêmes
	# dans l’eau. La marge de 7 m garde toute son emprise dans le tronçon.
	var portal := local + PORTAL_AHEAD
	if portal >= 0.0 and portal < plot.CHUNK:
		portal = clampf(portal, 7.0, plot.CHUNK - 7.0)
		plot.add_model("bridgePortal0", portal, 0.0, 1.0, atan(Road.road_slope(plot.start + portal)), plot.Placement.Support.DECK)
	# Reculer le phare derrière l’arche pour dégager la plongée. Les 20 m
	# de marge gardent tout le rocher dans son tronçon, même en virage.
	var beacon := local + BEACON_AHEAD
	if beacon >= 0.0 and beacon < plot.CHUNK:
		beacon = clampf(beacon, 20.0, plot.CHUNK - 20.0)
		plot.add_model("beacon_rock", beacon, 40.0, 1.14, 0.23, plot.Placement.Support.WATER)
	await plot.CoastPopulation.bridge(plot, true)


func sample(_time: float, reduced_motion: bool) -> void:
	if whale:
		var distance := Road.metres_at_z(center) - Road.metres_at_z(_run.course_z())
		whale.sample(distance, reduced_motion)
