extends RefCounted
## Chaque rencontre possède un paysage et un décor du même identifiant dans view/giants/.

const Road := preload("res://arcade/road.gd")
const FIRST_LAP := 5
const INTERVAL := 10
const ALL := [
	{"id": "ram", "title": "Le Bélier", "biome": "hills", "side": -1, "preview_hour": 6.5},
	{"id": "cat", "title": "Le Chat", "biome": "village", "side": -1, "preview_hour": 19.65},
	{"id": "stag", "title": "Le Cerf", "biome": "forest", "side": -1, "preview_hour": 7.5},
	{"id": "turtle", "title": "La Tortue", "biome": "mesa", "side": -1, "preview_hour": 9.5},
	{"id": "fennec", "title": "Le Fennec", "biome": "desert", "side": -1, "preview_hour": 18.6},
	{"id": "hermit_crab", "title": "Le Bernard-l’ermite", "biome": "beach", "side": 1, "preview_hour": 19.5},
	{"id": "whale", "title": "La Baleine", "biome": "bridge", "side": -1, "preview_hour": 20.0},
	{"id": "moth", "title": "Le Papillon de nuit", "biome": "city", "side": 1, "preview_hour": 21.65},
	{"id": "rabbit", "title": "Le Lapin", "biome": "snow", "side": 1, "preview_hour": 0.0},
	{"id": "hen", "title": "La Poule", "biome": "flowers", "side": -1, "preview_hour": 10.0},
	{"id": "butterfly", "title": "Le Papillon", "biome": "canyon", "side": -1, "preview_hour": 10.5},
	{"id": "salamander", "title": "La Salamandre", "biome": "caldera", "side": 1, "preview_hour": 19.75},
	{"id": "bat", "title": "La Roussette", "biome": "geode", "side": -1, "preview_hour": 21.3},
	{"id": "flamingo", "title": "Le Flamant rose", "biome": "salines", "side": 1, "preview_hour": 11.5},
	{"id": "elephant", "title": "L’Éléphant", "biome": "savanna", "side": -1, "preview_hour": 10.2},
	{"id": "octopus", "title": "La Pieuvre", "biome": "harbor", "side": 1, "preview_hour": 17.74},
]


static func for_level(level: int, count := ALL.size()) -> Dictionary:
	if level < FIRST_LAP or (level - FIRST_LAP) % INTERVAL != 0:
		return {}
	return ALL[floori(float(level - FIRST_LAP) / INTERVAL) % count]


static func find(id: String) -> Dictionary:
	for giant: Dictionary in ALL:
		if giant.id == id:
			return giant
	return {}


static func center_metres(marker: int) -> float:
	return (marker - 0.5) * Road.LAP_METRES


static func center_z(marker: int) -> float:
	return Road.z_at_distance(center_metres(marker))
