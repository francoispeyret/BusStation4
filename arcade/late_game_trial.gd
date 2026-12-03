extends RefCounted
## Parcours fixe de playtest après le Chasse-neige, distances le long de l’axe Z.

const SEED := 20261203
const LAP := 21
const BIOME := "snow"
const LENGTH := 720.0

const ROAD_OBJECTS := [
	# Le Bélier donne accès à la file de droite. Le passage de gauche reste ouvert.
	{"z": 54.0, "lane": 1.0, "kind": "ram"},
	{"z": 78.0, "lane": 0.0, "kind": "cone"},
	{"z": 92.0, "lane": 0.0, "kind": "cone"},
	{"z": 108.0, "lane": 0.0, "kind": "barrier"},
	# Le balisage annonce la fermeture du milieu au croisement du trafic.
	{"z": 379.0, "lane": 1.68, "kind": "cone"},
	{"z": 392.0, "lane": 1.67, "kind": "cone"},
	{"z": 398.0, "lane": -0.28, "kind": "cone"},
	{"z": 405.0, "lane": 1.67, "kind": "cone"},
	{"z": 412.0, "lane": -0.10, "kind": "cone"},
	{"z": 425.0, "lane": 0.10, "kind": "cone"},
	{"z": 437.0, "lane": 0.0, "kind": "barrier"},
	# L’ouverture au centre laisse repasser avant de retrouver la file de droite.
	{"z": 525.0, "lane": 0.20, "kind": "cone"},
	{"z": 535.0, "lane": 0.0, "kind": "cone"},
	{"z": 545.0, "lane": 0.0, "kind": "barrier"},
	{"z": 582.0, "lane": -1.68, "kind": "cone"},
	{"z": 595.0, "lane": -1.53, "kind": "cone"},
	{"z": 609.0, "lane": -1.23, "kind": "cone"},
	{"z": 623.0, "lane": -1.0, "kind": "barrier"},
	{"z": 641.0, "lane": -1.61, "kind": "cone"},
]

const TRAFFIC_GROUPS := [
	{
		"trigger": 0.0,
		"vehicles": [
			{"z": 83.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 5.0},
			{"z": 116.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 5.0},
			{"z": 149.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 5.0},
			{"z": 184.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 5.0},
		],
	},
	{
		"trigger": 360.0,
		"vehicles": [
			{"z": 458.0, "lane": -1.0, "kind": "car", "direction": -1, "speed": 10.0},
			{"z": 477.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 4.0},
			{"z": 503.0, "lane": -1.0, "kind": "bus", "direction": -1, "speed": 5.5},
			{"z": 507.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 4.0},
			{"z": 537.0, "lane": 1.0, "kind": "car", "direction": 1, "speed": 4.0},
		],
	},
]

var start_z := 0.0
var _next_object := 0
var _next_group := 0


func fill_road(run, ahead: float) -> void:
	while _next_object < ROAD_OBJECTS.size():
		var placement: Dictionary = ROAD_OBJECTS[_next_object]
		var relative_z: float = start_z + placement.z - run.road_z
		if relative_z > ahead:
			return
		run._add_object(placement.lane, relative_z, placement.kind)
		_next_object += 1


func spawn_traffic(run, traffic, ahead: float) -> void:
	while _next_group < TRAFFIC_GROUPS.size():
		var group: Dictionary = TRAFFIC_GROUPS[_next_group]
		var travelled: float = run.road_z - start_z
		if travelled < group.trigger or group.vehicles[0].z - travelled > ahead:
			return
		for placement: Dictionary in group.vehicles:
			var vehicle: Dictionary = traffic.add_vehicle(placement.kind, placement.direction,
				placement.lane, placement.z - travelled)
			vehicle.speed = placement.speed
			vehicle.swerve_at = -1.0
		_next_group += 1
