extends RefCounted
## Interpole le ciel et le voile des deux paysages voisins à la position
## physique du bus. Le changement de météo suit l’horloge indépendamment.

const Run := preload("res://arcade/run.gd")
const BIOME_BLEND := 0.06 # Fraction de tour de chaque côté d’une borne.

# L'alpha de la teinte indique l'opacité maximale du voile lointain.
enum Atmosphere { HORIZON, ZENITH, CLOUD_SHADOW, CLOUD_LIGHT, TINT, CLOUD_COVER, SUN_GAIN, SUN_COLOR, HAZE_RANGE, SCATTER, DEPTH }
const ATMOSPHERES: Dictionary[String, Array] = {
	"hills": [Color("#89d7d1"), Color("#168ca4"), Color("#17587d"), Color("#9ad9d3"),
		Color(0.83, 0.92, 1.00, 0.09), 0.62, 0.60, Color("#fff0c9"), 1.14, 0.65, 0.48],
	"flowers": [Color("#ffe3c3"), Color("#318fc8"), Color("#647cbb"), Color("#fff1d2"),
		Color(0.94, 0.88, 1.00, 0.08), 0.42, 0.59, Color("#ffeac4"), 1.12, 0.61, 0.45],
	"village": [Color("#f4ac9f"), Color("#9f547f"), Color("#684277"), Color("#ffcec0"),
		Color(0.96, 0.79, 0.86, 0.07), 0.48, 0.60, Color("#ffe1b3"), 1.03, 0.54, 1.00],
	"forest": [Color("#78c7b3"), Color("#126879"), Color("#1b5068"), Color("#8cccb4"),
		Color(0.63, 0.85, 0.84, 0.14), 0.75, 0.65, Color("#ffebb0"), 0.80, 1.00, 1.00],
	"salines": [Color("#ffe0d6"), Color("#3084d7"), Color("#7d77c1"), Color("#ffefdc"),
		Color(0.95, 0.84, 0.96, 0.09), 0.54, 0.56, Color("#ffefd6"), 1.22, 0.54, 0.45],
	"harbor": [Color("#ffb492"), Color("#524782"), Color("#964e72"), Color("#ffe4ac"),
		Color(0.93, 0.71, 0.83, 0.10), 0.53, 0.68, Color("#ffcf83"), 1.12, 0.64, 0.47],
	"savanna": [Color("#ffddac"), Color("#1473be"), Color("#785c8e"), Color("#ffe9c9"),
		Color(0.99, 0.77, 0.76, 0.10), 0.35, 0.67, Color("#ffd299"), 1.21, 0.66, 0.45],
	"geode": [Color("#354877"), Color("#211b49"), Color("#42316e"), Color("#90aacc"),
		Color(0.31, 0.44, 0.78, 0.15), 0.40, 0.35, Color("#a6cafe"), 1.00, 0.0, 0.86],
	"caldera": [Color("#f5a090"), Color("#39479b"), Color("#564886"), Color("#ffcfb3"),
		Color(0.77, 0.69, 0.96, 0.13), 0.42, 0.56, Color("#ffcb96"), 1.17, 0.64, 0.46],
	"canyon": [Color("#ffcfa0"), Color("#30539b"), Color("#554184"), Color("#ffe4bb"),
		Color(0.88, 0.69, 0.90, 0.12), 0.34, 0.62, Color("#ffd299"), 1.08, 0.74, 0.45],
	"mesa": [Color("#ffaf83"), Color("#574672"), Color("#583768"), Color("#f8a78d"),
		Color(0.93, 0.69, 0.82, 0.11), 0.66, 0.60, Color("#ffc28b"), 1.16, 0.80, 0.46],
	"desert": [Color("#ffc89a"), Color("#93637e"), Color("#8a566c"), Color("#ffd5a1"),
		Color(1.00, 0.82, 0.76, 0.09), 0.26, 0.48, Color("#ffdfa1"), 1.32, 0.56, 0.32],
	"beach": [Color("#b2e3cc"), Color("#158da6"), Color("#247492"), Color("#e0edd1"),
		Color(0.66, 0.90, 0.93, 0.10), 0.36, 0.54, Color("#fff2d6"), 0.93, 0.72, 0.40],
	"bridge": [Color("#91c6d6"), Color("#286a95"), Color("#2d527d"), Color("#b3dce0"),
		Color(0.66, 0.80, 1.00, 0.10), 0.57, 0.55, Color("#f3eddb"), 0.85, 0.85, 0.38],
	"city": [Color("#d2a4c1"), Color("#524b87"), Color("#413963"), Color("#cfa8c9"),
		Color(0.83, 0.73, 1.00, 0.08), 0.48, 0.54, Color("#ffe5c7"), 0.92, 0.47, 0.76],
	"snow": [Color("#b8e3dc"), Color("#126f9b"), Color("#305986"), Color("#cee9e4"),
		Color(0.71, 0.86, 1.00, 0.12), 0.73, 0.34, Color("#fff8e6"), 1.19, 0.64, 0.44],
}

