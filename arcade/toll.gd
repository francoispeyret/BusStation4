extends RefCounted
## Les coordonnées du péage et le choix appartiennent à la route partagée.

const Road := preload("res://arcade/road.gd")
const LAP_INTERVAL := 8
const CHOICE_STEP := 10
const OFFSET := 146.0
const APPROACH := -132.0
const CLEAR_FROM := -80.0
const FORK_FROM := -56.0
const CHOICE_AT := -48.0
const OPEN_AT := -20.0
const FULL_FROM := -19.0
const FULL_TO := 15.0
const FORK_TO := 59.0
const CLEAR_TO := 82.0
const INNER_EDGE := 2.15
const MEDIAN_HEIGHT := 0.23
const WIDENING := 3.25
const LIMIT_KMH := 80.0
const OPEN_SECONDS := 0.62

var marker: int
var z: float
var paid := false
var sides: Dictionary[int, int] = {}
var _raised_at: Dictionary[int, float] = {}


func _init(road_marker: int) -> void:
	marker = road_marker
	z = gate_z(marker)


static func gate_z(road_marker: int) -> float:
	return Road.z_for_lap(road_marker) + OFFSET


static func fork(relative_z: float) -> float:
	return smoothstep(FORK_FROM, FULL_FROM, relative_z) * (1.0 - smoothstep(FULL_TO, FORK_TO, relative_z))


func raise_barrier(side: int, time: float) -> bool:
	if _raised_at.has(side):
		return false
	_raised_at[side] = time
	return true


func rebase_time(offset: float) -> void:
	for side in _raised_at:
		_raised_at[side] += offset


func opening(side: int, time: float) -> float:
	return smoothstep(0.0, OPEN_SECONDS, time - _raised_at.get(side, INF))
