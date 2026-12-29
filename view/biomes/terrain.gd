extends RefCounted
## Distances longitudinales dans le repère historique +Z. Les matériaux et les
## deux rives sont résolus à la position du sol, y compris devant le bus.

const Road = preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const Salines := preload("res://view/biomes/salines.gd")
const NAMES := {"harbor":"Port des grues", "savanna":"Savane des baobabs", "salines":"Salines roses", "hills":"Collines", "flowers":"Prairies fleuries", "village":"Village", "forest":"Forêt", "mesa":"Mésa",
	"desert":"Désert", "beach":"Plage", "bridge":"Pont", "city":"Grande ville", "snow":"Neige", "canyon":"Canyon", "caldera":"Caldeira", "geode":"Géode"}
## Pigment de base, ombre colorée et glacis clair de chaque paysage.
const PIGMENTS := {
	"harbor": [Color("#ac8e89"), Color("#705978"), Color("#eaa591")],
	"savanna": [Color("#e9ad45"), Color("#b36138"), Color("#ffe177")],
	"salines": [Color("#f8dacd"), Color("#b399c8"), Color("#fff9e6")],
	"hills": [Color("#829856"), Color("#32725f"), Color("#e1b45e")],
	"flowers": [Color("#87af56"), Color("#32795e"), Color("#e6c46c")],
	"village": [Color("#a6a776"), Color("#67816d"), Color("#d9ba84")],
	"forest": [Color("#477550"), Color("#184545"), Color("#b6bf5a")],
	"geode": [Color("#30355b"), Color("#171733"), Color("#575584")],
	"caldera": [Color("#54537b"), Color("#242843"), Color("#a77688")],
	"canyon": [Color("#da8862"), Color("#914860"), Color("#ffc183")],
	"mesa": [Color("#bd7464"), Color("#834963"), Color("#efa979")],
	"desert": [Color("#d6a36f"), Color("#a66770"), Color("#f3cd87")],
	"beach": [Color("#dbb78c"), Color("#aa747a"), Color("#efd3a7")],
	"city": [Color("#9197a1"), Color("#625a73"), Color("#bdb1b5")],
	"snow": [Color("#c6dce1"), Color("#7697b4"), Color("#f5edde")],
}
const VERGE := {"harbor":Color("#b28c87"), "savanna":Color("#de9555"), "salines":Color("#f4d6ce"), "geode":Color("#554a74"), "caldera":Color("#857997"), "hills":Color("#a7aa72"), "flowers":Color("#aabb68"), "village":Color("#cbb89c"),
	"forest":Color("#89936c"), "mesa":Color("#d8a47f"), "canyon":Color("#df9d69"),
	"desert":Color("#e3bf8e"), "beach":Color("#ddbb91"), "bridge":Color("#a7b9b8"), "city":Color("#b9b3b8"), "snow":Color("#dbe7e9")}
const SHOULDER := {"village":6.0, "bridge":4.33, "city":6.90, "snow":1.16}
const SOFT_SHOULDERS := Median.BIOMES
const ASPHALT := {"harbor":Color("#504b61"), "salines":Color("#464355"), "geode":Color("#3c3856"), "caldera":Color("#574e66"), "bridge":Color("#566775"), "city":Color("#4f4e62"), "snow":Color("#576475")}
const GROUND_Y := -0.06
const GROUND_CURVATURE := 0.00095 # Même courbure que course_paint.gdshader.
const GROUND_BEND_START := 24.0
const BEND_MARGIN := 48.0
const LAND_PIGMENT := 0.6
# Profil de la face d’eau dans UV2.x, lu par wind_waker_water.gdshaderinc.
enum Water { COAST, CALDERA, GEODE, BRINE, SALT_SEA, HARBOR, BASIN, CREEK }
const WATER_PIGMENT := 0.25
const SHORE_BIOMES := ["harbor", "salines", "geode", "flowers", "mesa", "desert", "beach", "caldera"]
const WATER_LEVELS := {"harbor": -1.49, "salines": -0.72, "geode": -0.72, "caldera": -2.35, "flowers": -0.46, "mesa": -0.68, "desert": -0.58, "beach": -1.70, "bridge": -4.4}
const TRANSITION := 32.0

