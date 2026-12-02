extends WorldEnvironment
## Le soleil et la météo suivent le parcours. Les nuages et les éclairs suivent l'horloge de course.
const Run := preload("res://arcade/run.gd")
const CYCLE_LAPS := 4
const STRIKE_INTERVAL := 7.0
const BIOME_BLEND := 0.06 # Fraction de tour de chaque côté d’une borne.
const CLEAR_NIGHT_PHASE := 3.36
const SNOWSTORM_HAZE := Vector2(26.0, 52.0)

# RVB : teinte de la lumière locale. Alpha : opacité maximale du voile lointain.
const ATMOSPHERES: Dictionary[String, Color] = {
	"hills":   Color(0.81, 0.89, 0.71, 0.08),
	"village": Color(0.99, 0.84, 0.69, 0.07),
	"forest":  Color(0.59, 0.82, 0.69, 0.14),
	"mesa":    Color(0.98, 0.70, 0.56, 0.11),
	"desert":  Color(1.00, 0.84, 0.59, 0.09),
	"beach":   Color(0.65, 0.90, 0.87, 0.10),
	"bridge":  Color(0.68, 0.82, 0.92, 0.08),
	"city":    Color(0.79, 0.76, 0.89, 0.06),
	"snow":    Color(0.75, 0.88, 1.00, 0.12),
}

const KEY_TIMES := [0.0, 1.10, 1.88, 2.32, 2.68, 3.16, 3.58, 3.82]
# Horizon, zénith, lumière ambiante, lumière directe et intensité nocturne.
const PALETTES := [
	[Color("#ffd09e"), Color("#80a9d0"), Color("#ffebd5"), Color("#ffddac"), 0.0],
	[Color("#d8eff8"), Color("#458fd0"), Color("#f3f8ff"), Color("#fff6e6"), 0.0],
	[Color("#ffe0aa"), Color("#7696c1"), Color("#ffead3"), Color("#ffd198"), 0.0],
	[Color("#ff9c75"), Color("#736696"), Color("#e5bdc0"), Color("#ffad87"), 0.08],
	[Color("#aa86a5"), Color("#394874"), Color("#abb1cf"), Color("#d1badb"), 0.56],
	[Color("#384967"), Color("#101a38"), Color("#566689"), Color("#9aafda"), 1.0],
	[Color("#4b5679"), Color("#1b274a"), Color("#657794"), Color("#a2b7da"), 1.0],
	[Color("#c49aa8"), Color("#52628d"), Color("#b6b9d0"), Color("#ebc2bc"), 0.52],
]
var sun := DirectionalLight3D.new()
var sky_paint := ShaderMaterial.new()
var night := 0.0
var storm := 0.0
var snowstorm := 0.0

var _clear_haze: Vector2
var _rng := RandomNumberGenerator.new()
var _course_seed := -1
var _cycle := -1
var _stormy := false
var _storm_start := 0.0
var _storm_end := 0.0
var _strike_seed := 0
var _strike_slot := -1
var _strike_time := 0.0
var _bolt_azimuth := 0.0

func _ready() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky_paint.shader = preload("res://view/arcade_sky.gdshader")
	sky_paint.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	environment.sky.sky_material = sky_paint
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.0
	# Les matériaux standard approchent l’exponentielle du paysage avec la courbe native.
	_clear_haze = ProjectSettings.get_setting("shader_globals/landscape_haze_distances").value
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_depth_curve = 0.34
	sun.directional_shadow_max_distance = 115
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.24
	sun.light_specular = 0.0
	add_child(sun)

