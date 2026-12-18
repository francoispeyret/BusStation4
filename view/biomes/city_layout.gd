extends RefCounted
## Plan commun à la chaussée, aux trottoirs et aux parcelles de la ville.

const Giants := preload("res://arcade/giants.gd")
const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")

const BLOCK_LENGTH := Terrain.BLOCK_LENGTH
const CROSS_FROM := 26.0
const CROSS_TO := 38.0
const CROSSWALK_NEAR := 22.8
const CROSSWALK_FAR := 38.8
const CROSSWALK_LENGTH := 2.4
const AVENUES := [55.0, 87.0, 119.0]
const AVENUE_HALF_WIDTH := 4.8
const SIDEWALK_WIDTH := 2.2
const BOULEVARD_SIDEWALK := 4.2
const SIDEWALK_TOP := 0.13
const EDGE := 147.0
const PLAZA_FAR := 14.0
const PLAZA_FROM := 42.0
const PLAZA_TO := 69.5

static func widening(run) -> float:
	return run.road_half_width - Road.ROAD_HALF_WIDTH

static func has_crossing(start: int, run) -> bool:
	var a := start + CROSSWALK_NEAR
	var b := start + CROSSWALK_FAR + CROSSWALK_LENGTH
	var lap := Terrain.lap_at(a)
	if Terrain.biome_at(a, run) != "city" or Terrain.biome_at(b, run) != "city":
		return false
	# Le parvis remplace le carrefour uniquement si la tour en coupe la rue.
	if run.giant_for_lap(lap).get("id") == "moth":
		var center := Giants.center_z(lap)
		if center + 14.0 > start + CROSS_FROM and center - 12.0 < start + CROSS_TO:
			return false
	return b < Road.stop_z(lap) - 9.0 or a > Road.stop_z(lap) + 9.0

static func plaza_side(start: int, run) -> int:
	var block := floori(float(start) / BLOCK_LENGTH)
	if posmod(block, 5) != 2 or Terrain.biome_at(start + PLAZA_FROM, run) != "city" \
			or Terrain.biome_at(start + PLAZA_TO, run) != "city":
		return 0
	var lap := Terrain.lap_at(start + PLAZA_FROM)
	if Road.stop_z(lap) >= start + PLAZA_FROM - 9.0 and Road.stop_z(lap) <= start + PLAZA_TO + 9.0:
		return 0
	return 1 if posmod(block, 2) == 0 else -1