## Un tronçon de 72 m ne peut rencontrer qu'une seule borne. Le terrain, les
## accotements et la végétation partagent le même raccord en coordonnées de course.
class Transition:
	var marker: float
	var before: String
	var after: String

	func _init(z: float, first: String, second: String) -> void:
		marker = z
		before = first
		after = second

	func connects(biome: String) -> bool:
		return before == biome or after == biome

	func relief(z: float) -> float:
		return smoothstep(0.0, TRANSITION, absf(z - marker))

	func blend(x: float, z: float) -> float:
		# Décaler la lisière par plaques, sans toucher aux extrémités du raccord.
		var t := smoothstep(-TRANSITION, TRANSITION, z - marker)
		var folds := sin(x * 0.27 + z * 0.19) + 0.6 * cos(x * 0.51 - z * 0.32)
		var strength := 0.20 if connects("snow") else 0.11
		return clampf(t + strength * folds * 4.0 * t * (1.0 - t), 0.0, 1.0)

	func snow_cover(x: float, z: float) -> float:
		if not connects("snow"):
			return 0.0
		if connects("bridge"):
			return 1.0
		var t := blend(x, z)
		return t if after == "snow" else 1.0 - t

	# Le rivage avance différemment des deux côtés du tablier.
	func strand_width(x: float) -> float:
		return 17.0 + 4.8 * sin(0.16 * x + 0.03 * marker) + 1.9 * cos(0.32 * x)

	func beach_end(x: float, z: float) -> float:
		# Laisser l'eau longer la route avant de refermer la baie au large.
		if absf(z - marker) >= TRANSITION:
			return INF
		return absf(z - marker) - lerpf(2.0, strand_width(x), smoothstep(19.0, 43.0, x))

static func transition_at(z: float, run, reach := TRANSITION) -> Transition:
	var lap := lap_at(z)
	var boundary := lap if lap > 1 and z - Road.z_for_lap(lap) <= reach else lap + 1
	var marker := Road.z_for_lap(boundary)
	if absf(z - marker) > reach:
		return null
	var before: String = run.biome_for_lap(boundary - 1)
	var after: String = run.biome_for_lap(boundary)
	return null if before == after else Transition.new(marker, before, after)

static func lap_at(z: float) -> int:
	return 1 + floori(Road.progress_at(z))

static func biome_at(z: float, run) -> String:
	return run.biome_for_lap(lap_at(z))

static func terrain_scale(z: float, lap: int, biome: String, run) -> float:
	if biome == "bridge":
		# Le fond remonte jusqu'à la culée, la mer reste horizontale.
		return 1.0
	var dist := TRANSITION
	var before := z - Road.z_for_lap(lap)
	var after := Road.z_for_lap(lap + 1) - z
	if lap > 1 and before < TRANSITION and run.biome_for_lap(lap - 1) != biome:
		dist = before
	if after < TRANSITION and run.biome_for_lap(lap + 1) != biome:
		dist = after
	return smoothstep(0, TRANSITION, dist)

static func height_at(offset: float, z: float, run) -> float:
	var lap := lap_at(z)
	var biome: String = run.biome_for_lap(lap)
	var h := height(biome, base_offset(offset, run), z, transition_at(z, run))
	return maxf(h, WATER_LEVELS.bridge) if biome == "bridge" else h

static func base_offset(offset: float, run) -> float:
	var extra: float = run.road_half_width - Road.ROAD_HALF_WIDTH
	return signf(offset) * maxf(0.0, absf(offset) - extra)

static func basin(offset: float, z: float, period: float, center_z: float, shore: float, rx: float, rz: float) -> float:
	var cycle := floori((z - center_z) / period + 0.5)
	var dx := (offset - (-shore if posmod(cycle, 2) else shore)) / rx
	var dz := (z - cycle * period - center_z) / rz
	return dx * dx + dz * dz

