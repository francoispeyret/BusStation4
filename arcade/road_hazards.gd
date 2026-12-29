extends RefCounted
## Obstacles ordinaires. L'empreinte est donnée en demi-largeur et demi-longueur.

const Road := preload("res://arcade/road.gd")
const MINIMUM_WIDTH := 0.80 * Road.LANE_WIDTH
# Les animaux sont de profil. Garder 30 % de la voie même quand la tête et la queue pivotent.
const MIN_CREATURE_WIDTH := 0.30 * Road.LANE_WIDTH
const SMALL_CREATURE_HALF_LENGTH := 0.5 * MIN_CREATURE_WIDTH * 1.05
# Longueur du thon de profil, nageoires et hauteur proportionnelles au modèle.
const TUNA_LENGTH := Road.LANE_WIDTH
const ASSET_HALF_WIDTH := 0.425 * Road.LANE_WIDTH
const TREES := ["tree_trunk", "fallen_fir"]
const TREE_HALF_LENGTH := 3.0
const FIR_VARIANTS := 3
const TREE_YAWS := [0.0, PI * 0.25, PI * 0.5]
# Un tronc fin couvre la voie grâce à sa longueur lorsqu’il est posé en biais.
const TRUNK_YAWS := [PI / 6.0, -PI * 0.25, PI * 0.5]
const ROCK_SHAPES := 6
const DELIVERY_BOX := "delivery_box"
const COW_PAT := "cow_pat"
const BREAKDOWNS := {"broken_car": "car", "broken_bus": "bus"}
const BREAKDOWN_REDUCTION_PERCENT := 33
const CONTACT_RANGE := 8.0
const URBAN := ["city", "village", "harbor"]
const WASHER_YAWS := [PI, PI * 5.0 / 6.0, PI * 7.0 / 6.0]

const DEFINITIONS := {
	"tree_trunk": {
		"footprint": Vector2(0.45, TREE_HALF_LENGTH), "height": 0.85, "damage": 0.25,
		"biomes": ["forest", "hills", "flowers", "mesa", "canyon", "savanna", "beach", "snow", "swamp", "jungle"],
	},
	"fallen_fir": {
		"footprint": Vector2(ASSET_HALF_WIDTH, TREE_HALF_LENGTH), "height": 2.75, "damage": 0.25,
		"biomes": ["forest", "snow"],
	},
	"broken_car": {"footprint": Vector2(0.90, 1.95), "height": 1.50, "damage": 0.50},
	"broken_bus": {"footprint": Vector2(ASSET_HALF_WIDTH, 3.54), "height": 3.38, "damage": 1.00},
	"boulder": {
		"footprint": Vector2(1.48, 1.48), "height": 1.67, "damage": 0.50,
		"excluded": ["bridge", "city", "village", "salines", "harbor"],
	},
	"trash_bin": {"footprint": Vector2(0.55, 0.51), "height": 1.35, "damage": 0.25, "biomes": URBAN},
	"duck": {
		"footprint": Vector2(0.318, SMALL_CREATURE_HALF_LENGTH), "height": 0.576, "bumper": true,
		"excluded": ["snow", "savanna", "desert", "city", "village", "caldera", "geode"],
	},
	"red_fox": {
		"footprint": Vector2(0.354, 0.72), "height": 0.684, "bumper": true,
		"biomes": ["forest", "hills", "flowers"],
	},
	"sand_fox": {
		"footprint": Vector2(0.282, SMALL_CREATURE_HALF_LENGTH), "height": 0.552, "bumper": true,
		"biomes": ["beach", "desert", "mesa", "canyon", "savanna"],
	},
	"white_fox": {
		"footprint": Vector2(0.318, 0.654), "height": 0.624, "bumper": true,
		"biomes": ["snow"],
	},
	"tuna": {
		"footprint": Vector2(0.27 * TUNA_LENGTH, 0.5 * TUNA_LENGTH),
		"height": 0.30 * TUNA_LENGTH, "bumper": true,
		"biomes": ["bridge", "beach", "harbor"],
	},
	DELIVERY_BOX: {"footprint": Vector2(0.55, 0.55), "height": 0.70},
	"washing_machine": {
		"footprint": Vector2(0.58, 0.55), "height": 1.28, "damage": 0.25, "biomes": URBAN,
	},
	"branch": {"footprint": Vector2(ASSET_HALF_WIDTH, ASSET_HALF_WIDTH), "height": 0.62, "damage": 0.25, "excluded": URBAN + ["salines", "caldera", "geode"]},
	"sand_pile": {
		"footprint": Vector2(ASSET_HALF_WIDTH, ASSET_HALF_WIDTH), "height": 0.86, "damage": 0.25, "biomes": ["desert"],
	},
	COW_PAT: {
		"footprint": Vector2(ASSET_HALF_WIDTH, ASSET_HALF_WIDTH), "height": 0.0, "visual_height": 0.28,
		"biomes": ["forest", "hills", "flowers", "village", "mesa", "canyon", "savanna", "snow"],
	},
}


