extends RefCounted
## Plan commun au sol et aux parcelles. Les équipements du bourg sont répartis
## par rapport à l'entrée du biome, indépendamment de la graine et du streaming.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const BLOCK_LENGTH := Terrain.BLOCK_LENGTH
const CROSS := 32.0
const CROSS_HALF := 3.65
const TRACK_INNER := 0.96
const TRACK_OUTER := 1.53
const WALK_WIDTH := 2.45
const WALK_TOP := 0.09
const SQUARE_FROM := 38.5
const SQUARE_TO := 68.5
const SQUARE_DEPTH := 14.5

var section_start: int
var first := 0.0
var last := 0.0
var quarter := -1
var _cross_sides: Array[int] = []

func _init(start: int, run) -> void:
	section_start = start
	var lap := Terrain.lap_at(start + BLOCK_LENGTH * 0.5)
	if run.biome_for_lap(lap) != "village":
		lap = Terrain.lap_at(start)
		if run.biome_for_lap(lap) != "village":
			lap = Terrain.lap_at(start + BLOCK_LENGTH - 0.001)
			if run.biome_for_lap(lap) != "village":
				return
	var beginning := Road.z_for_lap(lap)
	first = maxf(0.0, beginning - start)
	last = minf(BLOCK_LENGTH, Road.z_for_lap(lap + 1) - start)
	if (start < beginning and lap > 1 and run.biome_for_lap(lap - 1) == "village") or lap == 1:
		first = 0.0
	if last < BLOCK_LENGTH and run.biome_for_lap(lap + 1) == "village":
		last = BLOCK_LENGTH
	quarter = floori((start + BLOCK_LENGTH * 0.5 - beginning) / BLOCK_LENGTH)
	var path_z := start + CROSS
	if first > CROSS - CROSS_HALF - 0.5 or last < CROSS + CROSS_HALF + 0.5:
		return
	if quarter in [0, 7] or absf(path_z - Road.stop_z(lap)) < 14.0:
		return
	_cross_sides.assign([-1, 1] if quarter not in [3, 5, 6, 8] else [1 if quarter == 6 else -1])

func has_path(side: int) -> bool:
	return side in _cross_sides

func in_path(side: int, local: float, margin := 0.0) -> bool:
	return has_path(side) and absf(local - CROSS) < CROSS_HALF + margin

func built_up(side: int) -> bool:
	match quarter:
		1, 10: return side > 0
		2, 9: return side < 0
		3, 4, 5, 6, 7, 8: return true
	return false

func square(side: int) -> bool:
	return (quarter == 5 and side < 0 or quarter == 6 and side > 0) and last >= SQUARE_TO

func farmyard(side: int) -> bool:
	return (quarter == 1 and side < 0) or (quarter == 10 and side < 0) or (quarter == 11 and side > 0)

func path_depth(side: int) -> float:
	return 53.0 if built_up(side) else 60.0

func field_band(side: int) -> Vector2:
	if built_up(side):
		return Vector2(40.0 if square(side) else 34.0, 60.0)
	return Vector2(20.0 if farmyard(side) else 9.0, 57.0)

func spans(side: int, margin: float, ends: float) -> Array[Vector2]:
	var begin := first + ends
	var end := last - ends
	if not has_path(side):
		return [Vector2(begin, end)]
	return [Vector2(begin, CROSS - CROSS_HALF - margin), Vector2(CROSS + CROSS_HALF + margin, end)]