# L’échancrure du lac suit la corniche. Le rebord extérieur reste en dehors
# des voies, même au droit des quais et des élargissements du péage.
static func caldera_bank(z: float) -> float:
	return 14.5 + 2.4 * cos(z * 0.081) + 1.4 * sin(z * 0.17) + 8.5 * pow(0.5 + 0.5 * sin(z * 0.044), 4)


static func tide(z: float) -> float:
	return 20 + 0.95 * sin(z * 0.065) + 0.75 * cos(z * 0.024)

static func wind(x: float, z: float) -> float:
	return sin(x * 0.139 + z * 0.034 + 1.55 * sin(z * 0.016))

static func lake(x: float, z: float) -> float:
	return basin(x, z, 288, 108, 29, 16, 38)

static func oasis(x: float, z: float) -> float:
	return basin(x, z, 432, 180, 26, 14, 29)

static func stream_z(x: float, z: float) -> float:
	var bend := 4.0 * sin(x * 0.12) + 1.7 * sin(x * 0.23)
	return 324.0 + 720.0 * roundf((z - 324.0) / 720.0) + bend

static func height(biome: String, x: float, z: float, transition: Transition = null) -> float:
	var h := 0.0
	match biome:
		"hills", "flowers", "forest":
			var side := signf(x)
			var ridge := 4.8 + 2.4 * sin(z * 0.030 + side * 1.5) + 1.4 * cos(z * 0.018 + x * 0.040) + 0.9 * sin(z * 0.048 - x * 0.024)
			var crest := 1.0 - absf(sin(z * 0.032 - x * 0.057 + side * 2.4))
			h = smoothstep(8.5, 42, absf(x)) * ridge + smoothstep(23, 72, absf(x)) * crest * crest * 9.0
			if biome == "flowers":
				# Les champs s’étagent sur une pente douce, avant les collines.
				var slope := smoothstep(13.0, 50.0, absf(x)) * (3.4 + 0.9 * sin(z * 0.05 + side))
				h = lerpf(slope, h, smoothstep(41.0, 68.0, absf(x)))
				h = _shore_height(-shore_distance(biome, x, z, null, transition), WATER_LEVELS.flowers, h, 5.0, 0.4)
			elif biome == "forest":
				var slope := 0.55 + 0.45 * sin(z * 0.062 + side * 2.0)
				h += smoothstep(13.0, 38.0, absf(x)) * (2.1 + 6.4 * slope)
		"village":
			# Le parvis et les fondations du clocher restent sur le replat.
			h = smoothstep(40, 69, absf(x)) * (5.6 + 3.0 * sin(z * 0.026 + x * 0.048))
		"harbor":
			var shore := shore_distance(biome, x, z, null, transition)
			h = _shore_height(-shore, WATER_LEVELS.harbor, 0.0, 0.35, 0.70)
		"geode":
			var wall := smoothstep(13.0, 40.0, x) + smoothstep(59.0, 81.0, -x)
			var ledge := wall * (6.2 + 2.4 * cos(z * 0.071) + 1.65 * sin(x * 0.58 - z * 0.13))
			var shore := shore_distance(biome, x, z, null, transition)
			h = _shore_height(-shore, WATER_LEVELS.geode, ledge, 2.7, 0.68)
		"caldera":
			var wall := smoothstep(13.0, 60.0, absf(x)) if x > 0 else 0.22 * smoothstep(79.0, 131.0, -x)
			var ridge := 13.0 + 5.2 * sin(z * 0.022 + x * 0.042) + 2.4 * cos(z * 0.14)
			var shore := shore_distance(biome, x, z, null, transition)
			h = _shore_height(-shore, WATER_LEVELS.caldera, wall * ridge, 5.0, 0.62)
		"salines":
			var shore := shore_distance(biome, x, z, null, transition)
			h = _shore_height(-shore, WATER_LEVELS.salines, 0.0, 0.25, 0.44)
		"savanna":
			var plain := 1.34 + 0.77 * sin(0.038 * z + 0.028 * x) + 0.35 * cos(0.13 * z)
			h = smoothstep(13.0, 61.0, absf(x)) * plain
			h += smoothstep(75.0, 167.0, absf(x)) * (3.4 + 2.2 * sin(z * 0.022))
		"mesa":
			var terrace := smoothstep(10, 28, absf(x)) * (4.4 + 2.7 * sin(x * 0.083 + z * 0.025))
			var rise := terrace + smoothstep(27, 45, absf(x)) * (4.5 + 2.2 * cos(x * 0.032 - z * 0.033))
			h = _shore_height(lake(x, z) - 1.03, WATER_LEVELS[biome], rise, 0.53, 2.8)
		"desert":
			var slope := clampf((absf(x) - 7.4) / 22, 0, 1)
			var dune := slope * slope * (1 + wind(x, z)) * (4.4 + 2.1 * sin(z * 0.018 - x * 0.042))
			var crest := 1.0 - absf(sin(z * 0.043 + x * 0.091 + 0.85 * cos(x * 0.033)))
			dune += smoothstep(18.0, 54.0, absf(x)) * (2.5 + 6.8 * crest * crest)
			h = _shore_height(oasis(x, z) - 1.05, WATER_LEVELS[biome], dune, 0.59, 2.1)
		"beach":
			if x < 0:
				var shelf := clampf((-x - 7) / 23, 0, 1)
				h = shelf * shelf * (7.5 + 3.2 * sin(z * 0.073 + x * 0.127) + 2.3 * cos(z * 0.033))
			else:
				var edge := tide(z) - 0.90
				var distance := maxf(edge - x, -transition.beach_end(x, z)) if transition else edge - x
				h = _shore_height(distance, WATER_LEVELS[biome], 0.0, edge - 7.5, 0.17)
		"bridge":
			# Prolonger la pente sous l'eau pour découper les triangles du bord.
			h = -6.0
			if transition:
				var slope := absf(z - transition.marker) / transition.strand_width(x)
				h = maxf(h, WATER_LEVELS.bridge * pow(slope, 1.4))
		"snow":
			var drift := 3.85 + 1.85 * sin(z * 0.039 + x * 0.067) + 0.66 * cos(z * 0.083)
			var crest := 1.0 - absf(sin(z * 0.036 + x * 0.048))
			h = smoothstep(7, 34, absf(x)) * drift + smoothstep(28, 72, absf(x)) * crest * 9.0
	if h > 0.0:
		h *= clampf((absf(x) - 12) / 4, 0, 1)
	if transition and biome != "bridge":
		h *= transition.relief(z)
	return h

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
static func shore_distance(biome: String, x: float, z: float, shoreline = null, transition: Transition = null) -> float:
	match biome:
		"flowers":
			# Le ruisseau serpente de part et d’autre du remblai de la route.
			var distance := minf(4.2 - absf(z - stream_z(x, z)), absf(x) - 14.5)
			if transition:
				distance = minf(distance, absf(z - transition.marker) - 12.0)
			return distance
		"geode":
			var distance := minf(-x - 12.9 - 0.67 * sin(0.23 * z), x + 61.0 + 2.4 * cos(0.07 * z))
			if transition:
				distance = minf(distance, absf(z - transition.marker) - 12.0)
			return distance
		"caldera":
			var distance := minf(-x - caldera_bank(z), x + 76.0 + 8.0 * sin(z * 0.038))
			if transition:
				distance = minf(distance, absf(z - transition.marker) - 13.0)
			return distance
		"harbor":
			var distance := x - 11.6
			return minf(distance, absf(z - transition.marker) - 12.0) if transition else distance
		"salines":
			var distance := absf(x) - 12.65
			return minf(distance, absf(z - transition.marker) - 12.0) if transition else distance
		"mesa":
			var distance := (1.03 - lake(x, z)) * 9.0
			return maxf(distance, shoreline.shore_distance(x, z)) if shoreline else distance
		"desert":
			if shoreline:
				return shoreline.shore_distance(x, z)
			return (1.05 - oasis(x, z)) * 8.0
		"beach":
			var distance := x - tide(z) + 0.9
			return minf(distance, transition.beach_end(x, z)) if transition else distance
		"bridge":
			return absf(z - transition.marker) - transition.strand_width(x) if transition else INF
	return 0.0

