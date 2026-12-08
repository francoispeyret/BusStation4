extends RefCounted
## Espacement moyen, en mètres, entre deux tentatives de génération sur la route.

const CYCLE_LAPS := 10
const ITEM_RATE_MULTIPLIER := 1.5
const TRAFFIC_RATE_MULTIPLIER := 1.15
const GAPS := [
	# Objet, véhicule. Le dernier tour utilise l'allure facile après le combat.
	Vector2(33.0, 170.0), Vector2(33.0, 170.0), Vector2(33.0, 170.0),
	Vector2(28.0, 145.0), Vector2(24.5, 122.0), Vector2(21.0, 102.0),
	Vector2(17.4, 83.0), Vector2(14.4, 65.0), Vector2(11.6, 49.0),
	Vector2(33.0, 170.0),
]


static func gaps_for_lap(lap: int) -> Vector2:
	var base_gap: Vector2 = GAPS[(maxi(1, lap) - 1) % CYCLE_LAPS]
	return Vector2(base_gap.x / ITEM_RATE_MULTIPLIER, base_gap.y / TRAFFIC_RATE_MULTIPLIER)
