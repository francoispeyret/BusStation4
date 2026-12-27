extends RefCounted
## Une clé absente représente le rang zéro.

const BASE_SPELL_CAPACITY := 1
const BRANCHES := [
	["dodge", "offroad", "hydro"],
	["speed", "rocket", "jump_height"],
	["capacity", "swap", "direct"],
	["airstyle_small", "airstyle_big", "airstyle_ultra"],
]
const LIMITS := {
	"dodge": 5, "offroad": 3, "hydro": 3,
	"speed": 10, "rocket": 1, "jump_height": 3,
	"capacity": 2, "swap": 1, "direct": 1,
	"airstyle_small": 1, "airstyle_big": 1, "airstyle_ultra": 1,
}


static func cost(id: String) -> int:
	return 3 if id in ["airstyle_small", "airstyle_big", "airstyle_ultra"] else 1


static func spent(ranks: Dictionary) -> int:
	var total := 0
	for id in LIMITS:
		total += cost(id) * int(ranks.get(id, 0))
	return total


static func dodge_width(rank: int, recent := 0) -> float:
	return 0.5 + 0.1 * maxi(0, rank - recent)


static func airstyle_small_threshold(ranks: Dictionary) -> int:
	return 3 - int(ranks.get("airstyle_small", 0))


static func airstyle_big_threshold(ranks: Dictionary) -> int:
	return 4 - int(ranks.get("airstyle_big", 0))


static func airstyle_ultra_threshold(ranks: Dictionary) -> int:
	return 6 - int(ranks.get("airstyle_ultra", 0))


static func jump_factor(ranks: Dictionary) -> float:
	return 1.0 + 0.1 * int(ranks.get("jump_height", 0))


static func valid_ranks(ranks: Dictionary) -> bool:
	for id in ranks:
		var rank = ranks[id]
		if not id is String or not LIMITS.has(id) or not rank is int or rank < 0 or rank > LIMITS[id]:
			return false
	return true