static func ground_color(biome: String, x: float, z: float, transition: Transition,
		normal := Vector3.UP, fleck := 0.5, shoreline = null) -> Color:
	if not transition or absf(z - transition.marker) >= TRANSITION:
		return surface(biome, x, z, normal, fleck, false, shoreline)
	if transition.connects("bridge"):
		var land := transition.after if transition.before == "bridge" else transition.before
		var distance := z - transition.marker if transition.after == "bridge" else transition.marker - z
		var sand := 0.44 * smoothstep(-18.0, transition.strand_width(x), distance)
		return surface(land, x, z, normal, fleck).lerp(surface("beach", x, z, normal, fleck), sand)
	var t := transition.blend(x, z)
	return surface(transition.before, x, z, normal, fleck).lerp(surface(transition.after, x, z, normal, fleck), t)

static func surface(biome: String, x: float, z: float, normal := Vector3.UP, fleck := 0.5, water := false,
		shoreline = null) -> Color:
	var glaze := 0.27 * sin(x * 0.13 + z * 0.045)
	glaze += 0.18 * cos(x * 0.045 - z * 0.073) + 0.25 * (fleck - 0.5)
	glaze += normal.dot(Vector3(-0.78, 0.0, 0.35))
	match biome:
		"flowers":
			if water:
				var depth := shore_distance(biome, x, z)
				return _water(Color("#25849b"), Color("#8fd3b5"), 1.0 - smoothstep(0.0, 4.0, depth), fleck)
			glaze += 0.22 * sin(x * 0.34 - z * 0.08)
		"hills":
			var crop := 0.91 * sin(z * 0.078 - x * 0.087) + 0.39 * cos(x * 0.18)
			var strips := smoothstep(-0.02, 0.06, crop) * smoothstep(9.8, 21.0, absf(x))
			glaze += 0.51 * strips - 0.20
		"forest":
			glaze += 0.49 * cos(0.13 * z - 0.31 * x) - 0.25
		"harbor":
			if water:
				var depth := shore_distance(biome, x, z)
				return _water(Color("#164568"), Color("#36969b"), 1.0 - smoothstep(0.0, 30.0, depth), fleck)
			glaze *= 0.42
		"geode":
			if water:
				var depth := shore_distance(biome, x, z)
				return _water(Color("#243264"), Color("#554e88"), 1.0 - smoothstep(0.0, 8.0, depth), fleck)
			glaze += 0.26 * cos(0.39 * x - z * 0.24)
		"caldera":
			if water:
				var depth := shore_distance(biome, x, z)
				return _water(Color("#155064"), Color("#448388"), 1.0 - smoothstep(0.0, 13.0, depth), fleck)
			glaze += 0.18 * cos(0.97 * x - z * 0.42)
		"salines":
			if water:
				var tint := Salines.color_at(x, z, shoreline)
				return _water(tint, tint.lightened(0.13), fleck, fleck)
		"savanna":
			glaze += 0.16 * sin(0.42 * x + 0.11 * z) + wind(x, z) * 0.18
		"mesa":
			if shoreline:
				var distance: float = shoreline.shore_distance(x, z)
				if water and distance > 0.0:
					return _water(Color("#137b88"), Color("#70cab5"), 1.0 - smoothstep(0.0, 22.0, distance), fleck)
				if not water and distance > -2.5:
					return Color("#dfa77b", LAND_PIGMENT)
			var basin_distance := lake(x, z)
			if water:
				return _water(Color("#377789"), Color("#87bbaf"), basin_distance / 1.03, fleck)
			if basin_distance < 1.24:
				return Color("#d7a981", LAND_PIGMENT)
			glaze += 0.24 * sin(x * 0.22 + z * 0.053)
		"desert":
			var basin_distance := 1.05 - shore_distance(biome, x, z, shoreline) / 8.0 if shoreline else oasis(x, z)
			if water:
				return _water(Color("#387d87"), Color("#99c9a9"), basin_distance / 1.05, fleck)
			if basin_distance < 1.31:
				return Color(Color("#789773").lerp(Color("#b8b982"), maxf(0.0, basin_distance - 1.05) / 0.26), LAND_PIGMENT)
			glaze += 0.24 * wind(x, z) - 0.28 * smoothstep(0.10, 0.42, 1.0 - normal.y)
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
	return Color(base.lerp(accent, minf(absf(glaze), 0.92)), LAND_PIGMENT)

