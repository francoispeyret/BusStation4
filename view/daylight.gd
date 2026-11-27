extends WorldEnvironment
## Le soleil et la météo suivent les kilomètres. Les éclairs suivent l'horloge de course.
const Run := preload("res://arcade/run.gd")
const CYCLE_LAPS := 4
const STRIKE_INTERVAL := 7.0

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
	environment.sky.sky_material = sky_paint
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.05
	sun.directional_shadow_max_distance = 115
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.24
	sun.light_specular = 0.0
	add_child(sun)

func sample(run: Run, reduced_motion := false) -> void:
	var phase := posmod(run.lap - 1, CYCLE_LAPS) + clampf(run.lap_progress, 0.0, 1.0)
	var cycle := floori(float(run.lap - 1) / CYCLE_LAPS)
	if _course_seed != run.course_seed or _cycle != cycle:
		_choose_storm(run.course_seed, cycle)
	storm = 0.0
	if _stormy:
		storm = smoothstep(_storm_start, _storm_start + 0.30, phase) * (1.0 - smoothstep(_storm_end - 0.38, _storm_end, phase))
	var flash := _sample_lightning(run.time, reduced_motion)
	sky_paint.set_shader_parameter("storm", storm)
	sky_paint.set_shader_parameter("weather_time", run.time if storm > 0.0 and not reduced_motion else 0.0)

	var i := KEY_TIMES.bsearch(phase, false) - 1
	var j := (i + 1) % PALETTES.size()
	var a: Array = PALETTES[i]
	var b: Array = PALETTES[j]
	var t := smoothstep(KEY_TIMES[i], CYCLE_LAPS if j == 0 else KEY_TIMES[j], phase)
	night = lerpf(a[4], b[4], t)
	var orbit := TAU * (phase - 0.16) / CYCLE_LAPS
	var height := sin(orbit)
	var bearing := cos(orbit)
	var sun_height := 8.5 + 32.0 * height
	var moon_height := -4.0 - 7.5 * height
	var sun_azimuth := -31.0 * bearing
	var moon_azimuth := 24.0 * bearing
	sky_paint.set_shader_parameter("sun_direction", _direction(sun_height, sun_azimuth))
	sky_paint.set_shader_parameter("moon_direction", _direction(moon_height, moon_azimuth))
	sky_paint.set_shader_parameter("night", night)
	var horizon: Color = a[0].lerp(b[0], t)
	sky_paint.set_shader_parameter("horizon", horizon)
	sky_paint.set_shader_parameter("zenith", a[1].lerp(b[1], t))
	var ambient: Color = a[2].lerp(b[2], t)
	var direct: Color = a[3].lerp(b[3], t)
	var overcast := Color("#8a9aab").lerp(Color("#485873"), night)
	environment.ambient_light_color = ambient.lerp(overcast, 0.73 * storm).lerp(Color("#d8e5ff"), 0.30 * flash)
	environment.fog_light_color = horizon.lerp(ambient, 0.22).lerp(overcast, 0.86 * storm).lerp(Color("#c1cfe3"), 0.28 * flash)
	environment.fog_density = lerpf(0.0016, 0.0038, storm)
	sun.light_color = direct.lerp(overcast, 0.64 * storm).lerp(Color("#e0eaff"), flash)
	sun.light_energy = lerpf(0.22, 0.12, night) * (1.0 - 0.62 * storm) + 0.23 * flash
	var direction := _direction(lerpf(maxf(10.0, sun_height), maxf(10.0, moon_height), night), lerpf(sun_azimuth, moon_azimuth, night))
	sun.look_at(sun.global_position - direction)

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
