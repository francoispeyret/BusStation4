extends RefCounted
## Distances longitudinales dans le repère historique +Z. Les matériaux et les
## deux rives sont résolus à la position du sol, y compris devant le bus.

const Road = preload("res://arcade/road.gd")
const NAMES := {"hills":"Collines", "village":"Village", "forest":"Forêt", "mesa":"Mésa",
	"desert":"Désert", "beach":"Plage", "bridge":"Pont", "city":"Grande ville", "snow":"Neige"}
const GRASS := {"hills":Color("#afba6d"), "village":Color("#a6b577"), "forest":Color("#637b55"), "mesa":Color("#c98e68"),
	"desert":Color("#e7c78d"), "beach":Color("#e6d19e"), "bridge":Color("#579ca9"), "city":Color("#9a9fa0"), "snow":Color("#e0edec")}
const VERGE := {"hills":Color("#a4af62"), "village":Color("#d4c4ab"), "forest":Color("#7b8c61"), "mesa":Color("#daaa79"),
	"desert":Color("#ead09e"), "beach":Color("#e6c895"), "bridge":Color("#aab7ad"), "city":Color("#c5c4b9"), "snow":Color("#f1f1e7")}
const SHOULDER := {"village":6.0, "bridge":4.33, "city":6.90, "snow":1.16}
const ASPHALT := {"bridge":Color("#66737a"), "city":Color("#50545e"), "snow":Color("#66737c")}
const SKYLINE := ["hills", "village", "forest", "snow"]
const GROUND_CURVATURE := 0.00095 # Même courbure que course_paint.gdshader.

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
			var ridge := 4.4 + 1.7 * sin(z * 0.030 + side * 1.5) + 1.1 * cos(z * 0.018 + x * 0.040) + 0.8 * sin(z * 0.048 - x * 0.024)
			h = smoothstep(8.5, 40.5, absf(x)) * ridge
		"mesa":
			var slope := clampf((absf(x) - 7) / 26, 0, 1)
			var rise := slope * slope * (3.8 + 2.4 * sin(x * 0.083 + z * 0.025))
			h = lerpf(-0.70, rise, clampf((lake(x, z) - 0.93) * 2.8, 0, 1))
		"desert":
			var slope := clampf((absf(x) - 7.4) / 22, 0, 1)
			var dune := slope * slope * (1 + wind(x, z)) * (3.5 + 1.6 * sin(z * 0.018 - x * 0.042))
			h = lerpf(-0.6, dune, clampf((oasis(x, z) - 0.92) * 2.2, 0, 1))
		"beach":
			if x < 0:
				var shelf := clampf((-x - 7) / 23, 0, 1)
				h = shelf * shelf * (6.5 + 2.8 * sin(z * 0.073 + x * 0.127) + 1.95 * cos(z * 0.033))
			else:
				h = -1.8 * clampf((x - 7.5) / (tide(z) - 8.4), 0, 1)
		"bridge":
			h = -4.4
		"snow":
			h = smoothstep(7, 30, absf(x)) * (2.85 + 1.45 * sin(z * 0.039 + x * 0.067) + 0.46 * cos(z * 0.083))
	return h * clampf((absf(x) - 12) / 4, 0, 1) if h > 0 else h

static func surface(biome: String, x: float, z: float) -> Color:
	match biome:
		"mesa":
			var water := lake(x, z)
			if water < 0.68: return Color("#51a9a5")
			if water < 1.02: return Color("#77c6b5")
			if water < 1.28: return Color("#dfb987")
			if sin(x * 0.15 + z * 0.046) > 0.65: return Color("#d49a70")
		"desert":
			var water := oasis(x, z)
			if water < 0.70: return Color("#50aaa3")
			if water < 1.05: return Color("#83c8b7")
			if water < 1.31: return Color("#a7b575")
			if wind(x, z) > 0.62: return Color("#f1d79d")
		"beach":
			if x < -18: return Color("#a49a84") if sin(x * 0.16 + z * 0.12) > 0.35 else Color("#ad947d")
			var depth := x - tide(z)
			if depth >= 22: return Color("#559aa7")
			if depth >= 8: return Color("#65b6b4")
			if depth >= 1.15: return Color("#8bcfc1")
			if depth >= -0.9: return Color("#d0e2ca")
		"bridge":
			if sin(x * 0.125 + z * 0.037) + sin(x * 0.034 - z * 0.071) > 0.96: return Color("#68aab3")
	return GRASS[biome]

static func shoulder_color_at(offset: float, z: float, run) -> Color:
	var biome := biome_at(z, run)
	var verge: float = run.road_half_width + float(SHOULDER.get(biome, 0.68))
	if absf(offset) <= verge:
		return VERGE[biome]
	return surface(biome, base_offset(signf(offset) * (verge + run.drivable_half_width) * 0.5, run),
		floorf(z / 4) * 4 + 2)

static func skyline_scale(z: float, run) -> float:
	var lap := lap_at(z)
	var active: bool = run.biome_for_lap(lap) in SKYLINE
	var near_start := lap > 1 and z - Road.z_for_lap(lap) < 75
	var boundary := Road.z_for_lap(lap if near_start else lap + 1)
	var dist := absf(z - boundary)
	if dist >= 75 or active == (run.biome_for_lap(lap - 1 if near_start else lap + 1) in SKYLINE):
		return float(active)
	var blend := 0.5 + 0.5 * smoothstep(0, 75, dist)
	return blend if active else 1.0 - blend

static func _bend_offset(point: Vector3, camera: Camera3D) -> Vector3:
	var ahead := -camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var depth := ahead.dot(point - camera.global_position)
	return ahead * maxf(0.0, depth - 24.0)

static func ground_bend(point: Vector3, camera: Camera3D) -> float:
	return -GROUND_CURVATURE * _bend_offset(point, camera).length_squared()

static func ground_bend_gradient(point: Vector3, camera: Camera3D) -> Vector3:
	return -2.0 * GROUND_CURVATURE * _bend_offset(point, camera)