static func _water(depth: Color, shallows: Color, shallow: float, fleck: float) -> Color:
	var mix_ := clampf(shallow + (fleck - 0.5) * 0.14, 0.0, 1.0)
	return Color(depth.lerp(shallows, mix_), WATER_PIGMENT)

static func asphalt_color(biome: String) -> Color:
	return ASPHALT.get(biome, Color("#535366"))

static func shoulder_fraction(offset: float, run, split := 0.0) -> float:
	# Le fondu du shader se mesure en largeurs de voie depuis le bord extérieur.
	return (absf(offset) - run.road_half_width - Median.WIDENING * split) / Road.LANE_WIDTH

static func shoulder_color_at(offset: float, z: float, run) -> Color:
	var biome := biome_at(z, run)
	if biome == "city":
		return asphalt_color(biome)
	if biome in SOFT_SHOULDERS:
		# Les projections reprennent la couleur moyenne de la lisière sans son grain par pixel.
		var split := Median.factor(run, z)
		if absf(offset) < Median.INNER_EDGE * split:
			return VERGE[biome]
		var fraction := shoulder_fraction(offset, run, split)
		var x := base_offset(offset, run)
		var transition := transition_at(z, run)
		var ground := Color(ground_color(biome, x, z, transition), 1.0)
		var snow := transition.snow_cover(x, z) if transition else float(biome == "snow")
		var tint := Color(0.66, 0.53, 0.39).lerp(Color(0.65, 0.73, 0.78), snow)
		var soil := tint.lerp(ground, 0.45).darkened(0.10)
		var verge_color := soil.lerp(ground, smoothstep(0.10, 0.25, fraction))
		return asphalt_color(biome).lerp(verge_color, smoothstep(0.025, 0.07, fraction))
	var verge: float = run.road_half_width + float(SHOULDER.get(biome, 0.68))
	if absf(offset) <= verge:
		return VERGE[biome]
	var offset_at_mid: float = signf(offset) * (verge + run.drivable_half_width) * 0.5
	return Color(surface(biome, base_offset(offset_at_mid, run), floorf(z / 4) * 4 + 2), 1.0)

