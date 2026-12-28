extends RefCounted
## Couleurs et directions de la lumière pour un instant de course. Aucune
## écriture dans la scène ici, les reflets et l’éclairage lisent le même calcul.

const Run := preload("res://arcade/run.gd")
const Biome := preload("res://view/biomes/biome_atmosphere.gd")
const SUN_BASE_HEIGHT := 18.0
const SUN_ARC_HEIGHT := 25.0
const SUN_HORIZON_ANGLE := acos(-SUN_BASE_HEIGHT / SUN_ARC_HEIGHT)
const SUN_HORIZON_EASING_ANGLE := 0.55
const FULL_NIGHT_START_PHASE := 3.20
const FULL_NIGHT_END_PHASE := 3.66
const KEY_TIMES := [0.0, 1.30, 2.40, 2.82, 3.0, FULL_NIGHT_START_PHASE, FULL_NIGHT_END_PHASE, 3.83]
# Horizon, zénith, teinte ambiante et du voile, lumière directe et intensité nocturne.
const PALETTES := [
	[Color("#f5b38a"), Color("#2c8ca4"), Color("#b6b8dc"), Color("#ffd29c"), 0.0],
	[Color("#ade2d6"), Color("#148cae"), Color("#c3d5ed"), Color("#fff2d6"), 0.0],
	[Color("#f8c392"), Color("#537fa3"), Color("#c2b9dc"), Color("#ffc18e"), 0.0],
	[Color("#fd946e"), Color("#74518c"), Color("#b79bc7"), Color("#ffad7d"), 0.08],
	[Color("#b47ea5"), Color("#3d406e"), Color("#9ba4cb"), Color("#dea8bc"), 0.56],
	[Color("#3b4e6d"), Color("#121934"), Color("#55638d"), Color("#9baee8"), 1.0],
	[Color("#4d577c"), Color("#1b2647"), Color("#626f98"), Color("#a6b5e3"), 1.0],
	[Color("#c99caf"), Color("#495e89"), Color("#aca9cc"), Color("#f3bcae"), 0.52],
]

var horizon: Color
var zenith: Color
var ambient: Color
var direct: Color
var twilight_color: Color
var overcast: Color
var snow_cloud: Color
var night: float
var sun_height: float
var daylight: float
var clear_sky: float
var clear_day: float
var clear_light: float
var twilight: float
var golden: float
var last_sun: float
var setting_sun: float
var night_depth: float
var sunbreak: float
var moonbreak: float
var cloud_light: float
var cloud_cover: float
var clarity: float
var warm_air: float
var sky_exposure: float
var snow: float
var rain_city: float
var copper: float
var predawn: float
var winter: float
var sun_direction: Vector3
var moon_direction: Vector3
var cloud_direction: Vector3
var light_basis: Basis
var _sun_azimuth: float
var _moon_height: float
var _moon_azimuth: float
var _natural_night: float
var _phase: float
var _clear_night: bool
var _alien_shadow: float


func track(phase: float, clear_night: bool, alien_shadow: float, aurora: float) -> void:
	_phase = phase
	_clear_night = clear_night
	_alien_shadow = alien_shadow
	_palette(aurora)
	_orbit(aurora)


func _palette(aurora: float) -> void:
	var i := KEY_TIMES.bsearch(_phase, false) - 1
	var j := (i + 1) % PALETTES.size()
	var a: Array = PALETTES[i]
	var b: Array = PALETTES[j]
	var t := smoothstep(KEY_TIMES[i], Run.LIGHT_PHASES if j == 0 else KEY_TIMES[j], _phase)
	_natural_night = lerpf(lerpf(a[4], b[4], t), 1.0, aurora)
	night = lerpf(_natural_night, 1.0, 0.78 * _alien_shadow)
	horizon = a[0].lerp(b[0], t)
	zenith = a[1].lerp(b[1], t)
	ambient = a[2].lerp(b[2], t).lerp(Color("#99a2bc"), _alien_shadow)
	ambient = ambient.lerp(Color("#839dff"), aurora)
	direct = a[3].lerp(b[3], t).lerp(Color("#a0aff0"), _alien_shadow)
	overcast = Color("#8396a8").lerp(Color("#485873"), night)
	snow_cloud = Color("#a5bacd").lerp(Color("#7286a4"), night)