func sample(run: Run, reduced_motion := false, showroom := false) -> void:
	var phase := posmod(run.lap - 1, CYCLE_LAPS) + clampf(run.lap_progress, 0.0, 1.0)
	var clear_night := run.is_clear_night()
	var cycle := floori(float(run.lap - 1) / CYCLE_LAPS)
	if _course_seed != run.course_seed or _cycle != cycle:
		_choose_storm(run.course_seed, cycle)
	storm = 0.0
	if _stormy and not clear_night:
		storm = smoothstep(_storm_start, _storm_start + 0.30, phase) * (1.0 - smoothstep(_storm_end - 0.38, _storm_end, phase))
	var alien_shadow := _alien_shadow(run)
	snowstorm = 0.0 if showroom else _snowstorm_intensity(run)
	storm *= (1.0 - alien_shadow) * (1.0 - snowstorm)
	var flash := _sample_lightning(run.time, reduced_motion)
	sky_paint.set_shader_parameter("storm", storm)
	sky_paint.set_shader_parameter("snowstorm", snowstorm)
	sky_paint.set_shader_parameter("cloud_time", 0.0 if reduced_motion else run.time)
	sky_paint.set_shader_parameter("show_clouds", not clear_night)

	if clear_night:
		phase = CLEAR_NIGHT_PHASE
	var i := KEY_TIMES.bsearch(phase, false) - 1
	var j := (i + 1) % PALETTES.size()
	var a: Array = PALETTES[i]
	var b: Array = PALETTES[j]
	var t := smoothstep(KEY_TIMES[i], CYCLE_LAPS if j == 0 else KEY_TIMES[j], phase)
	night = lerpf(lerpf(a[4], b[4], t), 1.0, 0.78 * alien_shadow)
	var orbit := TAU * (phase - 0.16) / CYCLE_LAPS
	var height := sin(orbit)
	var bearing := cos(orbit)
	var sun_height := 8.5 + 32.0 * height
	var moon_height := 19.0 if clear_night else -4.0 - 7.5 * height
	var sun_azimuth := -31.0 * bearing
	var moon_azimuth := -15.0 if clear_night else 24.0 * bearing
	sky_paint.set_shader_parameter("sun_direction", _direction(sun_height, sun_azimuth))
	sky_paint.set_shader_parameter("moon_direction", _direction(moon_height, moon_azimuth))
	sky_paint.set_shader_parameter("night", night)
	var horizon: Color = a[0].lerp(b[0], t).lerp(Color("#293653"), alien_shadow)
	sky_paint.set_shader_parameter("horizon", horizon)
	sky_paint.set_shader_parameter("zenith", a[1].lerp(b[1], t).lerp(Color("#0b142e"), alien_shadow))
	sky_paint.set_shader_parameter("alien_shadow", alien_shadow)
	var ambient: Color = a[2].lerp(b[2], t).lerp(Color("#99a2bc"), alien_shadow)
	var direct: Color = a[3].lerp(b[3], t).lerp(Color("#a0aff0"), alien_shadow)
	var overcast := Color("#8a9aab").lerp(Color("#485873"), night)
	var atmosphere := _biome_atmosphere(run)
	var tint := Color(atmosphere, 1.0)
	var snow_cloud := Color("#a5bacd").lerp(Color("#7286a4"), night)
	var fill := ambient.lerp(overcast, 0.73 * storm).lerp(Color("#d8e5ff"), 0.30 * flash)
	fill = fill.lerp(snow_cloud, 0.72 * snowstorm)
	environment.ambient_light_color = fill * Color.WHITE.lerp(tint, 0.42)
	var air := horizon.lerp(ambient, 0.22).lerp(overcast, 0.86 * storm).lerp(Color("#c1cfe3"), 0.28 * flash)
	environment.fog_light_color = (air * Color.WHITE.lerp(tint, 0.50)).lerp(snow_cloud, snowstorm)
	environment.fog_density = lerpf(atmosphere.a, 0.68, snowstorm)
	var haze := _clear_haze.lerp(SNOWSTORM_HAZE, snowstorm)
	environment.fog_depth_begin = haze.x
	environment.fog_depth_end = haze.x + 3.35 * haze.y
	# FOG est mélangé à la lumière en espace linéaire, y compris en GL Compatibility.
	var fog := environment.fog_light_color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"landscape_haze", Vector4(fog.r, fog.g, fog.b, environment.fog_density))
	RenderingServer.global_shader_parameter_set(&"landscape_haze_distances", haze)
	sun.light_color = direct.lerp(overcast, 0.64 * storm).lerp(Color("#e0eaff"), flash).lerp(snow_cloud, 0.70 * snowstorm)
	sun.light_energy = lerpf(0.22, 0.12, night) * (1.0 - 0.62 * storm) * (1.0 - 0.62 * snowstorm) + 0.23 * flash
	var direction := _direction(lerpf(maxf(10.0, sun_height), maxf(10.0, moon_height), night), lerpf(sun_azimuth, moon_azimuth, night))
	sun.look_at(sun.global_position - direction)