## Le shader abaisse le décor, sans l’élargir. Éviter d’étendre chaque
## tronçon de 48 m vers la caméra et dans les deux cascades d’ombres.
static func bent_bounds(bounds: AABB) -> AABB:
	bounds.position.y -= BEND_MARGIN
	bounds.size.y += BEND_MARGIN
	return bounds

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

## Les modèles rigides suivent le plan tangent au sol à leur point d’appui.
static func bend_rigid(node: Node3D, camera: Camera3D) -> void:
	var point := node.global_position
	var gradient := ground_bend_gradient(point, camera)
	if gradient.is_zero_approx():
		return
	var normal := (Vector3.UP - gradient).normalized()
	node.global_basis = Basis(Quaternion(Vector3.UP, normal)) * node.global_basis
	node.global_position.y += ground_bend(point, camera)

static func ground_horizon(camera: Camera3D) -> Vector2:
	# La chaussée est à y = 0 avant la courbure. Son horizon est vu à la tangente.
	var eye_height := maxf(camera.global_position.y, 0.0)
	var depth := sqrt(GROUND_BEND_START * GROUND_BEND_START + eye_height / GROUND_CURVATURE)
	var slope := -2.0 * GROUND_CURVATURE * (depth - GROUND_BEND_START)
	var forward := _ground_forward(camera)
	return Vector2(forward.x, forward.z) * slope
