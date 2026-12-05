extends RefCounted
## Géométrie en mètres dans le repère historique de la simulation (+Z vers l'avant).

const LANE_WIDTH := 3.65
const ROAD_HALF_WIDTH := 1.5 * LANE_WIDTH
const DRIVABLE_HALF_WIDTH := ROAD_HALF_WIDTH + LANE_WIDTH
## Marge derrière le repère du parcours pour les cadrages larges et les objets longs.
const REAR_VISIBILITY_METRES := 56.0
const LAP_METRES := 1000.0
const STOP_BEFORE_MARKER := 38.0
const STOP_LANE := 1.85
const STOP_CLEAR_BEFORE := 130.0
const JUNCTION_BIOME := "junction"
const JUNCTION_DECISION := 48.0
const JUNCTION_START := 64.0
const JUNCTION_DIVERGED := 132.0
const JUNCTION_REJOIN := 172.0
const JUNCTION_END := 240.0
const JUNCTION_OFFSET := 23.0
const PERIOD_Z := TAU / 0.002
const SAMPLES := 1024
const SAMPLE_STEP := PERIOD_Z / SAMPLES

static var _lengths := PackedFloat64Array()
static var _recent_markers: Dictionary = {}


static func road_x(z: float) -> float:
	return 11.0 * sin(z * 0.012) + 8.0 * sin(z * 0.022 + 0.7)


static func road_slope(z: float) -> float:
	return 0.132 * cos(z * 0.012) + 0.176 * cos(z * 0.022 + 0.7)


static func junction_offset(z: float, lap: int) -> float:
	var along := z - z_for_lap(lap)
	return JUNCTION_OFFSET * (smoothstep(JUNCTION_START, JUNCTION_DIVERGED, along)
		- smoothstep(JUNCTION_REJOIN, JUNCTION_END, along))


static func junction_slope(z: float, lap: int) -> float:
	var along := z - z_for_lap(lap)
	var diverging := clampf((along - JUNCTION_START) / (JUNCTION_DIVERGED - JUNCTION_START), 0.0, 1.0)
	var rejoining := clampf((along - JUNCTION_REJOIN) / (JUNCTION_END - JUNCTION_REJOIN), 0.0, 1.0)
	return 6.0 * JUNCTION_OFFSET * (diverging * (1.0 - diverging) / (JUNCTION_DIVERGED - JUNCTION_START)
		- rejoining * (1.0 - rejoining) / (JUNCTION_END - JUNCTION_REJOIN))


static func _prepare_lengths() -> void:
	if not _lengths.is_empty():
		return
	_lengths.resize(SAMPLES + 1)
	var slope := road_slope(0.0)
	var previous := sqrt(1.0 + slope * slope)
	for i in range(1, SAMPLES + 1):
		slope = road_slope(i * SAMPLE_STEP)
		var scale := sqrt(1.0 + slope * slope)
		_lengths[i] = _lengths[i - 1] + (previous + scale) * 0.5 * SAMPLE_STEP
		previous = scale


static func progress_at(z: float) -> float:
	if z <= 0.0:
		return 0.0
	return (metres_at_z(z) + 1e-8) / LAP_METRES


static func metres_at_z(z: float) -> float:
	_prepare_lengths()
	var cycle := floorf(z / PERIOD_Z)
	var sample_pos := (z - cycle * PERIOD_Z) / SAMPLE_STEP
	var i := mini(SAMPLES - 1, floori(sample_pos))
	var metres := cycle * _lengths[SAMPLES] + lerpf(_lengths[i], _lengths[i + 1], sample_pos - i)
	return metres


static func lap_at_z(z: float) -> int:
	return 1 + floori(progress_at(z))


static func z_for_lap(lap: int) -> float:
	if _recent_markers.has(lap):
		return _recent_markers[lap]
	var z := z_at_distance(maxi(0, lap - 1) * LAP_METRES)
	if _recent_markers.size() >= 8:
		_recent_markers.erase(_recent_markers.keys()[0])
	_recent_markers[lap] = z
	return z


## Le numéro désigne le tour qui se termine au prochain panneau.
static func stop_z(lap: int) -> float:
	return z_for_lap(lap + 1) - STOP_BEFORE_MARKER


static func is_stop_clearway(z: float) -> bool:
	var station := stop_z(lap_at_z(z - STOP_BEFORE_MARKER))
	return z >= station - STOP_CLEAR_BEFORE and z <= station + STOP_BEFORE_MARKER


static func z_at_distance(metres: float) -> float:
	_prepare_lengths()
	var cycle := floorf(metres / _lengths[SAMPLES])
	var within := metres - cycle * _lengths[SAMPLES]
	var lo := 0
	var hi := SAMPLES
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if _lengths[mid] <= within:
			lo = mid
		else:
			hi = mid
	var fraction := (within - _lengths[lo]) / (_lengths[lo + 1] - _lengths[lo])
	return cycle * PERIOD_Z + (lo + fraction) * SAMPLE_STEP
