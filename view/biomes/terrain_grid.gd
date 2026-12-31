extends RefCounted
## Les placements et le rendu échantillonnent les mêmes triangles, dans le
## repère de la section. La courbure de caméra s'applique ensuite au shader.

const Native := preload("res://native/terrain/backend.gd")
const City := preload("res://view/biomes/city_layout.gd")
const Village := preload("res://view/biomes/village_layout.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Road := preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const Toll := preload("res://arcade/toll.gd")
const GiantScenery := preload("res://view/giants/scenery.gd")
const STEP := 4
const OUTER_BANDS := [88.0, 120.0, 164.0, 220.0, 300.0, 400.0]
const GROUND_Y := Terrain.GROUND_Y
const VERGE_Y := -0.015
const SHOULDER_Y := -0.030
const MEDIAN_Y := 0.16
# Desserte du quai depuis la voie extérieure, y compris en coopération.
const BAY_WIDTH := 3.0
const BAY_PLATEAU := 9.0
const BAY_END := 22.0

static var bands := PackedFloat64Array()
static var _jitter := PackedFloat64Array()

var generator
var start: int
var run
var city_crossing: bool
var city_plaza: int
var village: Village
var transition: Terrain.Transition
var giant_site
var shoreline
var median_rows: Dictionary[float, float] = {}
var _rows: Dictionary[float, PackedVector3Array] = {}
var _cuts: Dictionary[int, float] = {}
var _water_biome := ""
var _water_from := INF
var _water_to := -INF

func _init(course, section_start: int) -> void:
	run = course
	start = section_start
	var half := City.BLOCK_LENGTH * 0.5
	transition = Terrain.transition_at(start + half, run, half + Terrain.TRANSITION + STEP)
	var lap := Terrain.lap_at(start)
	_water_biome = run.biome_for_lap(lap)
	if _water_biome in Terrain.WATER_LEVELS:
		_water_from = Road.z_for_lap(lap) + Terrain.TRANSITION
		_water_to = Road.z_for_lap(lap + 1) - Terrain.TRANSITION
	city_crossing = City.has_crossing(start, run)
	city_plaza = City.plaza_side(start, run)
	village = Village.new(start, run)
	giant_site = GiantScenery.for_section(run, start, City.BLOCK_LENGTH)
	if giant_site and giant_site.has_method(&"shore_distance"):
		shoreline = giant_site
	if bands.is_empty():
		_prepare_bands()
	generator = Native.create(self, bands, _jitter)


static func _prepare_bands() -> void:
	for i in range(OUTER_BANDS.size() - 1, -1, -1):
		bands.append(-OUTER_BANDS[i])
	for offset in range(-64, 65, STEP):
		bands.append(offset)
	bands.append_array(PackedFloat64Array(OUTER_BANDS))
	_jitter.resize(bands.size())
	for i in range(1, bands.size() - 1):
		var spacing := minf(bands[i] - bands[i - 1], bands[i + 1] - bands[i])
		_jitter[i] = 0.30 * spacing * smoothstep(13.0, 27.0, absf(bands[i]))

func row(z: float) -> PackedVector3Array:
	if _rows.has(z):
		return _rows[z]
	var lap := Terrain.lap_at(z)
	var biome: String = run.biome_for_lap(lap)
	var border := absf(z - transition.marker) if transition else INF
	var salt := floori(z)
	var gate_z: float = run.toll_z_at(z)
	var plaza := Toll.fork(z - gate_z)
	# Partager la même ouverture entre le sol, le bitume et les plantations.
	var split := Median.factor(run, z)
	if split > 0.0:
		median_rows[z] = split
	if generator:
		var points: PackedVector3Array = generator.row(Native.BIOMES.find(biome), z, plaza)
		_rows[z] = points
		return points
	var result := PackedVector3Array()
	for i in bands.size():
		var offset := bands[i]
		var shift := 0.0
		# Les bords de saumure suivent les rangées et les bandes sans décalage.
		if biome not in ["salines", "harbor"] and _jitter[i] > 0.0 and border > 0.00001:
			offset += _jitter[i] * (2.0 * sample(i, salt, 19) - 1.0)
			shift = minf(minf(_jitter[i], 1.2), border * 0.86) * (2.0 * sample(i, salt, 23) - 1.0)
		var x := Road.road_x(z + shift) + offset
		var lateral := Terrain.base_offset(offset, run)
		var y := Terrain.height(biome, lateral, z + shift, transition) + GROUND_Y
		if giant_site:
			y = giant_site.height(y, lateral, z + shift)
		if plaza > 0.0:
			var edge: float = run.drivable_half_width + plaza * 7.0
			y = lerpf(y, GROUND_Y, smoothstep(0.0, 0.55, plaza) * (1.0 - smoothstep(edge, edge + 5.0, absf(offset))))
		result.append(Vector3(x, y, start - z - shift))
	_rows[z] = result
	return result

func cut_at(z: int) -> float:
	if _cuts.has(z):
		return _cuts[z]
	var lap := Terrain.lap_at(z)
	var border := Road.z_for_lap(lap + 1)
	var cut := border if border > z and border < z + STEP and run.biome_for_lap(lap) != run.biome_for_lap(lap + 1) else INF
	_cuts[z] = cut
	return cut

static func sample(band: int, z: int, salt: int) -> float:
	return float(hash(Vector3i(band, z, salt)) & 0xffff) / 65535.0

static func reverse_diagonal(band: int, z: int) -> bool:
	return sample(band, z, 979) > 0.5

static func center_at(z: float) -> float:
	var a := floorf(z / STEP) * STEP
	var b := a + STEP
	var boundary := Road.z_for_lap(Terrain.lap_at(a) + 1)
	if boundary > a and boundary < b:
		if z < boundary:
			b = boundary
		else:
			a = boundary
	return lerpf(Road.road_x(a), Road.road_x(b), (z - a) / (b - a))

func height(x: float, z: float, include_paving := true) -> float:
	var h := _facet_height(x, z)
	var biome := Terrain.biome_at(z, run)
	if biome in Terrain.WATER_LEVELS:
		h = maxf(h, water_height(biome, z))
	return maxf(h, _paving_height(x, z, biome, center_at(z))) if include_paving else h

## Les neuf points d’appui partagent trois rangées. Calculer une seule fois
## par rangée le tracé exact, l’axe du maillage et le niveau de l’eau.
func height_range(rect: Rect2) -> Vector2:
	var limits := Vector2(INF, -INF)
	for local: float in [rect.position.y, rect.get_center().y, rect.end.y]:
		var z := start - local
		var biome := Terrain.biome_at(z, run)
		var water := water_height(biome, z) if biome in Terrain.WATER_LEVELS else -INF
		var center := center_at(z)
		var axis := Road.road_x(z)
		for x: float in [rect.position.x, rect.get_center().x, rect.end.x]:
			var h := maxf(_facet_at_offset(x, z, x - axis), water)
			h = maxf(h, _paving_height(x, z, biome, center))
			limits.x = minf(limits.x, h)
			limits.y = maxf(limits.y, h)
	return limits

func water_height(biome: String, z: float) -> float:
	# Hors des raccords de relief, toute la rive partage le même niveau.
	if biome == "bridge" or (z >= _water_from and z <= _water_to and biome == _water_biome):
		return float(Terrain.WATER_LEVELS[biome]) + GROUND_Y
	return Terrain.water_level(biome, z, run) + GROUND_Y

func has_shore(biome: String) -> bool:
	return biome in Terrain.SHORE_BIOMES or (biome == "bridge" and transition != null)

func shore_distance(biome: String, x: float, z: float) -> float:
	return Terrain.shore_distance(biome, x, z, shoreline, transition)

func is_wet(biome: String, x: float, z: float) -> bool:
	return _facet_height(x, z) <= water_height(biome, z) + 0.0001

func _facet_height(x: float, z: float) -> float:
	return _facet_at_offset(x, z, x - Road.road_x(z))

func _facet_at_offset(x: float, z: float, offset: float) -> float:
	var origin := floori(z / STEP) * STEP
	var band := clampi(bands.bsearch(offset) - 1, 0, bands.size() - 2)
	var point := Vector2(x, start - z)
	# Une rangée irrégulière peut passer de l'autre côté du Z de référence.
	for shift: int in [0, -STEP, STEP]:
		var along := origin + shift
		var end := along + STEP
		var cut := cut_at(along)
		if cut < INF:
			var h := _height_in_row(point, band, along, cut)
			if h == INF:
				h = _height_in_row(point, band, cut, end)
			if h != INF:
				return h
		else:
			var h := _height_in_row(point, band, along, end)
			if h != INF:
				return h
	return Terrain.height_at(offset, z, run) + GROUND_Y

func _height_in_row(point: Vector2, band: int, from: float, to: float) -> float:
	var near := row(from)
	var far := row(to)
	for i in range(maxi(0, band - 2), mini(band + 3, bands.size() - 1)):
		var a := near[i]
		var b := near[i + 1]
		var c := far[i + 1]
		var d := far[i]
		# La bande estimée peut déborder sur ses voisines. Écarter les
		# quadrilatères hors de portée avant les deux tests barycentriques.
		if point.x < minf(a.x, d.x) - 0.002 or point.x > maxf(b.x, c.x) + 0.002:
			continue
		var h := INF
		if reverse_diagonal(i, floori(from)):
			h = _on_face(point, a, d, b)
			if h == INF:
				h = _on_face(point, b, d, c)
		else:
			h = _on_face(point, a, c, b)
			if h == INF:
				h = _on_face(point, a, d, c)
		if h != INF:
			return h
	return INF

func drivable_edge(z: float) -> float:
	if median_rows.is_empty():
		return run.drivable_half_width
	return Median.drivable_edge(run, Median.factor(run, z))

func _paving_height(x: float, z: float, biome: String, center: float) -> float:
	var lateral := absf(x - center)
	if biome == "city":
		var local := z - start
		var wide := City.widening(run)
		if city_crossing and local >= City.CROSS_FROM and local <= City.CROSS_TO and absf(x) <= City.EDGE + wide:
			return 0.0
		if lateral <= run.drivable_half_width:
			return 0.0
		if lateral <= run.drivable_half_width + City.BOULEVARD_SIDEWALK:
			return City.SIDEWALK_TOP
		if city_plaza == signf(x - center) and local >= City.PLAZA_FROM and local <= City.PLAZA_TO \
				and lateral <= run.drivable_half_width + City.PLAZA_FAR:
			return City.SIDEWALK_TOP
		for street: float in City.AVENUES:
			var distance := absf(absf(x) - street - wide)
			if distance <= City.AVENUE_HALF_WIDTH:
				return 0.0
			if distance <= City.AVENUE_HALF_WIDTH + City.SIDEWALK_WIDTH:
				return City.SIDEWALK_TOP
		return -INF
	if biome == "village":
		var side := 1 if x > center else -1
		var local := z - start
		if village.built_up(side) and not village.in_path(side, local) and lateral > run.drivable_half_width:
			if lateral <= run.drivable_half_width + Village.WALK_WIDTH:
				return Village.WALK_TOP
			if village.square(side) and local >= Village.SQUARE_FROM and local <= Village.SQUARE_TO \
					and lateral <= run.drivable_half_width + Village.SQUARE_DEPTH:
				return Village.WALK_TOP
	if not median_rows.is_empty() and lateral <= Median.DRIVABLE_EDGE and lateral <= drivable_edge(z):
		return road_height(x - center, z, run)
	if lateral > run.road_half_width and _on_stop_bay(x - center, z, biome, run):
		return 0.0
	return _road_strip_height(lateral, biome, run)

static func bay_width(distance: float) -> float:
	return BAY_WIDTH * (1.0 - smoothstep(BAY_PLATEAU, BAY_END, absf(distance)))

static func _on_stop_bay(offset: float, z: float, biome: String, course) -> bool:
	if biome in ["city", "village", "bridge"] or absf(offset) > course.road_half_width + BAY_WIDTH:
		return false
	var lap := Terrain.lap_at(z)
	var delta := z - Road.stop_z(lap)
	if absf(delta) > BAY_END + STEP or signf(offset) != course.stop_side(lap):
		return false
	# Interpoler les mêmes deux rangées que le ruban de bitume.
	var local := fposmod(z, STEP)
	var width := lerpf(bay_width(delta - local), bay_width(delta - local + STEP), local / STEP)
	return absf(offset) <= course.road_half_width + width

static func _road_strip_height(lateral: float, biome: String, course) -> float:
	if lateral <= course.road_half_width or biome == "city":
		return 0.0
	if biome in Terrain.SOFT_SHOULDERS:
		return -INF
	if lateral <= course.road_half_width + float(Terrain.SHOULDER.get(biome, 0.68)):
		return VERGE_Y
	return SHOULDER_Y if lateral <= course.drivable_half_width else -INF

## Niveau de roulement avant la courbure de caméra, accotement compris.
static func road_height(offset: float, z: float, course) -> float:
	var lateral := absf(offset)
	if lateral >= Median.INNER_EDGE and lateral <= course.road_half_width:
		return 0.0
	var median := Median.factor(course, z)
	if lateral > Median.drivable_edge(course, median):
		return Terrain.height_at(offset, z, course)
	if lateral < Median.HALF_WIDTH * median:
		return MEDIAN_Y * median
	if lateral < Median.INNER_EDGE * median:
		return SHOULDER_Y
	if lateral <= Median.road_edge(course, median):
		return 0.0
	var split := Toll.fork(z - course.toll_z_at(z))
	if split > 0.0:
		return 0.0 if lateral <= course.road_half_width + split * Toll.WIDENING else -0.02
	var biome := Terrain.biome_at(z, course)
	if _on_stop_bay(offset, z, biome, course):
		return 0.0
	var strip := _road_strip_height(lateral, biome, course)
	return strip if strip != -INF else GROUND_Y + Terrain.height_at(offset, z, course)

static func _on_face(point: Vector2, a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ac := Vector2(c.x - a.x, c.z - a.z)
	var ap := point - Vector2(a.x, a.z)
	var determinant := ab.cross(ac)
	if absf(determinant) < 0.00001:
		return INF
	var u := ap.cross(ac) / determinant
	var v := ab.cross(ap) / determinant
	if minf(u, v) < -0.00001 or u + v > 1.00001:
		return INF
	return a.y + u * (b.y - a.y) + v * (c.y - a.y)
