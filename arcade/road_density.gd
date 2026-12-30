extends RefCounted
## La difficulté commune agit sur le rythme des tirages, qui restent propres à la graine.

const START_PERCENT := 10
const LAP_INTERVAL := 1
const LAP_STEP := 10
const ITEM_RATE_MULTIPLIER := 1.5
const TRAFFIC_RATE_MULTIPLIER := 1.75
const ITEM_MIN_GAP := 4.5
const TRAFFIC_MIN_GAP := 18.0


static func automatic_gain(lap: int) -> int:
	var completed_laps := maxi(0, lap - 1)
	return floori(completed_laps / float(LAP_INTERVAL)) * LAP_STEP


static func gaps(difficulty_percent: int) -> Vector2:
	var factor := 1.0 + difficulty_percent / 100.0
	return Vector2(
		maxf(ITEM_MIN_GAP, 33.0 / (ITEM_RATE_MULTIPLIER * factor)),
		maxf(TRAFFIC_MIN_GAP, 170.0 / (TRAFFIC_RATE_MULTIPLIER * factor)))
