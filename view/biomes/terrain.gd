extends RefCounted
## Distances longitudinales dans le repère historique +Z. Les matériaux et les
## deux rives sont résolus à la position du sol, y compris devant le bus.

const Road = preload("res://arcade/road.gd")
const NAMES := {"hills":"Collines", "village":"Village", "forest":"Forêt", "mesa":"Mésa",
	"desert":"Désert", "beach":"Plage", "bridge":"Pont", "city":"Grande ville", "snow":"Neige",
	Road.JUNCTION_BIOME:"Embranchement"}
## Pigment de base, ombre colorée et glacis clair de chaque paysage.
const PIGMENTS := {
	"hills": [Color("#8d9f63"), Color("#3d7067"), Color("#c9bb72")],
	"village": [Color("#a6a776"), Color("#67816d"), Color("#d9ba84")],
	"forest": [Color("#548065"), Color("#285761"), Color("#a4b473")],
	"mesa": [Color("#bd7464"), Color("#834963"), Color("#efa979")],
	"desert": [Color("#d6a36f"), Color("#a66770"), Color("#f3cd87")],
	"beach": [Color("#dbb78c"), Color("#aa747a"), Color("#efd3a7")],
	"city": [Color("#9197a1"), Color("#625a73"), Color("#bdb1b5")],
	"snow": [Color("#c6dce1"), Color("#7697b4"), Color("#f5edde")],
	Road.JUNCTION_BIOME: [Color("#7d9a5d"), Color("#4f7455"), Color("#c9bd76")],
}
const VERGE := {"hills":Color("#a7aa72"), "village":Color("#cbb89c"), "forest":Color("#89936c"), "mesa":Color("#d8a47f"),
	"desert":Color("#e3bf8e"), "beach":Color("#ddbb91"), "bridge":Color("#a7b9b8"), "city":Color("#b9b3b8"), "snow":Color("#dbe7e9")}
const SHOULDER := {"village":6.0, "bridge":4.33, "city":6.90, "snow":1.16}
const SOFT_SHOULDERS := ["hills", "snow", "desert", "beach", Road.JUNCTION_BIOME]
const ASPHALT := {"bridge":Color("#566775"), "city":Color("#4f4e62"), "snow":Color("#576475")}
const GROUND_CURVATURE := 0.00095 # Même courbure que course_paint.gdshader.
const GROUND_BEND_START := 24.0
const LAND_PIGMENT := 0.6
const WATER_PIGMENT := 0.25
const JUNCTION_MEADOW := [Color("#99c76a"), Color("#5d9f72"), Color("#d9de90")]
const JUNCTION_BADLANDS := [Color("#6b605c"), Color("#4d435c"), Color("#937765")]
const SHORE_BIOMES := ["mesa", "desert", "beach"]
const WATER_LEVELS := {"mesa": -0.68, "desert": -0.58, "beach": -1.70, "bridge": -4.4}

static func lap_at(z: float) -> int:
	return 1 + floori(Road.progress_at(z))

static func biome_at(z: float, run) -> String:
	return run.biome_for_lap(lap_at(z))

static func _shape(biome: String) -> String:
	return "meadow" if biome in ["hills", "forest"] else biome

static func terrain_scale(z: float, lap: int, biome: String, run) -> float:
	var dist := 32.0
	var before := z - Road.z_for_lap(lap)
	var after := Road.z_for_lap(lap + 1) - z
	if lap > 1 and before < 32.0 and _shape(run.biome_for_lap(lap - 1)) != _shape(biome):
		dist = before
	if after < 32.0 and _shape(run.biome_for_lap(lap + 1)) != _shape(biome):
		dist = after
	return smoothstep(0, 32, dist)

static func height_at(offset: float, z: float, run) -> float:
	var lap := lap_at(z)
	var biome: String = run.biome_for_lap(lap)
	return height(biome, base_offset(offset, run), z) * terrain_scale(z, lap, biome, run)

static func base_offset(offset: float, run) -> float:
	var extra: float = run.road_half_width - Road.ROAD_HALF_WIDTH
	return signf(offset) * maxf(0.0, absf(offset) - extra)

static func basin(offset: float, z: float, period: float, center_z: float, shore: float, rx: float, rz: float) -> float:
	var cycle := floori((z - center_z) / period + 0.5)
	var dx := (offset - (-shore if posmod(cycle, 2) else shore)) / rx
	var dz := (z - cycle * period - center_z) / rz
	return dx * dx + dz * dz

static func tide(z: float) -> float:
	return 20 + 0.95 * sin(z * 0.065) + 0.75 * cos(z * 0.024)

static func wind(x: float, z: float) -> float:
	return sin(x * 0.139 + z * 0.034 + 1.55 * sin(z * 0.016))

static func lake(x: float, z: float) -> float:
	return basin(x, z, 288, 108, 29, 16, 38)

