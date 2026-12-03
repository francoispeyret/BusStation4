extends RefCounted
## Les emprises de façade sont partagées par le décor et par la finale du taxi.

const City := preload("res://view/biomes/city_layout.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const LOT_MARGIN := 0.40
const INNER_DEPTH := 19.0
const BUILDING_WIDTH := 12.35
const BUILDING_DEPTH := 12.70

class CrashLot:
	var section_start: int
	var row: int
	var side: int
	var z: float
	var face_x: float
	var transform: Transform3D

	func pose_at(reference_z: float) -> Transform3D:
		var pose := transform
		pose.origin.z = reference_z - z
		return pose

static func limits(crossing: bool) -> Array[float]:
	if crossing:
		return [0.55, 11.0, 22.35, 41.4, 56.0, City.BLOCK_LENGTH - 0.55]
	return [0.55, 14.5, 28.7, 42.8, 57.1, City.BLOCK_LENGTH - 0.55]

static func frontage(side: int, from: float, to: float, run) -> float:
	var edge := maxf(side * Grid.center_at(from), side * Grid.center_at(to))
	for z in range(ceili(from / Grid.STEP) * Grid.STEP, ceili(to), Grid.STEP):
		edge = maxf(edge, side * Grid.center_at(z))
	return edge + run.drivable_half_width + City.BOULEVARD_SIDEWALK + 0.35

static func rear_edge(run) -> float:
	return City.AVENUES.front() + City.widening(run) - City.AVENUE_HALF_WIDTH - City.SIDEWALK_WIDTH - 0.60

static func inner_edge(front: float, back: float) -> float:
	return front + INNER_DEPTH - 0.44 if back - front > INNER_DEPTH + 10.0 else back

static func crash_lots(start: int, run) -> Array[CrashLot]:
	var result: Array[CrashLot] = []
	if Terrain.biome_at(start, run) != "city" or Terrain.biome_at(start + City.BLOCK_LENGTH - 0.001, run) != "city":
		return result
	var edges := limits(City.has_crossing(start, run))
	var plaza := City.plaza_side(start, run)
	var near_side := -1 if posmod(floori(float(start) / City.BLOCK_LENGTH), 2) == 0 else 1
	var far_side := -near_side if plaza != -near_side else near_side
	for row in [1, edges.size() - 2]:
		var side := near_side if row == 1 else far_side
		var from := start + edges[row] + LOT_MARGIN
		var to := start + edges[row + 1] - LOT_MARGIN
		# La borne d'un nouveau tour peut aussi séparer deux tronçons de ville.
		var lap := Terrain.lap_at(from)
		if (lap > 1 and from - Road.z_for_lap(lap) < 4.2) or Road.z_for_lap(lap + 1) - to < 5.2:
			continue
		var front := frontage(side, from, to, run)
		var back := inner_edge(front, rear_edge(run))
		if back - front < 5.8:
			continue
		var lot := CrashLot.new()
		lot.section_start = start
		lot.row = row
		lot.side = side
		lot.z = 0.5 * (from + to)
		lot.face_x = side * (front + 0.22 * (back - front) / BUILDING_DEPTH)
		var dimensions := Vector3((to - from) / BUILDING_WIDTH, 1.0, (back - front) / BUILDING_DEPTH)
		var basis := Basis(Vector3.UP, side * PI * 0.5) * Basis.from_scale(dimensions)
		lot.transform = Transform3D(basis, Vector3(side * 0.5 * (front + back), -0.07, 0.0))
		result.append(lot)
	return result
