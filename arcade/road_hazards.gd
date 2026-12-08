extends RefCounted
## Obstacles ordinaires. L'empreinte est donnée en demi-largeur et demi-longueur.

const TREES := ["tree_trunk", "fallen_fir"]
const TREE_HALF_LENGTH := 3.0
const FIR_VARIANTS := 3
const TREE_YAWS := [0.0, PI * 0.25, PI * 0.5]
const ROCK_SHAPES := 6
const DELIVERY_BOX := "delivery_box"
const COW_PAT := "cow_pat"
const BREAKDOWNS := ["broken_car", "broken_bus"]
const BREAKDOWN_REDUCTION_PERCENT := 33
const CONTACT_RANGE := 8.0
const URBAN := ["city", "village"]

const DEFINITIONS := {
	"tree_trunk": {
		"footprint": Vector2(0.37, TREE_HALF_LENGTH), "height": 0.68, "damage": 0.25,
		"biomes": ["forest", "hills", "mesa", "beach", "snow", "swamp", "jungle"],
	},
	"fallen_fir": {
		"footprint": Vector2(1.10, TREE_HALF_LENGTH), "height": 2.35, "damage": 0.25,
		"biomes": ["forest", "snow"],
	},
	"broken_car": {"footprint": Vector2(0.90, 1.95), "height": 1.50, "damage": 0.50},
	"broken_bus": {"footprint": Vector2(1.16, 3.20), "height": 3.05, "damage": 1.00},
	"boulder": {
		"footprint": Vector2(1.14, 0.91), "height": 1.10, "damage": 0.50,
		"excluded": ["bridge", "city", "village"],
	},
	"garbage_truck": {
		"footprint": Vector2(1.23, 3.08), "height": 2.92, "damage": 1.00, "biomes": URBAN,
	},
	"trash_bin": {"footprint": Vector2(0.42, 0.37), "height": 1.08, "damage": 0.25, "biomes": URBAN},
	"duck": {
		"footprint": Vector2(0.30, 0.48), "height": 0.58, "bumper": true,
		"excluded": ["snow", "desert", "city", "village"],
	},
	"red_fox": {
		"footprint": Vector2(0.29, 0.66), "height": 0.64, "bumper": true,
		"biomes": ["forest", "hills"],
	},
	"sand_fox": {
		"footprint": Vector2(0.29, 0.66), "height": 0.64, "bumper": true,
		"biomes": ["beach", "desert", "mesa"],
	},
	"white_fox": {
		"footprint": Vector2(0.29, 0.66), "height": 0.64, "bumper": true,
		"biomes": ["snow"],
	},
	"tuna": {
		"footprint": Vector2(0.29, 0.71), "height": 0.42, "bumper": true,
		"biomes": ["bridge", "beach"],
	},
	DELIVERY_BOX: {"footprint": Vector2(0.30, 0.26), "height": 0.43},
	"washing_machine": {
		"footprint": Vector2(0.38, 0.38), "height": 0.95, "damage": 0.25, "biomes": URBAN,
	},
	"branch": {"footprint": Vector2(0.92, 0.49), "height": 0.34, "damage": 0.25, "excluded": URBAN},
	"sand_pile": {
		"footprint": Vector2(1.04, 0.73), "height": 0.49, "damage": 0.25, "biomes": ["desert"],
	},
	COW_PAT: {
		"footprint": Vector2(0.38, 0.29), "height": 0.0,
		"biomes": ["forest", "hills", "village", "mesa", "snow"],
	},
}


static func pick(biome: String, roll: int) -> String:
	var eligible: Array[String] = []
	for kind: String in DEFINITIONS:
		var definition: Dictionary = DEFINITIONS[kind]
		if definition.has("biomes") and biome not in definition.biomes:
			continue
		if biome not in definition.get("excluded", []):
			eligible.append(kind)
	var choice := eligible[posmod(roll, eligible.size())]
	# Le quotient garde un tirage de pourcentage distinct du choix de l'obstacle.
	var breakdown_roll := floori(float(roll) / eligible.size())
	if choice in BREAKDOWNS and posmod(breakdown_roll, 100) < BREAKDOWN_REDUCTION_PERCENT:
		for kind: String in BREAKDOWNS:
			eligible.erase(kind)
		var replacement_roll := floori(float(breakdown_roll) / 100)
		return eligible[posmod(replacement_roll, eligible.size())]
	return choice


static func tree_yaw(roll: int) -> float:
	return TREE_YAWS[roll % TREE_YAWS.size()]


static func appearance(kind: String, biome: String, roll: int) -> Dictionary:
	match kind:
		"tree_trunk":
			return {"yaw": tree_yaw(roll)}
		"fallen_fir":
			return {"yaw": tree_yaw(roll), "variant": (roll >> 8) % FIR_VARIANTS}
		"boulder":
			return {"shape": roll % ROCK_SHAPES, "biome": biome}
		"broken_car", "broken_bus":
			return {"variant": roll % 3, "color_index": (roll >> 6) % 8, "yaw": PI * ((roll >> 10) % 2)}
		"duck", "red_fox", "sand_fox", "white_fox", "tuna":
			return {"yaw": PI * 0.5 if roll % 2 == 0 else -PI * 0.5}
	return {}