func _orbit(aurora: float) -> void:
	var orbit := TAU * _phase / Run.LIGHT_PHASES
	var sun_orbit := _ease_sun_orbit(orbit)
	var sun_arc := cos(sun_orbit - TAU * Run.LIGHT_NOON_PHASE / Run.LIGHT_PHASES)
	# Rehausse l’arc jusqu’à 90° à midi tout en gardant les hauteurs à l’aube et au crépuscule.
	sun_height = SUN_BASE_HEIGHT + SUN_ARC_HEIGHT * sun_arc + 47.0 * pow(maxf(0.0, sun_arc), 4.0)
	# Prolonge la descente sous le niveau du sol pour franchir aussi l’horizon courbe vu en hauteur.
	var below_ground := maxf(0.0, -sun_height)
	sun_height -= 0.085 * below_ground * below_ground * below_ground
	_sun_azimuth = 16.0 + 38.0 * cos(sun_orbit - TAU * 0.16 / Run.LIGHT_PHASES)
	var lunar_orbit := orbit - TAU * 3.40 / Run.LIGHT_PHASES
	_moon_height = 19.0 if _clear_night else 14.0 + 15.0 * cos(lunar_orbit)
	_moon_azimuth = -15.0 if _clear_night else -14.0 + 25.0 * sin(lunar_orbit)
	_moon_height = lerpf(_moon_height, 15.5, aurora)
	_moon_azimuth = lerpf(_moon_azimuth, 61.0, aurora)
	sun_direction = _direction(sun_height, _sun_azimuth)
	moon_direction = _direction(_moon_height, _moon_azimuth)


func mix(biome: Biome, showroom: bool, storm: float, snowstorm: float, sandstorm: float, cover: float) -> void:
	var aurora := biome.aurora
	var crossing := biome.crossing
	daylight = (1.0 - night) * (1.0 - _alien_shadow)
	clear_sky = (1.0 - smoothstep(0.16, 0.72, storm)) * (1.0 - snowstorm) * (1.0 - sandstorm)
	clear_light = clear_sky * (1.0 - _alien_shadow)
	cloud_cover = cover
	# Du ciel chargé (−1) au ciel dégagé (+1). Les scènes à lumière imposée
	# retrouvent leur propre contraste pendant le fondu.
	clarity = 0.0 if showroom or _clear_night else (1.0 - 2.0 * cover) * clear_light * (1.0 - aurora) * (1.0 - crossing)
	var low_sun := smoothstep(-0.055, 0.045, sun_direction.y) * (1.0 - smoothstep(0.13, 0.44, sun_direction.y))
	twilight = 0.0 if _clear_night else low_sun * clear_light * lerpf(1.0, 0.72, night) * (1.0 - aurora)
	# L'heure dorée commence avant que le disque touche l'horizon, aussi bien le matin que le soir.
	golden = clear_light * daylight * smoothstep(0.0, 0.09, sun_direction.y) * (1.0 - smoothstep(0.27, 0.61, sun_direction.y))
	var sunset := 0.0 if showroom or _clear_night else clear_light * smoothstep(2.61, 2.72, _phase) * (1.0 - aurora)
	last_sun = sunset * (1.0 - smoothstep(2.81, 2.92, _phase))
	# Garder le disque lumineux pendant qu’il passe derrière la géométrie, même si la nuit commence.
	setting_sun = sunset * (1.0 - smoothstep(3.13, 3.24, _phase))
	night_depth = smoothstep(0.60, 1.0, _natural_night) * (1.0 - _alien_shadow) * (1.0 - setting_sun)
	# Adoucir la baisse de lumière dans l'arène de l'Araignée et par mauvais temps.
	night_depth *= 0.60 if _clear_night else lerpf(1.0, 0.65, maxf(storm, snowstorm))
	night_depth *= 1.0 - 0.38 * aurora
	snow = biome.snow * (1.0 - snowstorm)
	rain_city = biome.city * storm
	copper = biome.mesa * storm * daylight
	predawn = smoothstep(3.54, 3.78, _phase) * (1.0 - smoothstep(3.81, 4.0, _phase))
	predawn *= clear_light * (1.0 - aurora) * (1.0 - crossing)
	var first_light := 1.0 - smoothstep(0.06, 0.57, _phase) + smoothstep(3.82, 4.0, _phase)
	winter = snow * maxf(aurora, clear_light * first_light)
	clear_day = daylight * clear_sky
	# Au couchant, les masses nuageuses s’assombrissent autour de la percée
	# orange. Le disque et ses rayons gardent leur éclat.
	var sunset_clouds := maxf(0.0, -clarity) * setting_sun
	sky_exposure = lerpf(1.0, 0.60, night_depth)
	sky_exposure *= 1.0 - 0.64 * sunset_clouds
	var dawn := 1.0 - smoothstep(1.0, 2.40, _phase) + smoothstep(FULL_NIGHT_START_PHASE, FULL_NIGHT_END_PHASE, _phase)
	twilight_color = Color("#ff9d59").lerp(Color("#ffd998"), dawn).lerp(biome.sun_color, 0.16)
	twilight_color = twilight_color.lerp(Color("#ff763d"), sunset_clouds)
	warm_air = maxf(twilight, 0.72 * golden)
	sunbreak = daylight * smoothstep(0.06, 0.22, sun_direction.y) * clear_sky
	moonbreak = 0.0 if _clear_night else _natural_night * (1.0 - _alien_shadow) * clear_sky
	cloud_light = (sunbreak + 0.88 * moonbreak) * (1.0 - aurora)
	ambient = ambient.lerp(Color("#4957a3"), maxf(0.0, clarity) * moonbreak)
	_tint_sky(biome)
	_shadow_directions()


