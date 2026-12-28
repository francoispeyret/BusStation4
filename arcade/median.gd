extends RefCounted
## Séparation des voies mesurée sur la ligne centrale, commune aux deux bus.

const Road := preload("res://arcade/road.gd")
const LENGTH := 100.0
const TRANSITION := 26.0
const APPROACH := 16.0
const REAR_CLEARANCE := 3.0
const FIRST_START := 350.0
const MIN_START := 300.0
const MAX_START := 600.0
const HALF_WIDTH := Road.LANE_WIDTH * 0.5
const INNER_EDGE := Road.LANE_WIDTH
const WIDENING := Road.LANE_WIDTH * 0.5
const BIOMES := ["hills", "flowers", "forest", "mesa", "desert", "beach", "snow", "canyon"]


static func start_metres(run, marker: int) -> float:
	var driver = run.world_driver()
	if marker < driver.route._first_median_marker or driver.scenic or driver.boss != null \
			or driver.debug_boss_lap > 0 or not driver.debug_giant_id.is_empty():
		return INF
	var level: int = driver.lap_for_road_marker(marker)
	if level <= driver.route._fixed_laps or level % driver.Toll.LAP_INTERVAL == 0 \
			or driver.encounters.planned_for_lap(level) != null or driver.route._boss_lap_biomes.has(marker) \
			or not driver.giant_for_lap(marker).is_empty() or driver.biome_for_lap(marker) not in BIOMES:
		return INF
	if marker == 1:
		return FIRST_START
	# Le décor peut demander un tour à l’avance sans consommer les tirages de la course.
	var offset := hash(Vector2i(driver.course_seed, marker)) % int(MAX_START - MIN_START + 1)
	return (marker - 1) * Road.LAP_METRES + MIN_START + offset


static func factor(run, z: float) -> float:
	return shape(relative_metres(run, Road.metres_at_z(z)))


static func relative_metres(run, metres: float, margin := 0.0) -> float:
	var marker := floori(metres / Road.LAP_METRES) + 1
	var local := metres - (marker - 1) * Road.LAP_METRES
	if marker < 1 or local < MIN_START - margin or local > MAX_START + LENGTH + margin:
		return -INF
	return metres - start_metres(run, marker)


static func shape(relative: float) -> float:
	return smoothstep(0.0, TRANSITION, minf(relative, LENGTH - relative))


static func lane(lane_index: float, split: float) -> float:
	return lane_index + signf(lane_index) * split * WIDENING / Road.LANE_WIDTH


## Anticiper la pointe pour dégager la carrosserie, même si le bus arrive au centre.
static func clearance(relative: float, half_span: float) -> float:
	# À la sortie, le conducteur retrouve toute la largeur dès que l’arrière est passé.
	var clearance_weight := smoothstep(-APPROACH, 0.0, relative) * (1.0 - smoothstep(LENGTH, LENGTH + REAR_CLEARANCE, relative))
	return HALF_WIDTH * shape(relative) + (half_span + 0.25) * clearance_weight


static func inner_lane(relative: float) -> float:
	var approach := smoothstep(-APPROACH, 10.0, relative)
	var merge := smoothstep(0.0, TRANSITION, LENGTH - relative)
	return Road.LANE_WIDTH * approach * merge + WIDENING * shape(relative)