static func _alien_shadow(run: Run) -> float:
	var boss := run.boss
	if boss == null or boss.id != "alien":
		return 0.0
	return smoothstep(0.0, 0.55, boss.entrance_progress) * (1.0 - smoothstep(0.55, 1.0, boss.exit_progress))

static func _snowstorm_intensity(run: Run) -> float:
	var boss := run.boss
	if boss == null or boss.id != "snowplow" or run.finished:
		return 0.0
	var arrival := smoothstep(0.12, 0.90, boss.entrance_progress)
	var departure := boss.exit_progress
	if run.phase == "stopping":
		departure = run.stop_progress
	elif run.phase == "crashing":
		departure = run.crash_progress
	return arrival * (1.0 - smoothstep(0.10, 0.90, departure))

static func _biome_atmosphere(run: Run) -> Color:
	var current := ATMOSPHERES[run.biome_for_lap(run.lap)]
	if run.lap > 1 and run.lap_progress < BIOME_BLEND:
		var previous := ATMOSPHERES[run.biome_for_lap(run.lap - 1)]
		return previous.lerp(current, smoothstep(-BIOME_BLEND, BIOME_BLEND, run.lap_progress))
	if run.lap_progress > 1.0 - BIOME_BLEND:
		var following := ATMOSPHERES[run.biome_for_lap(run.lap + 1)]
		return current.lerp(following, smoothstep(-BIOME_BLEND, BIOME_BLEND, run.lap_progress - 1.0))
	return current

func _choose_storm(course_seed: int, cycle: int) -> void:
	_course_seed = course_seed
	_cycle = cycle
	_rng.seed = hash([course_seed, cycle])
	_stormy = _rng.randi_range(1, 6) == 1
	if _stormy:
		var duration := _rng.randf_range(1.3, 1.65)
		_storm_start = _rng.randf_range(0.03, CYCLE_LAPS - duration - 0.03)
		_storm_end = _storm_start + duration
		_strike_seed = _rng.randi()
		_strike_slot = -1

func _sample_lightning(time: float, reduced_motion: bool) -> float:
	var flash := 0.0
	var bolt := 0.0
	if storm > 0.35 and not reduced_motion:
		var slot := floori(time / STRIKE_INTERVAL)
		if slot != _strike_slot:
			_strike_slot = slot
			_rng.seed = hash([_strike_seed, slot])
			_strike_time = slot * STRIKE_INTERVAL + _rng.randf_range(0.6, 3.3)
			_bolt_azimuth = _rng.randf_range(-0.49, 0.49)
		var age := time - _strike_time
		var onset := smoothstep(0.0, 0.055, age) * smoothstep(0.35, 0.85, storm)
		bolt = onset * (1.0 - smoothstep(0.08, 0.29, age))
		flash = onset * (1.0 - smoothstep(0.08, 0.52, age))
	sky_paint.set_shader_parameter("bolt_azimuth", _bolt_azimuth)
	sky_paint.set_shader_parameter("bolt", bolt)
	sky_paint.set_shader_parameter("flash", flash)
	return flash

static func _direction(elevation: float, azimuth: float) -> Vector3:
	var e := deg_to_rad(elevation)
	var a := deg_to_rad(azimuth)
	return Vector3(cos(e) * sin(a), sin(e), -cos(e) * cos(a))