## Une flaque ou un animal dévie le bus, même sans lui enlever de cœur.
static func blocks_lane(kind: String) -> bool:
	return kind not in ["", "cone", DELIVERY_BOX, COW_PAT]


static func _eligible(biome: String) -> Array[String]:
	var eligible: Array[String] = []
	for kind: String in DEFINITIONS:
		var definition: Dictionary = DEFINITIONS[kind]
		if definition.has("biomes") and biome not in definition.biomes:
			continue
		if biome not in definition.get("excluded", []):
			eligible.append(kind)
	return eligible


static func themed(biome: String, roll: int, animal: bool) -> String:
	var choices: Array[String] = []
	for kind in _eligible(biome):
		if kind not in BREAKDOWNS and kind != DELIVERY_BOX and DEFINITIONS[kind].get("bumper", false) == animal:
			choices.append(kind)
	return choices[posmod(roll, choices.size())] if not choices.is_empty() else DELIVERY_BOX


static func pick(biome: String, roll: int) -> String:
	var eligible := _eligible(biome)
	var choice := eligible[posmod(roll, eligible.size())]
	# Le quotient garde un tirage de pourcentage distinct du choix de l'obstacle.
	var breakdown_roll := floori(float(roll) / eligible.size())
	if choice in BREAKDOWNS and posmod(breakdown_roll, 100) < BREAKDOWN_REDUCTION_PERCENT:
		for kind: String in BREAKDOWNS:
			eligible.erase(kind)
		var replacement_roll := floori(float(breakdown_roll) / 100)
		return eligible[posmod(replacement_roll, eligible.size())]
	return choice


static func orientation(kind: String, roll: int) -> float:
	match kind:
		"tree_trunk":
			return TRUNK_YAWS[posmod(roll, TRUNK_YAWS.size())]
		"fallen_fir":
			return TREE_YAWS[posmod(roll, TREE_YAWS.size())]
		"broken_car", "broken_bus":
			return PI * ((roll >> 10) % 2)
		"duck", "red_fox", "sand_fox", "white_fox", "tuna":
			return PI * 0.5 if roll % 2 == 0 else -PI * 0.5
		"washing_machine":
			return WASHER_YAWS[posmod(roll, WASHER_YAWS.size())]
	return PI * 0.5 * (roll & 3)


static func appearance(kind: String, biome: String, roll: int) -> Dictionary:
	var properties := {"yaw": orientation(kind, roll)}
	match kind:
		"fallen_fir":
			properties.variant = (roll >> 8) % FIR_VARIANTS
		"boulder":
			properties.merge({"shape": roll % ROCK_SHAPES, "biome": biome})
		"broken_car", "broken_bus":
			properties.merge({"variant": roll % 3, "color_index": (roll >> 6) % 8})
	return properties


static func visual_size(kind: String) -> Vector3:
	var definition: Dictionary = DEFINITIONS[kind]
	var footprint: Vector2 = definition.footprint
	return Vector3(2.0 * footprint.x, definition.get("visual_height", definition.height), 2.0 * footprint.y)


static func lateral_half_span(kind: String, yaw: float) -> float:
	var footprint: Vector2 = DEFINITIONS[kind].footprint
	return footprint.x * absf(cos(yaw)) + footprint.y * absf(sin(yaw))