var horizon: Color
var zenith: Color
var cloud_shadow: Color
var cloud_light: Color
var sun_color: Color
var haze: Color
var cloud_cover: float
var sun_gain: float
var haze_range: float
var scatter: float
var depth: float
var geode: float
var fields: float
var forest: float
var mesa: float
var desert: float
var village: float
var aurora: float
var crossing: float
var beach: float
var bridge: float
var snow: float
var city: float


func sample(run: Run, showroom: bool) -> void:
	var progress := Run.Road.progress_at(run.course_z())
	var marker := 1 + floori(progress)
	var distance_in_section := fmod(progress, 1.0)
	var from_biome := run.biome_for_lap(marker)
	var to_biome := from_biome
	var current := ATMOSPHERES[from_biome]
	var previous := current
	var following := current
	var transition := 0.0
	if marker > 1 and distance_in_section < BIOME_BLEND:
		from_biome = run.biome_for_lap(marker - 1)
		previous = ATMOSPHERES[from_biome]
		transition = smoothstep(-BIOME_BLEND, BIOME_BLEND, distance_in_section)
	elif distance_in_section > 1.0 - BIOME_BLEND:
		to_biome = run.biome_for_lap(marker + 1)
		following = ATMOSPHERES[to_biome]
		transition = smoothstep(-BIOME_BLEND, BIOME_BLEND, distance_in_section - 1.0)
	horizon = previous[Atmosphere.HORIZON].lerp(following[Atmosphere.HORIZON], transition)
	zenith = previous[Atmosphere.ZENITH].lerp(following[Atmosphere.ZENITH], transition)
	cloud_shadow = previous[Atmosphere.CLOUD_SHADOW].lerp(following[Atmosphere.CLOUD_SHADOW], transition)
	cloud_light = previous[Atmosphere.CLOUD_LIGHT].lerp(following[Atmosphere.CLOUD_LIGHT], transition)
	cloud_cover = lerpf(previous[Atmosphere.CLOUD_COVER], following[Atmosphere.CLOUD_COVER], transition)
	sun_gain = lerpf(previous[Atmosphere.SUN_GAIN], following[Atmosphere.SUN_GAIN], transition)
	sun_color = previous[Atmosphere.SUN_COLOR].lerp(following[Atmosphere.SUN_COLOR], transition)
	haze_range = lerpf(previous[Atmosphere.HAZE_RANGE], following[Atmosphere.HAZE_RANGE], transition)
	scatter = lerpf(previous[Atmosphere.SCATTER], following[Atmosphere.SCATTER], transition)
	haze = previous[Atmosphere.TINT].lerp(following[Atmosphere.TINT], transition)
	depth = lerpf(previous[Atmosphere.DEPTH], following[Atmosphere.DEPTH], transition)
	# Les familles de lumière suivent le même fondu que le ciel des deux tronçons.
	var land := _land_weights(from_biome).lerp(_land_weights(to_biome), transition)
	var coast := _coast_weights(from_biome).lerp(_coast_weights(to_biome), transition)
	forest = land.x
	mesa = land.y
	desert = land.z
	village = land.w
	beach = coast.x
	bridge = coast.y
	snow = coast.z
	city = coast.w
	# Éteindre progressivement le ciel à l’entrée. Entre deux Géodes il
	# n’y a aucun retour à la lumière du jour au passage de la borne.
	geode = lerpf(float(from_biome == "geode"), float(to_biome == "geode"), transition)
	fields = lerpf(float(from_biome in ["hills", "flowers"]), float(to_biome in ["hills", "flowers"]), transition)

	# La lumière polaire et celle de la Baleine ne font pas avancer l’horloge.
	aurora = 0.0
	crossing = 0.0
	if not showroom:
		var ahead := Run.Giants.center_metres(marker) - progress * Run.Road.LAP_METRES
		match run.giant_for_lap(marker).get("id"):
			"rabbit":
				aurora = (1.0 - smoothstep(225.0, 425.0, ahead)) * smoothstep(-290.0, -80.0, ahead)
			"whale":
				crossing = (1.0 - smoothstep(150.0, 400.0, ahead)) * smoothstep(-210.0, -30.0, ahead)


static func _land_weights(biome: String) -> Vector4:
	return Vector4(float(biome == "forest"), float(biome in ["mesa", "canyon"]), float(biome == "desert"), float(biome == "village"))

static func _coast_weights(biome: String) -> Vector4:
	return Vector4(float(biome == "beach"), float(biome == "bridge"), float(biome == "snow"), float(biome == "city"))