static func oasis(x: float, z: float) -> float:
	return basin(x, z, 432, 180, 26, 14, 29)

static func height(biome: String, x: float, z: float) -> float:
	var h := 0.0
	match biome:
		"hills", "forest":
			var side := signf(x)
			var ridge := 4.8 + 2.4 * sin(z * 0.030 + side * 1.5) + 1.4 * cos(z * 0.018 + x * 0.040) + 0.9 * sin(z * 0.048 - x * 0.024)
			var crest := 1.0 - absf(sin(z * 0.032 - x * 0.057 + side * 2.4))
			h = smoothstep(8.5, 42, absf(x)) * ridge + smoothstep(23, 72, absf(x)) * crest * crest * 9.0
		"village":
			h = smoothstep(30, 66, absf(x)) * (2.6 + 2.2 * sin(z * 0.026 + x * 0.048))
		"mesa":
			var terrace := smoothstep(10, 28, absf(x)) * (4.4 + 2.7 * sin(x * 0.083 + z * 0.025))
			var rise := terrace + smoothstep(27, 45, absf(x)) * (4.5 + 2.2 * cos(x * 0.032 - z * 0.033))
			h = _shore_height(lake(x, z) - 1.03, WATER_LEVELS[biome], rise, 0.53, 2.8)
		"desert":
			var slope := clampf((absf(x) - 7.4) / 22, 0, 1)
			var dune := slope * slope * (1 + wind(x, z)) * (4.4 + 2.1 * sin(z * 0.018 - x * 0.042))
			h = _shore_height(oasis(x, z) - 1.05, WATER_LEVELS[biome], dune, 0.59, 2.1)
		"beach":
			if x < 0:
				var shelf := clampf((-x - 7) / 23, 0, 1)
				h = shelf * shelf * (7.5 + 3.2 * sin(z * 0.073 + x * 0.127) + 2.3 * cos(z * 0.033))
			else:
				var edge := tide(z) - 0.90
				var distance := edge - x
				h = _shore_height(distance, WATER_LEVELS[biome], 0.0, edge - 7.5, 0.17)
		"bridge":
			h = WATER_LEVELS[biome]
		"snow":
			var drift := 3.85 + 1.85 * sin(z * 0.039 + x * 0.067) + 0.66 * cos(z * 0.083)
			var crest := 1.0 - absf(sin(z * 0.036 + x * 0.048))
			h = smoothstep(7, 34, absf(x)) * drift + smoothstep(28, 72, absf(x)) * crest * 9.0
		Road.JUNCTION_BIOME:
			var ridge := 3.8 + 1.7 * sin(z * 0.041 + x * 0.072)
			h = smoothstep(36.0, 62.0, absf(x)) * ridge
			var gullies := 1.0 - absf(cos(x * 0.24 - z * 0.10))
			h += smoothstep(40.0, 72.0, x) * maxf(0.0, junction_light(x, z)) * (2.0 + gullies * 4.5)
	return h * clampf((absf(x) - 12) / 4, 0, 1) if h > 0 else h

static func _shore_height(distance: float, water_level: float, relief: float, width: float, drop: float) -> float:
	if distance < 0.0:
		return water_level + maxf(-2.2, distance * drop)
	return lerpf(water_level, relief, smoothstep(0.0, width, distance))

static func water_level(biome: String, z: float, run) -> float:
	var lap := lap_at(z)
	if run.biome_for_lap(lap) != biome:
		return 0.0
	return float(WATER_LEVELS[biome]) * terrain_scale(z, lap, biome, run)

## Champ signé du rivage, positif du côté de l'eau. L'échelle en mètres
## permet d'écarter les facettes qui n'approchent pas le contour du bassin.
static func shore_distance(biome: String, x: float, z: float) -> float:
	match biome:
		"mesa": return (1.03 - lake(x, z)) * 9.0
		"desert": return (1.05 - oasis(x, z)) * 8.0
		"beach": return x - tide(z) + 0.9
	return 0.0

