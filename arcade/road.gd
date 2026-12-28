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
## Deux périodes du tracé d’origine, découpées en portions d’environ 105 m.
const PERIOD_Z := TAU / 0.001
const SECTION_COUNT := 60
const SECTION_METRES := PERIOD_Z / SECTION_COUNT
const HALF_SECTION := SECTION_METRES * 0.5
const STRAIGHT_SECTIONS := [2, 8, 14, 20, 26, 33, 40, 47, 56]
const STRAIGHT_TRANSITION := SECTION_METRES * 0.30
# Les courbes ouvertes compensent la longueur ajoutée par les S pour que
# les bornes des courses sauvegardées ne dérivent pas d’un cycle à l’autre.
const BEND_OFFSETS := {
	# Six virages serrés, trois dans chaque sens.
	4: -3.8, 11: 3.8, 23: -3.8, 30: 3.8, 42: -3.8, 57: 3.8,
	# Le déport intérieur ouvre les six doubles virages au milieu.
	5: -1.7, 16: -2.2, 27: -1.6, 34: 2.2, 48: 1.8, 53: 2.4,
}
# Le facteur t inverse le déport à mi-parcours. Chaque S s’écarte de
# 1,2 à 1,4 m de part et d’autre du tracé initial.
const S_BENDS := {
	1: 5.0, 7: -6.0, 13: 6.0, 21: -6.0, 25: -5.0,
	32: 6.0, 38: -5.5, 44: -5.0, 50: 5.0, 55: 5.5,
}

const SAMPLES := 2048
const SAMPLE_STEP := PERIOD_Z / SAMPLES

static var _lengths := PackedFloat64Array()
static var _recent_markers: Dictionary = {}
static var _straight_lines := _prepare_straight_lines()


static func road_x(z: float) -> float:
	var base_x := _base_x(z)
	var section_pos := fposmod(z, PERIOD_Z) / SECTION_METRES
	var section := int(section_pos)
	var t := 2.0 * (section_pos - section) - 1.0
	if _straight_lines.has(section):
		var line: Vector2 = _straight_lines[section]
		var line_x := line.x + line.y * t * HALF_SECTION
		return lerpf(base_x, line_x, _smooth_weight(_straight_transition(t)))
	var offset := float(BEND_OFFSETS.get(section, 0.0)) + t * float(S_BENDS.get(section, 0.0))
	var envelope := 1.0 - t * t
	return base_x + offset * envelope * envelope * envelope


static func road_slope(z: float) -> float:
	var base_slope := _base_slope(z)
	var section_pos := fposmod(z, PERIOD_Z) / SECTION_METRES
	var section := int(section_pos)
	var t := 2.0 * (section_pos - section) - 1.0
	if _straight_lines.has(section):
		var line: Vector2 = _straight_lines[section]
		var line_x := line.x + line.y * t * HALF_SECTION
		var u := _straight_transition(t)
		var remaining := 1.0 - u
		var weight_slope := -signf(t) * 30.0 * u * u * remaining * remaining / STRAIGHT_TRANSITION
		return lerpf(base_slope, line.y, _smooth_weight(u)) + weight_slope * (line_x - _base_x(z))
	# Dérivée de (déport + t × amplitude du S) × (1 − t²)³ par rapport à z.
	var offset := float(BEND_OFFSETS.get(section, 0.0))
	var amplitude := float(S_BENDS.get(section, 0.0))
	var envelope := 1.0 - t * t
	var derivative := amplitude * (1.0 - 7.0 * t * t) - 6.0 * offset * t
	return base_slope + derivative * envelope * envelope / HALF_SECTION


static func _base_x(z: float) -> float:
	return 11.0 * sin(z * 0.012) + 8.0 * sin(z * 0.022 + 0.7)


static func _base_slope(z: float) -> float:
	return 0.132 * cos(z * 0.012) + 0.176 * cos(z * 0.022 + 0.7)


static func _prepare_straight_lines() -> Dictionary:
	var lines := {}
	# La sécante du tracé d’origine répartit le déport entre les deux raccords.
	var chord_half := SECTION_METRES / 3.0
	for section: int in STRAIGHT_SECTIONS:
		var center := (section + 0.5) * SECTION_METRES
		var start_x := _base_x(center - chord_half)
		var end_x := _base_x(center + chord_half)
		lines[section] = Vector2((start_x + end_x) * 0.5, (end_x - start_x) / (2.0 * chord_half))
	return lines


static func _straight_transition(t: float) -> float:
	return minf(1.0, (1.0 - absf(t)) * HALF_SECTION / STRAIGHT_TRANSITION)


## Raccord quintique à la ligne droite, avec pente et courbure continues.
static func _smooth_weight(u: float) -> float:
	return u * u * u * (10.0 + u * (-15.0 + 6.0 * u))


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
