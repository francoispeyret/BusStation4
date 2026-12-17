extends RefCounted
## Chaque rang du garage coûte un point. Une clé absente représente le rang zéro.

const BASE_SPELL_CAPACITY := 1
const BRANCHES := [
	["dodge", "offroad", "hydro"],
	["speed", "rocket"],
	["capacity", "swap", "direct"],
]
const LIMITS := {
	"dodge": 3, "offroad": 3, "hydro": 3,
	"speed": 10, "rocket": 1,
	"capacity": 2, "swap": 1, "direct": 1,
}


static func valid_ranks(ranks: Dictionary) -> bool:
	for id in ranks:
		var rank = ranks[id]
		if not id is String or not LIMITS.has(id) or not rank is int or rank < 0 or rank > LIMITS[id]:
			return false
	return true
