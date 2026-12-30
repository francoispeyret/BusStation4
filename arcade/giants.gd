extends RefCounted
## Chaque rencontre possède un paysage et un décor du même identifiant dans view/giants/.

const Road := preload("res://arcade/road.gd")
const FIRST_LAP := 1
const INTERVAL := 3
const ALL := [
	{"id": "ram", "title": "Moutmout", "biome": "hills", "side": -1, "preview_hour": 6.5},
	{"id": "rabbit", "title": "Le Lapin", "biome": "snow", "side": 1, "preview_hour": 0.0},
	{"id": "fennec", "title": "Le Fennec", "biome": "desert", "side": -1, "preview_hour": 18.6},
]


static func for_level(level: int) -> Dictionary:
	if level < FIRST_LAP or (level - FIRST_LAP) % INTERVAL != 0:
		return {}
	var index := floori(float(level - FIRST_LAP) / INTERVAL)
	return ALL[index] if index < ALL.size() else {}


static func find(id: String) -> Dictionary:
	for giant: Dictionary in ALL:
		if giant.id == id:
			return giant
	return {}


static func center_metres(marker: int) -> float:
	return (marker - 0.5) * Road.LAP_METRES


static func center_z(marker: int) -> float:
	return Road.z_at_distance(center_metres(marker))