static func surface(biome: String, x: float, z: float, normal := Vector3.UP, fleck := 0.5, water := false) -> Color:
	var glaze := 0.27 * sin(x * 0.13 + z * 0.045)
	glaze += 0.18 * cos(x * 0.045 - z * 0.073) + 0.25 * (fleck - 0.5)
	glaze += normal.dot(Vector3(-0.78, 0.0, 0.35))
	match biome:
		"mesa":
			var basin_distance := lake(x, z)
			if water:
				return _water(Color("#377789"), Color("#87bbaf"), basin_distance / 1.03, fleck)
			if basin_distance < 1.24:
				return Color("#d7a981", LAND_PIGMENT)
			glaze += 0.24 * sin(x * 0.22 + z * 0.053)
		"desert":
			var basin_distance := oasis(x, z)
			if water:
				return _water(Color("#387d87"), Color("#99c9a9"), basin_distance / 1.05, fleck)
			if basin_distance < 1.31:
				return Color(Color("#789773").lerp(Color("#b8b982"), maxf(0.0, basin_distance - 1.05) / 0.26), LAND_PIGMENT)
			glaze += 0.24 * wind(x, z)
		"beach":
			var depth := x - tide(z)
			if water:
				return _water(Color("#2f748e"), Color("#a4d6c6"), 1.0 - smoothstep(-0.9, 33, depth), fleck)
			if x < -18.0:
				glaze -= 0.36 * smoothstep(18, 35, -x)
		"bridge":
			var current := 0.22 + 0.16 * sin(x * 0.051 + z * 0.041) + 0.08 * cos(z * 0.088)
			return _water(Color("#2d6783"), Color("#579ead"), current, fleck)
		"village":
			glaze += 0.24 * signf(sin(z * 0.071 + x * 0.02))
		"city":
			return Color("#a9a4a8").lerp(Color("#b8afb0"), fleck * 0.35)
		"snow":
			glaze -= 0.39 * smoothstep(0.06, 0.33, 1.0 - normal.y)
	var palette: Array = PIGMENTS[biome]
	var base: Color = palette[0]
	var accent: Color = palette[1 if glaze < 0.0 else 2]
	glaze *= lerpf(0.38, 1.0, smoothstep(8.5, 23.0, absf(x)))
	var ground := base.lerp(accent, minf(absf(glaze), 0.92))
	if biome == Road.JUNCTION_BIOME:
		var light := junction_light(x, z)
		var local_palette := JUNCTION_MEADOW if light < 0.0 else JUNCTION_BADLANDS
		var local_paint: Color = local_palette[0].lerp(local_palette[1 if glaze < 0.0 else 2], minf(absf(glaze) * 1.25, 1.0))
		ground = ground.lerp(local_paint, absf(light))
	return Color(ground, LAND_PIGMENT)

## Valeur négative du côté de la prairie éclairée, positive côté terres arides.
static func junction_light(offset: float, z: float) -> float:
	var along := z - Road.z_for_lap(lap_at(z))
	var weight := smoothstep(14.0, 69.0, along) * (1.0 - smoothstep(200.0, 292.0, along))
	return signf(offset) * smoothstep(14.0, 37.0, absf(offset)) * weight

static func _water(depth: Color, shallows: Color, shallow: float, fleck: float) -> Color:
	var mix_ := clampf(shallow + (fleck - 0.5) * 0.14, 0.0, 1.0)
	return Color(depth.lerp(shallows, mix_), WATER_PIGMENT)

static func asphalt_color(biome: String) -> Color:
	return ASPHALT.get(biome, Color("#535366"))

static func shoulder_fraction(offset: float, run) -> float:
	return (absf(offset) - run.road_half_width) / (run.drivable_half_width - run.road_half_width)

static func shoulder_color_at(offset: float, z: float, run) -> Color:
	var biome := biome_at(z, run)
	if biome == "city":
		return asphalt_color(biome)
	if biome in SOFT_SHOULDERS:
		var color := surface(biome, base_offset(offset, run), z)
		return asphalt_color(biome).lerp(Color(color, 1.0), smoothstep(0.0, 1.0, shoulder_fraction(offset, run)))
	var verge: float = run.road_half_width + float(SHOULDER.get(biome, 0.68))
	if absf(offset) <= verge:
		return VERGE[biome]
	var offset_at_mid: float = signf(offset) * (verge + run.drivable_half_width) * 0.5
	return Color(surface(biome, base_offset(offset_at_mid, run), floorf(z / 4) * 4 + 2), 1.0)

static func _ground_forward(camera: Camera3D) -> Vector3:
	var ahead := -camera.global_basis.z
	ahead.y = 0.0
	return ahead.normalized()

static func _bend_offset(point: Vector3, camera: Camera3D) -> Vector3:
	var ahead := _ground_forward(camera)
	var depth := ahead.dot(point - camera.global_position)
	return ahead * maxf(0.0, depth - GROUND_BEND_START)

static func ground_bend(point: Vector3, camera: Camera3D) -> float:
	return -GROUND_CURVATURE * _bend_offset(point, camera).length_squared()

static func ground_bend_gradient(point: Vector3, camera: Camera3D) -> Vector3:
	return -2.0 * GROUND_CURVATURE * _bend_offset(point, camera)

static func ground_horizon(camera: Camera3D) -> Vector2:
	# La chaussée est à y = 0 avant la courbure. Son horizon est vu à la tangente.
	var eye_height := maxf(camera.global_position.y, 0.0)
	var depth := sqrt(GROUND_BEND_START * GROUND_BEND_START + eye_height / GROUND_CURVATURE)
	var slope := -2.0 * GROUND_CURVATURE * (depth - GROUND_BEND_START)
	var forward := _ground_forward(camera)
	return Vector2(forward.x, forward.z) * slope