func _tint_sky(biome: Biome) -> void:
	var crossing := biome.crossing
	var aurora := biome.aurora
	var evening := smoothstep(2.40, 2.82, _phase) * (1.0 - smoothstep(3.66, Run.LIGHT_PHASES, _phase))
	var horizon_weight := lerpf(0.83, 0.47, evening)
	horizon = horizon.lerp(biome.horizon, horizon_weight * daylight).lerp(Color("#293653"), _alien_shadow)
	zenith = zenith.lerp(biome.zenith, 0.79 * daylight).lerp(Color("#0b142e"), _alien_shadow)
	horizon = horizon.lerp(Color("#344cb1"), aurora)
	zenith = zenith.lerp(Color("#081253"), aurora)
	horizon = horizon.lerp(Color("#ed8297"), predawn).lerp(Color("#58c3c0"), crossing)
	horizon = horizon.lerp(Color("#ffbc96"), winter)
	zenith = zenith.lerp(Color("#243367"), predawn).lerp(Color("#082c46"), crossing)


func _shadow_directions() -> void:
	var light_height := lerpf(maxf(10.0, sun_height), maxf(10.0, _moon_height), night)
	var light_azimuth := lerpf(_sun_azimuth, _moon_azimuth, night)
	cloud_direction = _direction(light_height, light_azimuth)
	# Éclaire le relief de biais sans accélérer le déplacement des ombres de nuages.
	var grazing_height := lerpf(light_height, maxf(3.5, sun_height), twilight)
	# Un angle légèrement relevé garde des ombres longues et assez de lumière sur la chaussée.
	grazing_height = lerpf(grazing_height, maxf(6.0, sun_height), last_sun)
	var grazing_azimuth := lerpf(light_azimuth, _sun_azimuth, maxf(twilight, last_sun))
	var direction := _direction(grazing_height, grazing_azimuth)
	# L’azimut garde un axe horizontal stable même quand la lumière est verticale.
	var right := _direction(0.0, grazing_azimuth - 90.0)
	light_basis = Basis(right, direction.cross(right), direction)


static func _ease_sun_orbit(orbit: float) -> float:
	var from_noon := wrapf(orbit - TAU * Run.LIGHT_NOON_PHASE / Run.LIGHT_PHASES, -PI, PI)
	var from_horizon := absf(from_noon) - SUN_HORIZON_ANGLE
	# Divise la vitesse par deux au passage de l’horizon.
	var easing := 1.0 - smoothstep(0.0, SUN_HORIZON_EASING_ANGLE, absf(from_horizon))
	if from_noon > 0.0 and from_horizon < 0.0:
		# Répartit le ralentissement sur l’après-midi avec un raccord progressif
		# au zénith et à l’horizon.
		var afternoon := from_noon / SUN_HORIZON_ANGLE
		easing = afternoon * afternoon * afternoon * (4.0 - 3.0 * afternoon)
	return orbit - 0.5 * signf(from_noon) * from_horizon * easing

static func _direction(elevation: float, azimuth: float) -> Vector3:
	var e := deg_to_rad(elevation)
	var a := deg_to_rad(azimuth)
	return Vector3(cos(e) * sin(a), sin(e), -cos(e) * cos(a))
