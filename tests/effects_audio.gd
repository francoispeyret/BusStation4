extends SceneTree

const Run = preload("res://arcade/run.gd")
const CoopRun = preload("res://arcade/coop_run.gd")
const Taxi = preload("res://arcade/bosses/taxi.gd")
const Alien = preload("res://arcade/bosses/alien.gd")
const Spider = preload("res://arcade/bosses/spider.gd")
const Snowplow = preload("res://arcade/bosses/snowplow.gd")
const SnowCourse = preload("res://arcade/bosses/snow_course.gd")
const SnowBanks = preload("res://view/snowplow_banks.gd")
const Effects = preload("res://view/arcade_effects.gd")
const Props = preload("res://view/road_props.gd")
const RoadView = preload("res://view/road_view.gd")
const Stage = preload("res://view/coach_stage.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const Audio = preload("res://audio/arcade_audio.gd")
const MODEL := {"width": 2.37, "length": 5.23, "height": 3.37,
	"headlamp": [0.82, 1.06, 2.645], "taillamp": [0.93, 0.87, -2.665]}

var _failed := false

func _initialize() -> void:
	_test.call_deferred()

func _check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		_failed = true

func _test_daylight(stage: Stage, run: Run) -> void:
	var daylight := stage.daylight
	var environment := daylight.environment
	_check(environment.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR,
		"La lumière ambiante utilise la palette du cycle.")
	var ambient_colors: Array[Color] = []
	var fog_colors: Array[Color] = []
	run.lap_progress = 0.5
	run.time = 60.0
	for biome: String in Run.BIOMES:
		run.set_route([biome])
		daylight.sample(run)
		_check(daylight.sky_paint.get_shader_parameter("cloud_time") == run.lighting_time(), "Même position des nuages en " + biome)
		_check(environment.ambient_light_color not in ambient_colors, "Teinte d’ambiance propre au biome " + biome)
		ambient_colors.append(environment.ambient_light_color)
		_check(environment.fog_light_color not in fog_colors, "Teinte du voile propre au biome " + biome)
		_check(environment.fog_density > 0.0 and environment.fog_density <= 0.140001, "Voile lointain léger en " + biome)
		if biome in ["village", "forest"]:
			_check(environment.fog_depth_begin == 34.0 and environment.fog_depth_end == 132.0
				and is_equal_approx(environment.fog_depth_curve, 0.5), "Brume progressive en " + biome)
		elif biome == "city":
			_check(environment.fog_depth_begin > 34.0 and environment.fog_depth_begin < 80.0,
				"En ville la brume commence entre le village et les paysages ouverts.")
		else:
			_check(environment.fog_depth_begin == 80.0, "Premier plan dégagé en " + biome)
		fog_colors.append(environment.fog_light_color)
	_check(daylight.cloud_shadows.visible, "Les ombres des nuages se projettent par beau temps")
	_check(daylight.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
		and daylight.cloud_shadows.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"Les nuages et les objets partagent la carte d’ombres du soleil ou de la lune")
	_check(environment.fog_enabled and environment.fog_mode == Environment.FOG_MODE_DEPTH
		and is_equal_approx(environment.fog_depth_begin, 80.0), "Les matériaux standard gardent les 80 premiers mètres dégagés")

	run.set_route(["desert", "forest", "snow", "village", "hills"])
	for lap in range(1, 5):
		run.time = 60.0
		run.lap = lap
		run.biome = run.biome_for_lap(lap)
		run.lap_progress = 0.25
		run.road_z = Run.Road.z_at_distance((lap - 1) * Run.Road.LAP_METRES + 250.0)
		daylight.sample(run)
		var early: Color = daylight.sky_paint.get_shader_parameter("horizon")
		var early_direction := daylight.sun.basis.z
		run.lap_progress = 0.75
		run.road_z = Run.Road.z_at_distance((lap - 1) * Run.Road.LAP_METRES + 750.0)
		daylight.sample(run)
		var late: Color = daylight.sky_paint.get_shader_parameter("horizon")
		_check(early.is_equal_approx(late) and early_direction.is_equal_approx(daylight.sun.basis.z),
			"La lumière garde son heure à temps fixe pendant le tour %d" % lap)
		run.time += 24.0
		daylight.sample(run)
		var later: Color = daylight.sky_paint.get_shader_parameter("horizon")
		_check(not early.is_equal_approx(later) and not early_direction.is_equal_approx(daylight.sun.basis.z),
			"Le ciel et le soleil progressent avec le temps au même endroit du tour %d" % lap)

		run.road_z = Run.Road.z_for_lap(lap + 1)
		run.lap_progress = 1.0
		daylight.sample(run)
		var horizon: Color = daylight.sky_paint.get_shader_parameter("horizon")
		var direction := daylight.sun.basis.z
		var sun_energy := daylight.sun.light_energy
		var night := daylight.night
		var ambient := environment.ambient_light_color
		var ambient_energy := environment.ambient_light_energy
		var fog_color := environment.fog_light_color
		var density := environment.fog_density
		var cloud_time: float = daylight.sky_paint.get_shader_parameter("cloud_time")
		run.lap += 1
		run.biome = run.biome_for_lap(run.lap)
		run.lap_progress = 0.0
		daylight.sample(run)
		_check(horizon.is_equal_approx(daylight.sky_paint.get_shader_parameter("horizon"))
			and direction.is_equal_approx(daylight.sun.basis.z) and is_equal_approx(night, daylight.night)
			and is_equal_approx(sun_energy, daylight.sun.light_energy),
			"Le ciel, la lumière et les phares se raccordent entre les tours %d et %d" % [lap, lap + 1])
		_check(daylight.sky_paint.get_shader_parameter("cloud_time") == cloud_time,
			"Le vent continue à la borne du tour %d" % run.lap)
		_check(ambient.is_equal_approx(environment.ambient_light_color)
			and is_equal_approx(ambient_energy, environment.ambient_light_energy),
			"La lumière ambiante se raccorde à la borne du tour %d" % run.lap)
		_check(fog_color.is_equal_approx(environment.fog_light_color) and is_equal_approx(density, environment.fog_density),
			"Le voile se raccorde à la borne du tour %d" % run.lap)

func _test_landscape_light(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(27)
	run.set_route(Run.BIOMES + ["hills"])
	var light := stage.daylight
	# Traverser chaque borne à midi, puis sous la pluie, sans faire varier l'heure.
	for clock: float in [Run.LIGHT_NOON_SECONDS, 947.1]:
		run.lighting_time_override = clock
		for marker in range(2, Run.BIOMES.size() + 2):
			var z := Run.Road.z_for_lap(marker)
			run.road_z = z - 0.01
			light.sample(run)
			var fog := light.environment.fog_light_color
			var fill := light.environment.ambient_light_color
			var energy := light.sun.light_energy
			run.road_z = z + 0.01
			light.sample(run)
			_check(absf(light.sun.light_energy - energy) < 0.002
				and absf(light.environment.fog_light_color.get_luminance() - fog.get_luminance()) < 0.002
				and absf(light.environment.ambient_light_color.get_luminance() - fill.get_luminance()) < 0.002,
				"Raccord de lumière au tour %d à %.1f s" % [marker, clock])
	run.start_giant_debug("whale", 41)
	run.lighting_time_override = Run.LIGHT_NOON_SECONDS
	var center := Run.Giants.center_metres(Run.Giants.FIRST_LAP)
	run.road_z = Run.Road.z_at_distance(center - 420.0)
	light.sample(run)
	var outside := light.sun.light_energy
	run.road_z = Run.Road.z_at_distance(center)
	light.sample(run, true)
	_check(light.sun.light_energy < outside and light.lamp_level > 0.8 and not light.sunset_rays.visible,
		"La lumière marine conserve les feux et respecte les animations réduites.")
	run.road_z = Run.Road.z_at_distance(center + 250.0)
	light.sample(run)
	_check(is_equal_approx(light.sun.light_energy, outside) and run.lighting_time() == Run.LIGHT_NOON_SECONDS,
		"Le passage de la Baleine ne décale pas le soleil.")


func _test_light_clock(stage: Stage) -> void:
	var run := Run.new(false, false)
	var daylight := stage.daylight
	for cinematic in [false, true]:
		run.start(27, cinematic)
		daylight.sample(run)
		var sun_direction: Vector3 = daylight.sky_paint.get_shader_parameter("sun_direction")
		_check(run.period == "Journée" and is_zero_approx(run.time)
			and sun_direction.is_equal_approx(Vector3.UP) and daylight.sun.global_basis.z.is_equal_approx(Vector3.UP),
			"Le disque solaire et la lumière sont au zénith au départ, avec ou sans cinématique.")
	run.start(27, false, 0.0, 0.0)
	for sample: Array in [[0.0, "Matin"], [55.99, "Matin"], [56.01, "Journée"], [174.99, "Journée"],
			[175.01, "Fin de journée"], [209.99, "Fin de journée"], [210.01, "Nuit"], [279.99, "Nuit"], [280.01, "Matin"]]:
		run.time = sample[0]
		_check(run.period == sample[1] and is_equal_approx(run.lighting_phase(),
			fposmod(run.time, Run.LIGHT_CYCLE_SECONDS) * Run.LIGHT_PHASES / Run.LIGHT_CYCLE_SECONDS),
			"L’horloge progresse linéairement, avec 210 secondes de jour et 70 de nuit, à %.2f s" % run.time)
	run.time = Run.LIGHT_PERIOD_STARTS[3] - 0.01
	run.target_speed = 0.0
	run.speed = 0.0
	var start_z := run.road_z
	run.step(0.05, 0.0, false)
	_check(is_equal_approx(run.road_z, start_z) and run.lap == 1 and run.period == "Nuit",
		"La nuit tombe même lorsque le bus reste arrêté")

	run.time = 155.0
	daylight.sample(run)
	var previous_sun: Vector3 = daylight.sky_paint.get_shader_parameter("sun_direction")
	var previous_step := INF
	for second in range(156, 195):
		run.time = float(second)
		daylight.sample(run)
		var current_sun: Vector3 = daylight.sky_paint.get_shader_parameter("sun_direction")
		var angular_step := previous_sun.angle_to(current_sun)
		_check(current_sun.y < previous_sun.y and angular_step <= previous_step + 0.00005,
			"Le disque descend sans accélérer à l’approche du coucher à %d s" % second)
		previous_sun = current_sun
		previous_step = angular_step

	for crossing_phase: float in [2.78, 3.76]:
		var crossing := crossing_phase * Run.LIGHT_CYCLE_SECONDS / Run.LIGHT_PHASES
		var rises := crossing_phase > 3.0
		var angular_steps: Array[float] = []
		for offset: float in [-12.0 if rises else -24.0, 0.0, 12.0]:
			run.time = crossing + offset - 0.5
			daylight.sample(run)
			var before: Vector3 = daylight.sky_paint.get_shader_parameter("sun_direction")
			run.time += 1.0
			daylight.sample(run)
			var after: Vector3 = daylight.sky_paint.get_shader_parameter("sun_direction")
			angular_steps.append(before.angle_to(after))
			_check((after.y > before.y) == rises, "Le soleil poursuit son mouvement à %.1f s" % run.time)
			if offset == 0.0:
				_check(before.y * after.y < 0.0, "Le soleil franchit l’horizon à %.1f s" % crossing)
		var max_speed_ratio := 0.7 if rises else 0.8
		_check(angular_steps[1] < max_speed_ratio * minf(angular_steps[0], angular_steps[2]),
			"Le mouvement du soleil ralentit près de l’horizon à %.1f s" % crossing)

	run.time = 0.85 * Run.LIGHT_CYCLE_SECONDS
	daylight.sample(run)
	var moon_direction: Vector3 = daylight.sky_paint.get_shader_parameter("moon_direction")
	_check(daylight.night > 0.95 and daylight.storm == 0.0 and daylight.cloud_shadows.visible
		and daylight.sky_paint.get_shader_parameter("show_clouds") and moon_direction.dot(daylight.sun.basis.z) > 0.99,
		"La lune projette des ombres de nuages pendant une nuit ordinaire")
	daylight.sample(run, true)
	_check(daylight.cloud_shadows.visible and daylight.sky_paint.get_shader_parameter("cloud_time") == 0.0,
		"Les animations réduites figent les nuages sans perdre le clair-obscur lunaire")
	run.time = Run.LIGHT_CYCLE_SECONDS - 0.0001
	daylight.sample(run)
	var horizon: Color = daylight.sky_paint.get_shader_parameter("horizon")
	var direction := daylight.sun.basis.z
	var intensity := daylight.sun.light_energy
	var night := daylight.night
	var ambient := daylight.environment.ambient_light_color
	var ambient_energy := daylight.environment.ambient_light_energy
	var cloud_time: float = daylight.sky_paint.get_shader_parameter("cloud_time")
	run.time = Run.LIGHT_CYCLE_SECONDS
	daylight.sample(run)
	_check(run.lighting_cycle() == 1 and is_zero_approx(run.lighting_phase())
		and horizon.is_equal_approx(daylight.sky_paint.get_shader_parameter("horizon"))
		and direction.distance_to(daylight.sun.basis.z) < 0.0001
		and is_equal_approx(intensity, daylight.sun.light_energy) and is_equal_approx(night, daylight.night),
		"Le cycle se raccorde sans saut lumineux à l’aube suivante")
	_check(ambient.is_equal_approx(daylight.environment.ambient_light_color)
		and is_equal_approx(ambient_energy, daylight.environment.ambient_light_energy),
		"La lumière ambiante se raccorde à l’aube suivante")
	_check(is_equal_approx(daylight.sky_paint.get_shader_parameter("cloud_time") - cloud_time, 0.0001),
		"Le vent continue à l’aube suivante")

func _test_cloud_shadow_fades(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(1591927987, false, 0.0, 0.0)
	var daylight := stage.daylight
	var paint := daylight.cloud_shadows.material_override as ShaderMaterial
	var samples := [[0.0, 0.0], [28.0, 0.0], [42.0, 0.5], [56.0, 1.0],
		[192.5, 0.0], [210.0, 0.0], [224.0, 0.0], [228.2, 0.44],
		[238.0, 0.88], [252.0, 0.44], [256.2, 0.0], [279.99, 0.0], [280.0, 0.0], [308.0, 0.0]]
	for sample: Array in samples:
		run.time = sample[0]
		daylight.sample(run)
		var strength: float = paint.get_shader_parameter(&"shadow_strength")
		_check(is_equal_approx(strength, sample[1]) and daylight.cloud_shadows.visible == (sample[1] > 0.0),
			"La projection des ombres suit le fondu à %.2f s" % run.time)
		_check(daylight.sky_paint.get_shader_parameter("show_clouds")
			and daylight.sky_paint.get_shader_parameter("cloud_time") == run.time,
			"Les nuages continuent dans le ciel pendant le fondu des ombres à %.2f s" % run.time)

func _test_twilight_light(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(1591927987, false, 0.0, 0.0)
	var daylight := stage.daylight
	var light := daylight.sun
	var environment := daylight.environment
	for time: float in [186.0, 278.0]:
		run.time = time
		daylight.sample(run)
		_check(daylight.sky_paint.get_shader_parameter(&"twilight") > 0.8,
			"Le halo accompagne le soleil bas à %.0f s" % time)
		_check(light.global_basis.z.y > 0.0 and light.global_basis.z.y < 0.22
			and light.light_energy > 1.25 and light.shadow_opacity > 0.6
			and light.light_color.r > light.light_color.b + 0.18,
			"La lumière rasante et chaude éclaire le relief à %.0f s" % time)

	run.time = Run.LIGHT_NOON_SECONDS
	daylight.sample(run)
	_check(is_zero_approx(daylight.sky_paint.get_shader_parameter(&"twilight"))
		and light.global_basis.z.is_equal_approx(Vector3.UP)
		and light.light_energy > 1.0 and light.shadow_opacity > 0.65,
		"Le plein jour renforce le contraste entre la lumière et l’ombre")
	var noon_color := environment.ambient_light_color
	var noon_energy := environment.ambient_light_energy
	run.time = 0.85 * Run.LIGHT_CYCLE_SECONDS
	daylight.sample(run)
	var moon_direction: Vector3 = daylight.sky_paint.get_shader_parameter(&"moon_direction")
	_check(is_zero_approx(daylight.sky_paint.get_shader_parameter(&"twilight"))
		and moon_direction.dot(light.global_basis.z) > 0.99,
		"Le clair de lune directionnel prend le relais au cœur de la nuit")
	var night_color := environment.ambient_light_color
	var night_energy := environment.ambient_light_energy
	_check(not noon_color.is_equal_approx(night_color) and not is_equal_approx(noon_energy, night_energy)
		and noon_color.srgb_to_linear().get_luminance() * noon_energy > night_color.srgb_to_linear().get_luminance() * night_energy,
		"La lumière ambiante est plus claire à midi et change de teinte et d’intensité avec la nuit")

func _test_forest_rays(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(27, false, 0.0, 0.0)
	run.set_route(["forest", "forest"])
	var daylight := stage.daylight
	var rays := daylight.sunset_rays
	var paint := rays.material_override as ShaderMaterial
	# À 30 et 140 secondes, le disque est à environ 24° de part et d'autre de midi.
	for time: float in [0.0, 13.0, 30.0, 46.0, 52.0, Run.LIGHT_NOON_SECONDS, 140.0, 193.0, 238.0]:
		run.time = time
		daylight.sample(run)
		var sun: Vector3 = daylight.sky_paint.get_shader_parameter(&"sun_direction")
		var power: float = paint.get_shader_parameter(&"scattering")
		if time in [13.0, 30.0, 46.0]:
			var projection := Stage.Daylight._gap_projection(sun, power, 0.0)
			var axis := Vector3(projection.x, 1.0, projection.y).normalized()
			_check(rays.visible and axis.is_equal_approx(sun) and axis.is_equal_approx(daylight.sun.basis.z),
				"Le faisceau de la clairière suit le disque et les ombres à %.0f s" % time)
			_check(is_equal_approx(power, 1.0) if time == 30.0 else power > 0.0 and power < 1.0,
				"L’entrée et la sortie des rayons du matin sont progressives à %.0f s" % time)
		else:
			_check(not rays.visible and is_zero_approx(power), "Les rayons sont éteints en forêt à %.0f s" % time)
	run.time = 30.0
	daylight.sample(run, true)
	_check(not rays.visible, "Les animations réduites coupent aussi les rayons des clairières")
	daylight.sample(run, false, true)
	_check(not rays.visible, "Les rayons des clairières restent hors du garage")
	daylight.cloud_shafts_enabled = false
	daylight.sample(run)
	_check(not rays.visible, "Le niveau de détail minimal coupe les rayons du matin")
	daylight.cloud_shafts_enabled = true

func _test_sunset_glare(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(1591927987, false, 0.0, 0.0)
	var daylight := stage.daylight
	var rays := daylight.sunset_rays
	var paint := rays.material_override as ShaderMaterial
	for time: float in [Run.LIGHT_NOON_SECONDS, 180.0, 230.0, 238.0, 278.0]:
		run.time = time
		daylight.sample(run)
		_check(is_zero_approx(paint.get_shader_parameter(&"strength")) and is_zero_approx(daylight.sky_paint.get_shader_parameter(&"setting_sun")),
			"L’éblouissement reste limité à la fin du coucher à %.0f s" % time)

	run.time = Run.LIGHT_NOON_SECONDS
	daylight.sample(run)
	_check(rays.visible and paint.get_shader_parameter(&"scattering") > 0.0, "Les trouées des nuages éclairent l'air en journée")
	daylight.sample(run, true)
	_check(not rays.visible, "Les animations réduites coupent aussi la diffusion diurne")
	run.time = 238.0
	daylight.sample(run)
	_check(not rays.visible, "La lune ne projette pas de rayons solaires")

	run.time = 193.0
	daylight.sample(run)
	var sun_direction: Vector3 = daylight.sky_paint.get_shader_parameter(&"sun_direction")
	var ray_direction: Vector3 = paint.get_shader_parameter(&"sun_direction")
	_check(rays.visible and ray_direction.is_equal_approx(sun_direction)
		and is_equal_approx(paint.get_shader_parameter(&"strength"), 1.0),
		"Les rayons sont centrés sur le disque solaire à la fin du coucher")
	_check(is_equal_approx(daylight.sun.shadow_opacity, 1.0) and daylight.sun.light_energy > 2.7
		and is_equal_approx(daylight.sun.global_basis.z.y, sin(deg_to_rad(6.0))),
		"Le soleil bas projette des ombres longues et denses sur la route")

	run.time = 210.0
	daylight.sample(run)
	_check(daylight.night > 0.5 and rays.visible
		and is_equal_approx(paint.get_shader_parameter(&"strength"), 1.0)
		and is_equal_approx(daylight.sky_paint.get_shader_parameter(&"setting_sun"), 1.0),
		"La nuit ne fait pas pâlir le disque ni les rayons avant leur occultation par le relief")
	daylight.sample(run, true)
	_check(not rays.visible and is_equal_approx(daylight.sky_paint.get_shader_parameter(&"setting_sun"), 1.0),
		"Les animations réduites coupent le halo d’éblouissement et les rayons")
	daylight.sample(run, false, true)
	_check(not rays.visible and is_zero_approx(daylight.sky_paint.get_shader_parameter(&"setting_sun")),
		"Le garage ne déclenche pas l’éblouissement")

func _test_sky_horizon(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(27)
	run.set_route(["bridge"])
	for jump_height in [0.0, 12.0]:
		run.jump_height = jump_height
		stage.render_run(run)
		var camera := stage.camera
		var eye := camera.global_position
		var ahead := -camera.global_basis.z
		ahead.y = 0.0
		ahead = ahead.normalized()
		var slope := -INF
		for depth in range(25, 220):
			var point := Vector3(eye.x, 0.0, eye.z) + depth * ahead
			slope = maxf(slope, (Terrain.ground_bend(point, camera) - eye.y) / depth)
		var horizon: Vector2 = stage.daylight.sky_paint.get_shader_parameter("ground_horizon")
		_check(horizon.distance_to(Vector2(ahead.x, ahead.z) * slope) < 0.0001,
			"Le panorama rejoint la tangente de la chaussée, même lorsque la caméra monte")

	run.time = 218.0 - Run.LIGHT_NOON_SECONDS
	stage.render_run(run)
	var sun_direction: Vector3 = stage.daylight.sky_paint.get_shader_parameter("sun_direction")
	var sun_heading := Vector2(sun_direction.x, sun_direction.z).normalized()
	# La caméra commune en portrait très étroit peut monter bien plus haut.
	var camera_height := stage.camera.position.y
	stage.camera.position.y = 50.0
	var horizon_angle := atan(minf(0.0, Terrain.ground_horizon(stage.camera).dot(sun_heading)))
	stage.camera.position.y = camera_height
	_check(asin(sun_direction.y) + 0.028 < horizon_angle,
		"Le disque descend entièrement sous l’horizon courbe, même lorsque la caméra monte")

func _test_sky_panoramas(stage: Stage) -> void:
	var run := Run.new(false, false)
	run.start(1591927987, false, 0.0, 0.0)
	var daylight := stage.daylight
	var paint := daylight.sky_paint
	var panoramas: Array = daylight.SKY_PANORAMAS
	_check(panoramas.size() == 6 and panoramas.all(func(deck): return deck.size() == 2),
		"Deux panoramas sont disponibles pour chaque horaire et chaque météo")
	if panoramas.size() != 6 or not panoramas.all(func(deck): return deck.size() == 2):
		return

	var clear_weights := Vector4(1.0, 0.0, 0.0, 0.0)
	var sample_fractions := [0.03, 0.31, 0.68, 0.875]
	for period in sample_fractions.size():
		run.time = sample_fractions[period] * Run.LIGHT_CYCLE_SECONDS
		daylight.sample(run)
		var expected := daylight._choose_panorama(panoramas[period], run.course_seed, period, 0)
		_check(paint.get_shader_parameter("panorama") == expected
			and paint.get_shader_parameter("panorama_weights") == clear_weights,
			"Le panorama de la période %d s’affiche par temps clair" % period)

	run.time = 8.0
	daylight.sample(run)
	var morning: Texture2D = paint.get_shader_parameter("panorama")
	run.set_route(["beach"])
	run.time = 12.0
	daylight.sample(run)
	_check(paint.get_shader_parameter("panorama") == morning
		and paint.get_shader_parameter("panorama_weights") == clear_weights,
		"Le panorama dépend du cycle et reste stable en changeant de biome")

	var boundaries := Run.LIGHT_PERIOD_STARTS.slice(1) + [Run.LIGHT_CYCLE_SECONDS]
	var blend_offsets := [6.0, 6.0, 12.0, 12.0]
	for outgoing_period in boundaries.size():
		var incoming_period := (outgoing_period + 1) % sample_fractions.size()
		var incoming_cycle := 1 if incoming_period == 0 else 0
		var outgoing := daylight._choose_panorama(panoramas[outgoing_period], run.course_seed, outgoing_period, 0)
		var incoming := daylight._choose_panorama(panoramas[incoming_period], run.course_seed, incoming_period, incoming_cycle)
		var boundary: float = boundaries[outgoing_period]
		var preceding_weight := 1.0
		var blend_offset: float = blend_offsets[outgoing_period]
		for offset: float in [-blend_offset, -0.5, 0.0, 0.5, blend_offset]:
			run.time = boundary + offset
			daylight.sample(run)
			var weights: Vector4 = paint.get_shader_parameter("panorama_weights")
			_check(paint.get_shader_parameter("panorama") == outgoing
				and paint.get_shader_parameter("panorama_next") == incoming
				and is_equal_approx(weights.x + weights.y, 1.0)
				and is_zero_approx(weights.z) and is_zero_approx(weights.w)
				and weights.x < preceding_weight and weights.x > 0.0,
				"Le fondu conserve les deux panoramas de part et d’autre de %.0f s" % boundary)
			if offset == 0.0:
				_check(weights.is_equal_approx(Vector4(0.5, 0.5, 0.0, 0.0)),
					"Les deux panoramas se partagent également la transition à %.0f s" % boundary)
			preceding_weight = weights.x

	var variants := [ImageTexture.new(), ImageTexture.new(), ImageTexture.new()]
	var previous: Texture2D
	for cycle in 9:
		var variant := daylight._choose_panorama(variants, run.course_seed, 0, cycle)
		_check(variant in variants and variant != previous
			and variant == daylight._choose_panorama(variants, run.course_seed, 0, cycle),
			"Le choix est stable et diffère du cycle précédent")
		previous = variant


func _test_alien_sky(stage: Stage) -> void:
	var run := Run.new()
	run.start(1591927987, false, 0.0, 0.0)
	run.time = 0.31 * Run.LIGHT_CYCLE_SECONDS
	var daylight := stage.daylight
	var paint := daylight.sky_paint
	daylight.sample(run)
	var clear_weights: Vector4 = paint.get_shader_parameter("panorama_weights")
	run._begin_boss(Alien)
	var boss := run.boss
	for phase in [Vector3(0.275, 0.0, 0.5), Vector3(1.0, 0.0, 1.0), Vector3(1.0, 0.775, 0.5)]:
		boss.entrance_progress = phase.x
		boss.exit_progress = phase.y
		daylight.sample(run)
		var weights: Vector4 = paint.get_shader_parameter("panorama_weights")
		_check(is_equal_approx(paint.get_shader_parameter("alien_shadow"), phase.z)
			and weights.is_equal_approx(clear_weights * (1.0 - phase.z))
			and paint.get_shader_parameter("panorama_alien") == daylight.ALIEN_PANORAMA,
			"Le panorama peint se fond avec le ciel de la course pendant le combat de l’Alien (%s)." % phase)
	run._finish_boss_outro()
	daylight.sample(run)
	var restored_weights: Vector4 = paint.get_shader_parameter("panorama_weights")
	_check(is_zero_approx(paint.get_shader_parameter("alien_shadow")) and restored_weights.is_equal_approx(clear_weights),
		"Le panorama de la course revient après le combat de l’Alien.")


func _test_weather(stage: Stage, run: Run) -> void:
	var daylight := stage.daylight
	run.start(27, false, 0.0, 0.0)
	var wet_cycles := 0
	var wet_time := -1.0
	var dry_time := -1.0
	var saw_fade := false
	for cycle in 96:
		var raining := false
		var saw_storm := false
		for step in 32:
			run.time = (cycle + step / 32.0) * Run.LIGHT_CYCLE_SECONDS
			daylight.sample(run)
			if daylight.storm > 0.0 and not raining:
				_check(not saw_storm, "Un seul orage pendant le cycle %d" % cycle)
				saw_storm = true
			raining = daylight.storm > 0.0
			if raining and daylight.storm < 1.0:
				saw_fade = true
			if daylight.storm > 0.9 and wet_time < 0.0:
				wet_time = run.time
		if saw_storm:
			wet_cycles += 1
		else:
			dry_time = cycle * Run.LIGHT_CYCLE_SECONDS
	_check(wet_cycles > 5 and wet_cycles < 30 and saw_fade and wet_time >= 0.0 and dry_time >= 0.0,
		"Une minorité des 96 cycles de la graine fixe comporte un orage progressif (%d)" % wet_cycles)
	if wet_time < 0.0 or dry_time < 0.0:
		return

	run.time = wet_time
	var forest_route := ["forest", "forest", "forest"]
	run.set_route(forest_route)
	stage.render_run(run)
	var wet_density := daylight.environment.fog_density
	_check(stage.rain.visible, "Les gouttes sont visibles pendant l’orage")
	var rain_panorama: Texture2D = daylight.sky_paint.get_shader_parameter("panorama_rain")
	var storm_weights: Vector4 = daylight.sky_paint.get_shader_parameter("panorama_weights")
	_check(rain_panorama in daylight.SKY_PANORAMAS[4] and storm_weights.z > 0.9 and is_zero_approx(storm_weights.w),
		"Le panorama d’orage s’affiche pendant les fortes pluies")
	_check(not daylight.cloud_shadows.visible, "Le ciel couvert supprime les trouées en plein orage")
	var strike := Vector2.ZERO
	for frame in 1800:
		run.time = wet_time + frame / 60.0
		daylight.sample(run)
		strike = Vector2(daylight.sky_paint.get_shader_parameter("flash"), daylight.sky_paint.get_shader_parameter("bolt"))
		if strike.x > 0.0 and strike.y > 0.0:
			break
	_check(strike.x > 0.0 and strike.y > 0.0, "Un éclair et sa lueur apparaissent pendant l’orage")
	var strike_time := run.time
	var strike_storm := daylight.storm
	run.lap += 1
	run.lap_progress = 0.5
	daylight.sample(run)
	_check(is_equal_approx(daylight.storm, strike_storm)
		and is_equal_approx(daylight.sky_paint.get_shader_parameter("flash"), strike.x)
		and is_equal_approx(daylight.sky_paint.get_shader_parameter("bolt"), strike.y),
		"Le même orage et le même éclair persistent à une heure donnée après la borne")
	stage.reduced_motion = true
	stage.render_run(run)
	_check(stage.rain.visible and daylight.sky_paint.get_shader_parameter("flash") == 0.0
		and daylight.sky_paint.get_shader_parameter("bolt") == 0.0, "Les animations réduites gardent la pluie et éteignent l’éclair")
	_check(daylight.sky_paint.get_shader_parameter("cloud_time") == 0.0, "Les animations réduites immobilisent les nuages")
	stage.reduced_motion = false
	stage.render_run(run)

	run.time = dry_time
	stage.render_run(run)
	_check(not stage.rain.visible and daylight.sky_paint.get_shader_parameter("flash") == 0.0
		and daylight.sky_paint.get_shader_parameter("bolt") == 0.0, "Le temps clair enlève la pluie et l’éclair")
	run.time += 1.0
	daylight.sample(run)
	_check(daylight.sky_paint.get_shader_parameter("cloud_time") == run.time, "Les nuages se déplacent aussi par temps clair")
	run.time = strike_time
	var other := Run.new()
	for seed_value in 24:
		other.start(seed_value, false, 0.0, 0.0)
		other.lap = run.lap
		other.lap_progress = run.lap_progress
		other.time = run.time
		other.set_route(forest_route)
		stage.render_run(other)
		if not stage.rain.visible:
			break
	_check(not stage.rain.visible, "Une autre graine peut donner du beau temps à la même position")
	_check(is_equal_approx(daylight.environment.fog_density, wet_density), "La forêt garde la même densité de voile sous l’orage et par temps clair")
	stage.render_run(run)
	_check(stage.rain.visible and is_equal_approx(daylight.sky_paint.get_shader_parameter("flash"), strike.x)
		and is_equal_approx(daylight.sky_paint.get_shader_parameter("bolt"), strike.y), "Revenir à la course restaure la pluie et le même éclair")
	_test_rabbit_night(stage, strike_time)


func _test_rabbit_night(stage: Stage, strike_time: float) -> void:
	var run := Run.new(false, false)
	run.start(27, false, 0.0, 0.0)
	var daylight := stage.daylight
	var sky := daylight.sky_paint
	var index := Run.Giants.ALL.find(Run.Giants.find("rabbit"))
	var marker := Run.Giants.FIRST_LAP + index * Run.Giants.INTERVAL
	var center := Run.Giants.center_metres(marker)
	for instant: float in [Run.LIGHT_NOON_SECONDS, 193.0, 238.0, 279.99, 280.0, strike_time]:
		run.time = instant
		run.road_z = Run.Road.z_at_distance(center - 430.0)
		daylight.sample(run)
		var before := daylight.night
		var energy := daylight.sun.light_energy
		var storm := daylight.storm
		var weights: Vector4 = sky.get_shader_parameter(&"panorama_weights")
		var flash: float = sky.get_shader_parameter(&"flash")
		_check(daylight.aurora == 0.0 and (instant != strike_time or flash > 0.0),
			"La météo du trajet reste active avant le Lapin.")
		for point: Vector2 in [Vector2(325, 0.5), Vector2(225, 1), Vector2(0, 1), Vector2(-185, 0.5), Vector2(-350, 0)]:
			run.road_z = Run.Road.z_at_distance(center - point.x)
			daylight.sample(run)
			_check(is_equal_approx(daylight.aurora, point.y) and is_equal_approx(sky.get_shader_parameter(&"aurora"), point.y)
				and is_equal_approx(daylight.night, lerpf(before, 1.0, point.y)) and run.lighting_time() == instant,
				"Le fondu de nuit suit la route à %d m du Lapin sans décaler le cycle à %.2f s." % [point.x, instant])
			if point.y == 1.0:
				var moon: Vector3 = sky.get_shader_parameter(&"moon_direction")
				_check(daylight.lamp_level == 1.0 and moon.dot(daylight.sun.basis.z) > 0.99
					and not daylight.sunset_rays.visible and not daylight.cloud_shadows.visible
					and daylight.storm == 0.0 and sky.get_shader_parameter(&"flash") == 0.0
					and sky.get_shader_parameter(&"panorama_weights") == Vector4.ZERO,
					"La lune et les phares éclairent le Lapin même en arrivant de jour ou en plein orage.")
		_check(is_equal_approx(daylight.sun.light_energy, energy) and is_equal_approx(daylight.storm, storm)
			and sky.get_shader_parameter(&"panorama_weights") == weights and sky.get_shader_parameter(&"flash") == flash,
			"Après le Lapin, l'éclairage et la météo retrouvent exactement l'heure du trajet.")
	run.road_z = Run.Giants.center_z(marker)
	for instant: float in [5.0, 11.0]:
		run.time = instant
		daylight.sample(run)
		_check(sky.get_shader_parameter(&"aurora_time") == instant, "L'aurore suit le temps de conduite.")
		daylight.sample(run, true)
		_check(daylight.aurora == 1.0 and sky.get_shader_parameter(&"aurora_time") == 0.0
			and sky.get_shader_parameter(&"cloud_time") == 0.0, "Les animations réduites figent l'aurore et les nuages.")
	daylight.sample(run, false, true)
	_check(daylight.aurora == 0.0, "Le garage conserve son ciel habituel.")
	run.start(27)
	run.set_route(["snow"])
	run.road_z = Run.Giants.center_z(1)
	daylight.sample(run)
	_check(daylight.aurora == 0.0 and daylight.night == 0.0, "La neige seule ne déclenche pas la nuit polaire.")


func _test_snow_banks() -> void:
	var banks := SnowBanks.new()
	root.add_child(banks)
	var solo := SnowCourse.new(0.0, 1.5, 1.5)
	solo.extend(7.0)
	banks.render_course(solo, 0.0)
	var solo_mesh: MeshInstance3D = banks._chunks.get(0)
	_check(solo_mesh != null and solo_mesh.mesh != null, "Le dépôt crée un maillage pour les deux bancs.")
	if solo_mesh != null and solo_mesh.mesh != null:
		var solo_width := solo_mesh.mesh.get_aabb().size.x
		var first_mesh := solo_mesh.mesh
		solo.extend(9.5)
		banks.render_course(solo, 0.0)
		_check(solo_mesh.mesh == first_mesh and is_equal_approx(banks._paint.get_shader_parameter("tip_z"), -9.5),
			"Le dépôt progresse sans reconstruire le tronçon à chaque image.")
		solo.clear(4.0, -1)
		banks.render_course(solo, 0.0)
		_check(solo_mesh.mesh != first_mesh and solo_mesh.mesh.get_aabb().size.x < solo_width * 0.5,
			"Une brèche enlève les crêtes du côté touché et conserve le banc opposé.")
		var coop := SnowCourse.new(0.0, 2.5, 2.5)
		coop.extend(7.0)
		banks.render_course(coop, 0.0)
		var coop_mesh: MeshInstance3D = banks._chunks.get(0)
		_check(coop_mesh != null and coop_mesh.mesh != null
			and coop_mesh.mesh.get_aabb().size.x > solo_width + Run.LANE_WIDTH and not solo_mesh.visible,
			"Une course coop élargit le maillage jusqu’aux bords de sa chaussée.")
		banks.render_course(SnowCourse.new(0.0, 2.5, 2.5), 0.0)
		_check(banks._chunks.is_empty() and (coop_mesh == null or not coop_mesh.visible),
			"Un nouveau combat repart sans banc visible, même au même endroit.")
	banks.free()


func _test_snowstorm(stage: Stage) -> void:
	var run := Run.new()
	var daylight := stage.daylight
	var environment := daylight.environment
	for seed_value in 96:
		run.start(seed_value)
		run.lap = Run.SNOWPLOW_BOSS_LAP
		run.lap_progress = 0.45
		run.time = 144.0
		daylight.sample(run)
		if daylight.storm > 0.5:
			break
	_check(daylight.storm > 0.5 and daylight.snowstorm == 0.0, "L’orage normal précède le combat du Chasse-neige.")
	run.road_z = Run.Road.z_for_lap(run.lap) + 450.0
	run._begin_boss(Snowplow)
	var boss := run.boss
	for frame in ceili(boss.entrance_seconds * 30.0):
		run.step(1.0 / 60.0, 0.0, false)
	stage.render_run(run)
	_check(daylight.snowstorm > 0.0 and daylight.snowstorm < 1.0, "La tempête monte pendant l’arrivée du Chasse-neige.")
	for frame in ceili(boss.entrance_seconds * 30.0) + 1:
		run.step(1.0 / 60.0, 0.0, false)
	run.continue_boss_dialogue()
	stage.render_run(run)
	_check(daylight.snowstorm == 1.0 and daylight.storm == 0.0 and stage.snowfall.visible and not stage.rain.visible,
		"La tempête de neige remplace la pluie pendant tout le combat.")
	var snow_panorama: Texture2D = daylight.sky_paint.get_shader_parameter("panorama_snow")
	var snow_weights: Vector4 = daylight.sky_paint.get_shader_parameter("panorama_weights")
	_check(snow_panorama in daylight.SKY_PANORAMAS[5]
		and snow_weights.is_equal_approx(Vector4(0.0, 0.0, 0.0, 1.0)),
		"Le panorama de tempête de neige recouvre le ciel pendant le combat")
	_check(environment.fog_depth_begin < 40.0 and environment.fog_density > 0.5
		and daylight.sky_paint.get_shader_parameter("flash") == 0.0 and not daylight.cloud_shadows.visible,
		"Le voile de neige se rapproche sous un ciel sans éclairs ni trouées.")
	_check(environment.fog_depth_begin == 26.0 and is_equal_approx(environment.fog_density, 0.68)
		and is_equal_approx(environment.fog_depth_curve, 0.34), "Le blizzard remplace la brume du parcours")
	var field := stage.snowfall.multimesh
	var full_density := field.visible_instance_count
	var clock: float = stage.snowfall._paint.get_shader_parameter("weather_clock")
	stage.render_run(run)
	_check(clock == run.time and stage.snowfall._paint.get_shader_parameter("weather_clock") == clock,
		"Sans temps de course écoulé, les flocons restent immobiles.")
	stage.reduced_motion = true
	stage.render_run(run)
	_check(stage.snowfall.visible and field.visible_instance_count < full_density
		and stage.snowfall._paint.get_shader_parameter("weather_clock") < clock,
		"Les animations réduites ralentissent et espacent les flocons.")
	stage.reduced_motion = false
	stage.render_run(run, true)
	_check(not stage.snowfall.visible and environment.fog_depth_begin == 80.0,
		"Le garage efface la tempête de neige et remet le voile lointain.")
	boss.active = false
	run._begin_boss_outro()
	run.step(boss.outro_seconds * 0.5, 0.0, false)
	stage.render_run(run)
	_check(daylight.snowstorm > 0.0 and daylight.snowstorm < 1.0 and stage.snowfall.visible,
		"La neige se dissipe pendant l’envol.")
	run.step(boss.outro_seconds, 0.0, false)
	stage.render_run(run)
	_check(daylight.snowstorm == 0.0 and not stage.snowfall.visible and environment.fog_depth_begin == 80.0,
		"La fin de l’envol ramène la météo habituelle.")

	var coop := CoopRun.new()
	coop.start(41)
	var driver := coop.camera_run()
	driver._begin_boss(Snowplow)
	var frames := ceili(driver.boss.entrance_seconds * 60.0) + 1
	var idle: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	for frame in frames:
		coop.step(1.0 / 60.0, idle)
	coop.continue_boss_dialogue()
	stage.render_run(driver)
	_check(daylight.snowstorm == 1.0 and stage.snowfall.visible, "La caméra partagée montre la tempête en coop.")
	driver.health = 0.0
	driver.end_run()
	coop.step(1.0 / 60.0, idle)
	var survivor := coop.camera_run()
	stage.render_run(survivor)
	_check(survivor != driver and daylight.snowstorm == 1.0 and stage.snowfall.visible,
		"La tempête reste active pour le bus survivant.")
	survivor.health = 0.0
	survivor.end_run()
	survivor.step(Run.OUTRO_SECONDS, 0.0, false)
	stage.render_run(survivor)
	_check(survivor.finished and daylight.snowstorm == 0.0 and not stage.snowfall.visible,
		"La tempête cesse lorsqu’aucun bus ne poursuit le combat.")


func _test_spider_night(stage: Stage) -> void:
	var run := Run.new()
	var daylight := stage.daylight
	for seed_value in 96:
		run.start(seed_value)
		run.lap = Run.SPIDER_BOSS_LAP
		run.lap_progress = 0.25
		run.time = 144.0
		daylight.sample(run)
		if daylight.storm > 0.4:
			break
	var regular_period := run.period
	var regular_night := daylight.night
	var regular_storm := daylight.storm
	_check(regular_storm > 0.4, "Le cycle ordinaire du tour de l’araignée peut être orageux.")

	var announced_period: Array[String] = []
	var record_period := func(kind, _points):
		if kind == "lap":
			announced_period.append(run.period)
	run.event_happened.connect(record_period)
	run.lap -= 1
	run.road_z = Run.Road.z_for_lap(Run.SPIDER_BOSS_LAP) + 0.1
	run._update_lap()
	run.event_happened.disconnect(record_period)
	_check(announced_period == [regular_period] and run.boss == null and run.toll != null,
		"Le péage du tour 40 se traverse avec le ciel courant.")
	if run.toll == null:
		return
	var before_toll_time := run.time
	run.road_z = run.toll.z + Run.Toll.FORK_FROM - 2.0
	run.objects.clear()
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	for _frame in 600:
		if run.boss != null:
			break
		run.world_heading = atan(Run.Road.road_slope(run.road_z))
		run.step(1.0 / 60.0, -1.0 if not run.toll.sides.has(0) else 0.0, false)
	_check(run.phase == "boss_intro" and run.period == "Nuit", "La nuit claire commence à l’entrée de l’araignée.")
	if run.boss == null:
		return
	run.lap_progress = 0.25
	for phase: String in ["boss_intro", "boss_dialogue", "driving", "boss_outro"]:
		run.phase = phase
		stage.render_run(run)
		_check(run.period == "Nuit" and daylight.night == 1.0 and daylight.storm == 0.0
			and daylight.sky_paint.get_shader_parameter("show_clouds") == false and not stage.rain.visible
			and daylight.sky_paint.get_shader_parameter("flash") == 0.0 and not daylight.cloud_shadows.visible
			and daylight.sky_paint.get_shader_parameter("panorama_weights") == Vector4.ZERO,
			"L’arène de l’araignée reste en nuit claire pendant %s." % phase)
	run.lap += 4
	run.lap_progress = 0.9
	daylight.sample(run)
	_check(daylight.night == 1.0 and daylight.storm == 0.0 and run.period == "Nuit",
		"La nuit du boss se prolonge au-delà du tour d’arrivée.")
	run.lap = Run.SPIDER_BOSS_LAP
	run.lap_progress = 0.25
	run._finish_boss_outro()
	run.time = before_toll_time
	daylight.sample(run)
	_check(run.period == regular_period and is_equal_approx(daylight.night, regular_night)
		and is_equal_approx(daylight.storm, regular_storm)
		and daylight.sky_paint.get_shader_parameter("show_clouds") == true, "Le ciel du parcours reprend après le combat.")


func _test_alpin_wheels() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.set_coach("alpin")
	root.add_child(stage)
	var run := Run.new(false, false)
	run.start(27)
	run.speed = 72.0
	_check(stage.wheels.size() == 4, "L’Alpin possède quatre roues indépendantes.")
	for tread: PackedVector3Array in stage._treads:
		_check(tread.size() == 32, "Les deux bords du pneu à seize facettes sont au rayon de roulement.")
	for sample: Vector2 in [Vector2(0, 0), Vector2(PI / 2, 1), Vector2(PI, -1), Vector2(TAU, 0)]:
		run.road_z = 0.46 * sample.x
		run.steer = sample.y
		stage.render_run(run)
		# La suspension ne déplace les pivots que verticalement.
		var pivots := [Vector2(-1.16, -1.54), Vector2(1.16, -1.54), Vector2(-1.16, 1.55), Vector2(1.16, 1.55)]
		for wheel in stage.wheels:
			pivots.erase(Vector2(wheel.position.x, wheel.position.z))
			var yaw := -0.14 * run.steer if wheel.position.z < 0.0 else 0.0
			var expected := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -sample.x)
			_check(wheel.basis.is_equal_approx(expected), "Les roues de l’Alpin roulent et seul l’avant braque.")
		_check(pivots.is_empty(), "Les quatre roues de l’Alpin conservent leurs pivots en virage.")
	stage.free()


func _test_coach_lights(coach_id: String) -> void:
	var run := Run.new()
	run.start(27)
	var road := RoadView.new()
	root.add_child(road)
	road.set_coach(coach_id)
	road.render_run(run)
	var body: StandardMaterial3D = road._stage.coach.get_child(0).get_active_material(0)
	var day_material := body.transparency
	var caster: MeshInstance3D = road._stage._shadow_casters[0]
	var lamp := road._stage.lamps[0]
	var rear: StandardMaterial3D
	var glass: StandardMaterial3D
	for source: StandardMaterial3D in road._stage.paints:
		if source.get_meta("glass_layer", -1) == 1:
			glass = road._stage.paints[source]
		if source.get_meta("lens", 0) == 2:
			rear = road._stage.paints[source]
	var day_sky := glass.emission if glass else Color.BLACK
	var day_energy := glass.emission_energy_multiplier if glass else 0.0
	_check(day_energy > 0.0 and day_sky == road._stage.daylight.glass_colors[1], "La vitre reprend la teinte du ciel")
	_check(rear != null, "La flotte sépare les feux arrière des phares")
	if rear != null:
		run.braking = true
		road.render_run(run)
		_check(rear.emission_energy_multiplier > 1.0, "Le feu stop fonctionne au soleil")
		run.braking = false
		road.render_run(run)
		_check(is_zero_approx(rear.emission_energy_multiplier), "Relâcher le frein éteint le feu stop")
	_check(lamp.is_visible_in_tree() and is_zero_approx(lamp.light_energy), "Phare préparé et éteint en journée")
	run.rocket_grace = 0.6
	road.render_run(run)
	_check(body.albedo_color.a < 0.99 and body.transparency == day_material and caster.visible,
		"La fin de propulsion fait clignoter le bus avec le matériau déjà dessiné")
	run.rocket_grace = 0.0
	run.active_bonus = "ghost"
	road.render_run(run)
	_check(body.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and is_equal_approx(body.albedo_color.a, 0.50)
		and not caster.visible and not road._stage._contact.visible, "Le fantôme conserve sa carrosserie translucide sans ombre portée")
	run.active_bonus = ""
	run.time = 0.85 * Run.LIGHT_CYCLE_SECONDS - Run.LIGHT_NOON_SECONDS
	road.render_run(run)
	_check(glass and glass.emission_energy_multiplier < day_energy and glass.emission != day_sky,
		"La nuit modifie et atténue le reflet du vitrage")
	_check(lamp.is_visible_in_tree() and lamp.light_energy > 0.0 and body.transparency == day_material and caster.visible,
		"Le passage à la nuit allume le même phare et le bus retrouve son ombre après le bonus")
	road.free()

func _test_toll_lights() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new()
	run.start_level_test(7, 4)
	run.road_z = run.toll.z + Run.Toll.FORK_FROM - 2.0
	run.world_heading = atan(Run.Road.road_slope(run.road_z))
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	run.objects.clear()
	run.set_lighting_hour(13.0)
	road.render_run(run)
	var plaza := road._toll_plaza
	var dots := plaza._difficulty_display.multimesh
	var dots_before := dots.instance_count
	_check(plaza.visible and plaza._displayed_difficulty == 10 and dots_before > 0,
		"Le panneau orange affiche 10 % à l’approche du premier péage.")
	var board := plaza._difficulty_board
	var board_z := run.road_z - board.global_position.z
	var median_top := Run.Toll.MEDIAN_HEIGHT + Terrain.ground_bend(board.global_position, road._stage.camera)
	_check(is_equal_approx(board.global_position.y, median_top) and absf(board.global_position.x - Run.road_x(board_z)) < 0.10
		and board_z < run.toll.z and plaza._difficulty_display.global_position.y < median_top + 2.5,
		"Le panneau repose au milieu du terre-plein, avant les barrières.")
	var porch := plaza._night_lamps.keys()[0] as OmniLight3D
	var blue := plaza._lane_glows[0]
	var day_glow := blue.light_energy
	_check(day_glow > 0.0 and not porch.visible, "Les panneaux restent allumés en journée et les luminaires s'éteignent.")
	run.set_lighting_hour(0.0)
	road.render_run(run)
	var bright := plaza._difficulty_paint.albedo_color
	var orange_glow := plaza._difficulty_glow.light_energy
	_check(porch.visible and porch.light_energy > 0.0 and blue.light_energy > day_glow
		and plaza._lane_glows[1].visible and orange_glow > 0.0,
		"Les cabines et les trois panneaux éclairent le péage la nuit.")
	run.time = 0.75
	run.set_lighting_hour(0.0)
	road.render_run(run)
	_check(plaza._difficulty_paint.albedo_color != bright and plaza._difficulty_glow.light_energy < orange_glow,
		"Le clignotement du panneau orange module aussi sa lumière sur la route.")
	var dim := plaza._difficulty_paint.albedo_color.srgb_to_linear().get_luminance()
	var background := Color("#111419").srgb_to_linear().get_luminance()
	_check((dim + 0.05) / (background + 0.05) > 5.0,
		"Les chiffres restent contrastés au creux du clignotement.")
	road.set_reduced_motion(true)
	road.render_run(run)
	_check(plaza._difficulty_paint.albedo_color == bright and is_equal_approx(plaza._difficulty_glow.light_energy, orange_glow),
		"Le panneau garde un éclat stable avec les animations réduites.")
	for _frame in 450:
		run.step(1.0 / 60.0, 1.0 if not run.toll.sides.has(0) else 0.0, false)
		if run.toll.paid:
			break
	road.render_run(run)
	_check(run.difficulty_percent == 20 and plaza._displayed_difficulty == 20 and dots.instance_count != dots_before,
		"Le nombre affiché se met à jour au franchissement de la barrière.")
	run._difficulty_percent = 1250
	road.render_run(run)
	_check(plaza._displayed_difficulty == 1250 and plaza._difficulty_display.scale.x < 1.0,
		"Les grands pourcentages restent dans le cadre du panneau.")
	road.free()


func _test_roadside_lamps() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new(false, false)
	run.start(27)
	run.set_route(["city"])
	run.road_z = 356.0
	run.phase = "driving"
	run.set_lighting_hour(0.0)
	var lamps := road._roadside_lights
	for detail in [0, 3]:
		road.set_detail(detail)
		road.render_run(run)
		var count := 0
		for lamp: OmniLight3D in lamps.get_children():
			if lamp.is_visible_in_tree() and lamp.light_energy > 0.0:
				count += 1
		_check(count > 0 and count <= mini(5, 2 + detail), "Budget des lampadaires actifs au niveau %d" % detail)
		var street := false
		var left := false
		var right := false
		for i in lamps.reflection_count:
			var source := lamps.reflections[i]
			var depth := road._stage.camera.global_position.z - source.z
			if depth > 75.0:
				_check(depth < 130.0 and absf(source.w) > 0.0 and absf(source.w) < 1.0,
					"Les halos lointains se fondent progressivement dans la nuit.")
				street = street or source.w < 0.0
				left = left or (source.w > 0.0 and source.y < 0.0)
				right = right or (source.w > 0.0 and source.y > 0.0)
		_check(street and left and right and lamps.reflection_count > lamps.MAX_LIGHTS,
			"Les lampadaires et les deux côtés du boulevard restent éclairés au-delà de 75 m au niveau %d." % detail)
	run.set_lighting_hour(12)
	road.render_run(run)
	_check(not lamps.visible and lamps.reflection_count == 0, "Les lampadaires et leurs reflets s’éteignent à midi")
	run.start(27)
	run.set_route(["desert"])
	run.road_z = 356.0
	run.set_lighting_hour(0)
	road.render_run(run)
	_check(lamps.reflection_count == 0, "Les halos de la ville disparaissent dans le désert.")
	for lamp: OmniLight3D in lamps.get_children():
		_check(not lamp.is_visible_in_tree(), "Recharger le désert libère les sources de la ville")
	road.free()

func _test_rear_visibility() -> void:
	var viewport := SubViewport.new()
	root.add_child(viewport)
	var road := RoadView.new()
	viewport.add_child(road)
	var run := Run.new()
	for sample: Vector3i in [Vector3i(1280, 720, 6), Vector3i(660, 2000, 28)]:
		viewport.size = Vector2i(sample.x, sample.y)
		run.start(27)
		run.depth_offset = Run.SOLO_DEPTH_OFFSET
		run.road_z = Run.Road.z_at_distance(160.0 + run.depth_offset)
		var ramp := {"id": -1, "type": "ramp", "z": -float(sample.z), "lane": 0.0, "passed": true}
		var mark := {"id": -2, "type": "boss_bicycle", "z": ramp.z, "lane": 0.0, "passed": true}
		run.objects.assign([ramp, mark])
		var bus := run._traffic.add_vehicle("bus", -1, 0.0, ramp.z)
		run._check_objects(0.0)
		run._traffic.advance(run, 0.0, 0.0, false)
		road.render_run(run)
		var camera := road._stage.camera
		road._boss_view._render_road_marks(run, camera, true)
		var prop: MeshInstance3D = road._visible_props.get(ramp.id)
		_check(prop != null and camera.is_position_in_frustum(prop.position + Vector3.UP * 0.45),
			"Le tremplin reste visible derrière le bus en %d × %d" % [sample.x, sample.y])
		_check(road._boss_view._marks.has(mark.id) and road._traffic._vehicles.has(bus.id),
			"Le marquage de boss et le trafic restent disponibles au même endroit")

		var beyond_view := run.course_z() - run.road_z - Run.Road.REAR_VISIBILITY_METRES - 1.0
		ramp.z = beyond_view
		mark.z = beyond_view
		bus.z = beyond_view
		run._check_objects(0.0)
		run._traffic.advance(run, 0.0, 0.0, false)
		road.render_run(run)
		_check(run.objects.is_empty() and run.traffic.is_empty() and road._visible_props.is_empty()
			and road._boss_view._marks.is_empty() and road._traffic._vehicles.is_empty(),
			"Les objets et véhicules sont retirés au-delà de la marge arrière")
	viewport.free()

func _test_spell_pickup() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.set_coach("lagon")
	root.add_child(stage)
	var run := Run.new()
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	stage.render_run(run)
	var stack := stage._spell_stack
	var ring := stack._bases[0].material_override as ShaderMaterial
	_check(not stack.visible, "Les socles disparaissent quand le bus ne porte aucun pouvoir.")
	run._add_object(run.lane_x, 0.2, "snowflake")
	run.step(1.0 / 60.0, 0.0, false)
	stage.render_run(run)
	_check_roof_slots(stage, run)
	_check(run.spell_queue == ["snowflake"] and is_zero_approx(ring.get_shader_parameter("fill")),
		"Le premier ramassage révèle le premier socle et commence à éclairer son anneau.")
	run.time += 0.16
	stage.render_run(run)
	var filling: float = ring.get_shader_parameter("fill")
	_check(filling > 0.0 and filling < 1.0, "L’anneau s’éclaire progressivement.")
	stage.render_run(run)
	_check(is_equal_approx(filling, ring.get_shader_parameter("fill")), "Le remplissage suit le temps de course.")
	stage.reduced_motion = true
	run.spell_queue.append_array(["alien", "balloon"])
	stage.render_run(run)
	_check_roof_slots(stage, run)
	_check(is_equal_approx(ring.get_shader_parameter("fill"), 1.0),
		"Le socle s’allume immédiatement en animations réduites.")
	stage.free()


func _test_roof_spells() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.reduced_motion = true
	root.add_child(stage)
	var run := Run.new(false, false)
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {"capacity": 2, "direct": 1})
	stage.render_run(run)
	var stack := stage._spell_stack
	var slots: Array = stage.model.get("spellSlots", [])
	_check(slots.size() == 3 and not stack.visible, "L’Alpin démarre sans socle visible.")
	if slots.size() != 3:
		stage.free()
		return
	_check(stage._coach_parts[0].mesh.get_aabb().end.y < slots[0].y,
		"Le maillage de l’Alpin ne porte aucun socle permanent.")
	for kind: String in ["alien", "snowflake", "balloon"]:
		_check(run.store_spell(kind), "Mise en réserve du sort %s." % kind)
		stage.render_run(run)
		_check_roof_slots(stage, run)
	_check(run.release_spell(1), "Lancement direct du flocon.")
	run.time += Run.SNOWPLOW_SECONDS * 0.5
	stage.render_run(run)
	var ring := stack._bases[0].material_override as ShaderMaterial
	_check(stack._icons[0].mesh == Props.ROAD_ITEMS.spell_icon("snowflake")
		and is_equal_approx(ring.get_shader_parameter("elapsed"), 0.5),
		"Le flocon passe à l’avant et l’anneau indique la moitié de sa durée.")
	# Rejouer les trois fins de sort, puis attendre la fin de chaque décalage.
	stage.reduced_motion = false
	run.active_spell = ""
	while not run.spell_queue.is_empty():
		run.spell_queue.pop_front()
		run.spell_completed += 1
		stage.render_run(run)
		run.time += Stage.SpellStack.SHIFT_SECONDS * 0.5
		stage.render_run(run)
		_check_roof_slots(stage, run, true)
		if run.spell_queue.size() == 2:
			_check(stack._bases[1].position.z - stack._bases[0].position.z > slots[0].z - slots[1].z,
				"Le premier socle prend de l’avance pour laisser les deux sorts lisibles.")
		run.time += Stage.SpellStack.SHIFT_SECONDS
		stage.render_run(run)
		_check_roof_slots(stage, run)
	# Ramasser un pouvoir à l’instant où un autre expire ne doit pas superposer les socles.
	run.store_spell("alien")
	run.store_spell("balloon")
	stage.render_run(run)
	run.spell_queue.pop_front()
	run.spell_completed += 1
	run.store_spell("snowflake")
	stage.render_run(run)
	_check_roof_slots(stage, run)
	for model: Dictionary in Stage.MODELS.get_meta("fleet"):
		stage.set_coach(model.id)
		run.start(23)
		stage.render_run(run)
		_check_roof_slots(stage, run)
		for kind: String in ["alien", "snowflake", "balloon"]:
			_check(run.store_spell(kind), "%s — ramassage de %s." % [model.id, kind])
			stage.render_run(run)
			_check_roof_slots(stage, run)
		if stage.trailer_body:
			# Le virage déplace le dernier socle, les deux autres restent sur la motrice.
			run.world_heading += 0.26
			stage.render_run(run)
			_check(not is_zero_approx(stage._hinge.rotation.y), "La remorque de La Mue pivote.")
			_check_roof_slots(stage, run)
		run.spell_queue.pop_front()
		run.spell_completed += 1
		stage.render_run(run)
		run.time += Stage.SpellStack.SHIFT_SECONDS * 0.5
		stage.render_run(run)
		_check_roof_slots(stage, run, true)
	stage.free()


func _check_roof_slots(stage: Stage, run: Run, shifting := false) -> void:
	var stack := stage._spell_stack
	for i in Run.MAX_SPELL_CAPACITY:
		var occupied := i < run.spell_queue.size()
		var base := stack._bases[i]
		var icon := stack._icons[i]
		_check(icon.is_visible_in_tree() == occupied
			and base.is_visible_in_tree() == occupied, "Chaque pouvoir a son socle et chaque place vide disparaît.")
		if not occupied:
			continue
		var centre := icon.transform * icon.mesh.get_aabb().get_center()
		var bounds := base.transform * base.mesh.get_aabb()
		_check(icon.mesh == Props.ROAD_ITEMS.spell_icon(run.spell_queue[i]) and centre.y > bounds.end.y
			and Vector2(centre.x, centre.z).is_equal_approx(Vector2(base.position.x, base.position.z)),
			"Le pouvoir %d reste centré sur son socle pendant le décalage." % (i + 1))
		var slot: Dictionary = stage.model.spellSlots[i]
		if shifting:
			var previous: Dictionary = stage.model.spellSlots[i + 1]
			_check(-slot.z < base.position.z and base.position.z < -previous.z,
				"Le socle avance avec son sort entre deux positions de la galerie.")
			if previous.has("lift"):
				_check(bounds.end.y > maxf(slot.y, previous.y),
					"%s — le socle franchit les accessoires du toit." % stage.coach_id)
		else:
			var size := Vector3(2 * slot.radius, Stage.SpellStack.BASE_HEIGHT, 2 * slot.radius)
			var body := stage.trailer_body if i == 2 and stage.trailer_body else stage.coach
			var expected := body.to_global(Vector3(slot.x, slot.y, -slot.z))
			_check(bounds.size.is_equal_approx(size)
				and stack.to_global(Vector3(base.position.x, bounds.end.y, base.position.z)).distance_to(expected) < 0.0001,
				"%s — position et dimensions du socle %d sur le toit." % [stage.coach_id, i + 1])


func _test_balloon_flight() -> void:
	var race := CoopRun.new()
	race.start(27)
	var driver := race.players[0]
	var partner := race.players[1]
	driver.objects.clear()
	driver.traffic.clear()
	driver._next_road_item_z = INF
	driver._traffic._next_spawn = INF
	var road := RoadView.new()
	root.add_child(road)
	road.set_detail(0)
	road.set_partner(partner, "licorne")
	var stage := road._partner_stage
	var fx := stage._balloon_fx
	var neutral: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	partner.spell_queue.append("balloon")
	road.render_run(driver)
	_check(not fx.visible, "Le ballon en réserve attend son activation.")
	race.step(0.1, neutral, 2)
	road.render_run(driver)
	var growing := fx._balloons.visible_instance_count
	for tick in 6:
		race.step(0.1, neutral)
	road.render_run(driver)
	_check(fx.is_visible_in_tree() and not road._stage._balloon_fx.visible and growing > 0 and growing < 7
		and fx._balloons.visible_instance_count == 7 and fx._strings.visible_instance_count == 7,
		"Les ballons apparaissent un à un et restent attachés au toit de J2 seul.")
	_check(road._stage.camera.is_position_in_frustum(road._partner_label.global_position)
		and road._partner_label.global_position.y > fx.global_position.y + 3.3,
		"Le repère de J2 reste visible au-dessus des ballons.")
	for remaining in range(6, 0, -1):
		for tick in 4:
			race.step(0.1, neutral)
		road.render_run(driver)
		_check(fx._balloons.visible_instance_count == remaining and fx._strings.visible_instance_count == remaining
			and fx._fragments.visible_instance_count == fx.FRAGMENTS and partner.jump_height == Run.BALLOON_HEIGHT,
			"Le bus garde son altitude à %.1f s de vol (%d/7 ballons)." % [partner.balloon_elapsed, remaining])
	road.set_reduced_motion(true)
	road.render_run(driver)
	_check(fx._balloons.visible_instance_count == 1 and fx._strings.visible_instance_count == 1
		and fx._fragments.visible_instance_count == 0,
		"En animations réduites, le dernier ballon reste visible sans confettis.")
	road.set_reduced_motion(false)
	for tick in roundi((Run.BALLOON_BURST_AT - partner.balloon_elapsed) / 0.1):
		race.step(0.1, neutral)
	race.step(0.05, neutral)
	road.render_run(driver)
	_check(fx._balloons.visible_instance_count == 0 and fx._strings.visible_instance_count == 0
		and fx._fragments.visible_instance_count == fx.FRAGMENTS and partner.jump_height < Run.BALLOON_HEIGHT,
		"Le dernier ballon éclate au début de la chute.")
	road.set_reduced_motion(true)
	road.render_run(driver)
	_check(fx._fragments.visible_instance_count == 0, "Les animations réduites masquent les confettis.")
	road.set_reduced_motion(false)
	race.step(0.2, neutral)
	race.step(Run.BALLOON_TOUCHDOWN - partner.balloon_elapsed, neutral)
	road.render_run(driver)
	_check(not fx.visible and stage.coach.scale.y < 0.9 and is_zero_approx(partner.jump_height),
		"La suspension se comprime au premier contact avec la route.")
	race.step(0.1, neutral)
	_check(partner.jump_height > 0.5, "Le bus rebondit une fois après la chute.")
	race.step(0.11, neutral)
	road.render_run(driver)
	_check(partner.jump_height == 0.0 and stage.coach.scale == Vector3.ONE and not fx.visible,
		"À la fin du pouvoir le bus a retrouvé son assiette et ses dimensions.")
	road.free()


func _test_projectile_reuse() -> void:
	var race := CoopRun.new()
	race.start(27)
	var road := RoadView.new()
	root.add_child(road)
	var spells := road._attack_spells
	var first := spells._eagles[0]
	var second := spells._eagles[1]
	var camera := road._stage.camera
	for player in race.players:
		player.store_spell(Run.AttackSpell.EAGLE)
		_check(player.release_spell(), "Lancement simultané des deux aigles")
		player.attack_spell.age = 0.03
	var driver := race.camera_run()
	spells.render_run(driver, camera, false, false)
	_check(first != second and first.visible and second.visible and first.get_node("LeftWing").rotation.z != 0.0,
		"Les deux aigles ont chacun leur pose")
	spells.render_run(driver, camera, false, true)
	_check(first.get_node("LeftWing").rotation.z == 0.0, "Les animations réduites remettent les ailes à plat")
	for player in race.players:
		player._clear_spells()
	spells.render_run(driver, camera, false, false)
	_check(not first.visible and not second.visible, "Les projectiles sont rangés à la fin du vol")
	driver.store_spell(Run.AttackSpell.EAGLE)
	driver.release_spell()
	spells.render_run(driver, camera, false, false)
	_check(first.visible and not second.visible and first == spells._eagles[0], "Le lancement suivant réutilise le premier aigle")

	for player in race.players:
		player._clear_spells()
		player.attack_spell = Run.AttackSpell.new(Run.Surfer.BALL, player)
		player.attack_spell.advance(driver, player, 0.1)
	spells.render_run(driver, camera, false, false)
	var ball := spells._balls[0] as MeshInstance3D
	var other := spells._balls[1] as MeshInstance3D
	_check(ball.visible and other.visible and not first.visible and not second.visible
		and ball.mesh == spells.SurferBall.projectile() and other.mesh == ball.mesh
		and ball.position.x < other.position.x, "Chaque pilote lance son ballon de plage dans sa voie.")
	var spinning := ball.transform
	spells.render_run(driver, camera, false, true)
	_check(ball.position.is_equal_approx(spinning.origin) and not ball.basis.is_equal_approx(spinning.basis),
		"Les animations réduites conservent le rebond sans faire tourner le ballon.")
	driver._clear_spells()
	spells.render_run(driver, camera, false, false)
	_check(not ball.visible and other.visible, "Le ballon de J2 reste visible après la fin du tir de J1.")
	spells.render_run(driver, camera, true, false)
	_check(not other.visible, "Les ballons en vol sont masqués au garage.")
	road.free()


func _test_coop_snowplow() -> void:
	var race := CoopRun.new()
	var road := RoadView.new()
	root.add_child(road)
	road.set_detail(0)
	var commands: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	for player in 2:
		race.start(27)
		var driver := race.camera_run()
		var partner := race.players[1]
		partner.depth_offset = 8.0
		partner.road_z = partner._road_z_at_course(driver.course_z())
		road.set_partner(partner, "lagon")
		var collector := race.players[player]
		var offset := collector.road_z - driver.road_z
		var flake := {"id": -1, "type": "snowflake", "z": offset + 0.1, "lane": collector.lane_x, "passed": false}
		var cone := {"id": -2, "type": "cone", "z": offset + 14.0, "lane": collector.lane_x - 0.5, "passed": false}
		driver.objects.assign([flake, cone])
		driver._next_road_item_z = INF
		driver._traffic._next_spawn = INF
		var car := driver._traffic.add_vehicle("car", 1, collector.lane_x + 0.5, offset + 17.0)
		car.speed = 0.0
		race.step(1.0 / 60.0, commands)
		var label := "Flocon déclenché par J%d" % (player + 1)
		_check(collector.spell_queue == ["snowflake"] and collector.snowplow.is_empty(),
			"Le flocon attend dans la file du joueur qui le ramasse.")
		_check(collector.release_spell(), label)
		_check(race.camera_run() == driver and not collector.snowplow.is_empty(), label + " avec la même caméra")
		road.render_run(driver)
		var truck := road._snowplow
		_check(truck.visible and road._visible_props.has(cone.id) and road._traffic._vehicles.has(car.id),
			label + " rend le camion, le cône et la voiture à déblayer")
		var start := Run.Road.metres_at_z(driver.road_z - truck.position.z)
		var lane := collector.lane_x
		for frame in 3:
			race.step(0.2, commands)
		road.render_run(driver)
		var z := driver.road_z - truck.position.z
		_check(truck.visible and is_equal_approx(Run.Road.metres_at_z(z) - start, 30.0),
			label + " fait avancer le camion de 30 m dans le repère commun")
		_check(is_equal_approx(truck.position.x, Run.road_x(z) + lane * Run.LANE_WIDTH)
			and is_equal_approx(truck.basis.x.length() * Run.Road.ROAD_HALF_WIDTH, Run.LANE_WIDTH),
			label + " centre la lame de deux voies sur le lanceur même sur une route à cinq voies")
		var cone_node: MeshInstance3D = road._visible_props.get(cone.id)
		var car_node: MeshInstance3D = road._traffic._vehicles.get(car.id)
		_check(cone_node != null and cone_node.position.y > 0.0 and car_node != null and car_node.position.y > 0.0,
			label + " projette les objets et le trafic après le passage de la lame")
	road.free()

func _test_shoulder_vibration() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var race := CoopRun.new()
	race.start(41)
	var first := race.players[0]
	road.set_partner(race.players[1], "lagon")
	for edge_index in 2:
		var edge := race.players[edge_index]
		var other := race.players[1 - edge_index]
		var inside_stage: Stage = road._partner_stage if edge_index == 0 else road._stage
		var outside_stage: Stage = road._stage if edge_index == 0 else road._partner_stage
		edge.lane_x = 2.85
		other.lane_x = 0.0
		edge.time = 0.21
		other.time = edge.time
		edge._update_wheel_contact()
		other._update_wheel_contact()
		var contact := edge.shoulder_contact
		_check(contact > 0.0 and other.shoulder_contact == 0.0, "Les deux bus sont de part et d’autre du bord de la chaussée.")
		edge.shoulder_contact = 0.0
		road.render_run(first)
		var calm := inside_stage.coach.transform
		var outside_calm := outside_stage.coach.transform
		var camera_pose: Transform3D = road._stage.camera.transform
		edge.shoulder_contact = contact
		road.render_run(first)
		var vibrating := inside_stage.coach.transform
		_check(not vibrating.is_equal_approx(calm) and not outside_stage.coach.transform.is_equal_approx(outside_calm),
			"Les carrosseries vibrent quand J%d mord sur l’accotement." % (edge_index + 1))
		road.render_run(first)
		_check(inside_stage.coach.transform.is_equal_approx(vibrating), "La vibration se fige avec le temps de course.")
		first.time += 1.0 / 60.0
		race.players[1].time = first.time
		road.render_run(first)
		_check(not inside_stage.coach.transform.is_equal_approx(vibrating)
			and road._stage.camera.transform.is_equal_approx(camera_pose), "La caisse vibre et la caméra reste stable.")
		road.set_reduced_motion(true)
		road.render_run(first)
		_check(inside_stage.coach.transform.is_equal_approx(calm), "Les mouvements réduits coupent la vibration.")
		road.set_reduced_motion(false)
		other.jump_height = 0.75
		road.render_run(first)
		var airborne := inside_stage.coach.transform
		edge.shoulder_contact = 0.0
		road.render_run(first)
		_check(inside_stage.coach.transform.is_equal_approx(airborne), "Le bus en l’air ne vibre pas sur l’accotement.")
		other.jump_height = 0.0
	road.clear_partner()
	var solo := Run.new()
	solo.start(41)
	solo.lane_x = 1.85
	solo._update_wheel_contact()
	road.render_run(solo)
	var solo_first: Transform3D = road._stage.coach.transform
	solo.time += 1.0 / 60.0
	road.render_run(solo)
	_check(solo.shoulder_contact > 0.0 and not road._stage.coach.transform.is_equal_approx(solo_first),
		"Le bus solo vibre quand ses pneus mordent sur l’accotement.")
	road.render_run(solo, true)
	var showroom: Transform3D = road._stage.coach.transform
	solo.time += 1.0 / 60.0
	road.render_run(solo, true)
	_check(road._stage.coach.transform.is_equal_approx(showroom), "La caisse reste stable au garage.")
	road.free()


func _test_pickup_emission() -> void:
	var props := Props.new()
	var boost := props.make_prop("boost")
	var repair := props.make_prop("repair")
	var boost_paint: ShaderMaterial = boost.get_active_material(0)
	var repair_paint: ShaderMaterial = repair.get_active_material(0)
	for night: float in [0.0, 0.5, 1.0, 0.0]:
		props.set_night(night)
		_check(boost_paint.get_shader_parameter(&"emission_strength") == 1.0,
			"L’éclair reste émissif pendant tout le cycle jour-nuit")
		_check(repair_paint.get_shader_parameter(&"emission_strength") == night,
			"La trousse conserve son émission nocturne")
	boost.free()
	repair.free()


func _test_coop_pickup_effects() -> void:
	var race := CoopRun.new()
	var road := RoadView.new()
	root.add_child(road)
	road.set_detail(0)
	var commands: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	var frame := 1.0 / 60.0
	for kind: String in Run.LOOT_WEIGHTS:
		race.start(27)
		var driver := race.camera_run()
		var partner := race.players[1]
		partner.depth_offset = Run.MAX_DEPTH_OFFSET if kind == "alien" else 10.0
		partner.road_z = partner._road_z_at_course(driver.course_z())
		if kind == "alien":
			driver.lane_x = -2.0
			partner.lane_x = 2.0
		road.set_partner(partner, "lagon")
		var pickup := {"id": -1, "type": kind, "z": partner.road_z - driver.road_z + 0.1,
			"lane": partner.lane_x, "passed": false}
		driver.objects.assign([pickup])
		driver._next_road_item_z = INF
		driver._traffic._next_spawn = INF
		road.render_run(driver)
		var prop: MeshInstance3D = road._visible_props.get(pickup.id)
		_check(prop != null and prop.mesh != null, "Le modèle de %s est rendu avant le ramassage" % kind)
		race.step(frame, commands)
		if kind == "alien":
			_check(partner.release_spell(), "J2 lance le transport avec sa commande de pouvoir")
			var ship := road._alien_view
			for ride_phase: String in ["lift", "drop"]:
				for tick in 250:
					var reached_phase: bool = driver.alien_ride.get("phase") == ride_phase
					if reached_phase and driver.jump_height >= 2.0 and driver.jump_height <= 4.5 \
							and driver.alien_ride.get("beam", 0.0) > 0.5:
						break
					race.step(0.2 if ride_phase == "drop" and not reached_phase else frame, commands)
				road.render_run(driver)
				var driver_target := ship._tractor._column.position
				var partner_target := ship._partner_tractor._column.position
				var driver_ground := ship._tractor._pad.position
				var partner_ground := ship._partner_tractor._pad.position
				_check(driver.alien_ride.get("phase") == ride_phase and ship._bonus_ship.visible
					and ship._tractor.visible and ship._partner_tractor.visible
					and is_equal_approx(driver_target.x, road._stage.coach.position.x)
					and is_equal_approx(partner_target.x, road._partner_stage.coach.position.x)
					and is_equal_approx(driver_target.z, 0.0)
					and is_equal_approx(partner_target.z, driver.road_z - partner.road_z)
					and is_equal_approx(driver_ground.z, driver_target.z)
					and is_equal_approx(partner_ground.z, partner_target.z)
					and is_equal_approx(driver_target.y - driver_ground.y,
						driver.jump_height + ship.TRACTOR_BODY_FRACTION * road._stage.model.height)
					and is_equal_approx(partner_target.y - partner_ground.y,
						partner.jump_height + ship.TRACTOR_BODY_FRACTION * road._partner_stage.model.height),
					"La soucoupe vise la caisse de chaque bus pendant %s et garde les motifs au sol" % ride_phase)
			road.render_run(driver, true)
			_check(not ship._tractor.visible and not ship._partner_tractor.visible,
				"Les deux rayons disparaissent en revenant au garage")
			continue
		if kind == "rocket":
			_check(partner.release_spell(), "J2 lance la fusée")
		road.render_run(driver)
		var effects := road._partner_effects
		var stage := road._partner_stage
		_check(not road._visible_props.has(pickup.id), "%s disparaît après le ramassage de J2" % kind)
		if kind != "rocket":
			var ring_kind := "repairHalo" if kind in ["repair", "shield", "bumper", "shock_absorber"] else "boostHalo"
			var rings: Array = effects._parts.get(ring_kind, [])
			_check(not rings.is_empty() and rings[0].visible
				and is_equal_approx(rings[0].global_position.z, stage.coach.global_position.z),
				"L’anneau de %s suit J2 dans la profondeur" % kind)
		match kind:
			"boost":
				_check(effects._sparks.visible, "Le turbo émet des étincelles derrière J2")
			"rocket":
				_check(effects._motor.visible and effects._plume.visible, "La fusée et sa flamme se montent sur J2")
			"spring":
				_check(partner.spring_ready and not is_equal_approx(stage.coach.scale.y, 1.0),
					"Le ressort prêt anime la suspension de J2")
			"shock_absorber":
				_check(is_equal_approx(stage.coach.scale.y, 0.66), "L’amortisseur abaisse la suspension de J2")
			"ghost":
				_check(is_equal_approx(stage.opacity, 0.50), "Le fantôme rend le bus de J2 translucide")
			"shield":
				var shield := effects._shield
				_check(shield._panel.visible, "Le bouclier se déploie devant J2")
				driver.objects.append({"id": -2, "type": "barrier", "z": partner.road_z - driver.road_z + 0.1,
					"lane": partner.lane_x, "passed": false})
				race.step(frame, commands)
				road.render_run(driver)
				_check(not shield._panel.visible and shield._burst.visible
					and absf(shield._burst.global_position.z - stage.coach.global_position.z) < 4.0,
					"Le bouclier se brise devant J2, à sa profondeur dans la scène")
	road.free()


func _test_boost_sparks(fx: Effects, coach: Node3D, color: Callable) -> void:
	var run := Run.new()
	run.start(27)
	var frame := 1.0 / 60.0
	var paint := fx._sparks.material_override as ShaderMaterial
	run.objects.clear()
	run.objects.append({"id": -1, "type": "boost", "z": 0.0, "lane": run.lane_x, "passed": false})
	run.step(frame, 0, false)
	fx.render_run(run, coach, MODEL, color)
	_check(run.boost > 0.0 and fx._sparks.visible, "L'éclair déclenche les étincelles dès la collecte")
	var clock: float = paint.get_shader_parameter("spark_clock")
	var paused_births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	await process_frame
	fx.render_run(run, coach, MODEL, color)
	_check(fx._sparks.visible and is_equal_approx(paint.get_shader_parameter("spark_clock"), clock)
		and paint.get_shader_parameter("spark_birth") == paused_births,
		"Les jets restent figés quand la course est en pause")
	var continuous := true
	for tick in ceili(run.boost / frame) + 1:
		run.objects.clear()
		run.step(frame, 0, false)
		fx.render_run(run, coach, MODEL, color)
		if run.boost <= 0.0:
			break
		continuous = continuous and fx._sparks.visible and is_equal_approx(paint.get_shader_parameter("spark_clock"), run.time)
	_check(continuous, "Les étincelles s'animent à chaque image jusqu'à la fin du boost")
	_check(run.boost == 0.0 and fx._sparks.visible, "Les dernières étincelles poursuivent leur vol après le boost")
	var last_births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	for tick in 60:
		run.objects.clear()
		run.step(frame, 0, false)
		fx.render_run(run, coach, MODEL, color)
		if tick == 5:
			_check(paint.get_shader_parameter("spark_birth") == last_births, "Aucune nouvelle étincelle après la fin du boost")
	_check(not fx._sparks.visible, "Le sillage se dissipe après la fin de l’émission")

func _spark_pose_on_road(sparks: MultiMeshInstance3D, slot: int, road_z: float) -> Transform3D:
	var pose := sparks.global_transform * sparks.multimesh.get_instance_transform(slot)
	pose.origin.z -= road_z
	return pose

func _test_rocket_trail() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run.objects.append({"id": -1, "type": "rocket", "z": 0.0, "lane": run.lane_x, "passed": false})
	var frame := 1.0 / 60.0
	run.step(frame, 0.0, false)
	_check(run.release_spell(), "Lancement de la fusée")
	road.render_run(run)
	var sparks := road._effects._sparks
	_check(run.rocket_remaining > 0.0 and run.boost == 0.0 and sparks.visible,
		"La fusée seule émet des étincelles dès le lancement")
	if not sparks.visible:
		road.free()
		return
	var paint := sparks.material_override as ShaderMaterial
	var births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	var slot := births.find(Array(births).max())
	var launch := _spark_pose_on_road(sparks, slot, run.road_z)
	var speed := run.speed
	var first_heading := run.world_heading
	for tick in 12:
		run.objects.clear()
		run.step(frame, 1.0, false)
		road.render_run(run)
	_check(run.speed > speed and absf(run.world_heading - first_heading) > 0.03,
		"Le bus accélère et change de cap pendant le vol des étincelles")
	var turned_births: PackedFloat32Array = paint.get_shader_parameter("spark_birth")
	_check(turned_births[slot] == births[slot] and Array(turned_births).max() > births[slot],
		"Les émissions du virage coexistent avec celles du début de la fusée")
	_check(sparks.global_transform.is_equal_approx(Transform3D(Basis.IDENTITY, Vector3.BACK * run.road_z)),
		"Le sillage défile avec la route indépendamment du déport et du braquage")
	# Le moteur de rendu headless renvoie l’identité pour chaque instance du MultiMesh.
	if DisplayServer.get_name() != "headless":
		_check(_spark_pose_on_road(sparks, slot, run.road_z).is_equal_approx(launch),
			"L’étincelle déjà émise conserve sa position de départ et sa direction sur la route")
		var new_slot := turned_births.find(Array(turned_births).max())
		var new_launch := _spark_pose_on_road(sparks, new_slot, run.road_z)
		var tail: Array = road._stage.model.taillamp
		var rear := road._stage.coach.to_global(Vector3(0, tail[1] * 0.52, -tail[2]))
		var new_position := new_launch.origin + Vector3.BACK * run.road_z
		_check(new_position.distance_to(rear) < float(tail[0]) + 1.0
			and new_launch.origin.distance_to(launch.origin) > 1.0 and not new_launch.basis.is_equal_approx(launch.basis),
			"Les étincelles suivantes partent de la nouvelle position et du nouveau cap du bus")
	var other := Run.new()
	other.start(83)
	road.render_run(other)
	_check(not sparks.visible, "Une autre course hérite d’une route dégagée des étincelles du premier bus")
	road.free()

func _test_rainbow_trail() -> void:
	var run := Run.new(false, false)
	var stage := Stage.new()
	stage.partner_view = true
	root.add_child(stage)
	for id: String in ["neon", "licorne"]:
		run.start(27)
		stage.set_coach(id)
		var trail := stage._rainbow
		for speed: float in [15.0, 70.0, 300.0]:
			for tick in 32:
				run.speed = speed
				run.road_z += speed / 3.6 / 60.0
				run.time += 1.0 / 60.0
				run.lane_x = 0.6 * sin(3.0 * run.time)
				stage.render_run(run)
			_check(trail.visible, "Traînée de " + id)
			var arrays := trail.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var previous := stage.coach.transform * Vector3(0, 0.59, -stage.model.taillamp[2])
			var length := 0.0
			for i in range(0, points.size(), 2):
				var centre := (points[i] + points[i + 1]) * 0.5
				length += previous.distance_to(centre)
				_check(absf(uv[i].y - length / 5.0) < 0.001, "Le fondu suit le trajet du pare-chocs.")
				previous = centre
			_check(absf(length - 5.0) < 0.001 and uv[-1].y == 1.0,
				"Le ruban de %s s’éteint à cinq mètres à %d km/h." % [id, speed])
			stage.render_run(run)
			_check(trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == points, "Traînée stable en pause.")
		run.start(32)
		stage.render_run(run)
		_check(trail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 4,
			"Un nouveau départ efface le tracé précédent.")
		run.speed = 0.0
		stage.render_run(run)
		_check(not trail.visible, "Pas de traînée à l’arrêt.")
		run.speed = 70.0
		stage.reduced_motion = true
		stage.render_run(run)
		_check(not trail.visible, "Les animations réduites coupent la traînée.")
		stage.reduced_motion = false
		stage.set_coach(id, true)
		stage.render_run(run, true)
		_check(not trail.visible, "La silhouette verrouillée reste noire.")
	stage.set_coach("alpin")
	stage.render_run(run)
	_check(not stage._rainbow.visible, "L’Alpin n’hérite pas du ruban.")
	stage.free()


func _test_dragon() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.set_coach("dragon")
	root.add_child(stage)
	var run := Run.new(false, false)
	run.start(27)
	var joints := stage._joints
	var active := Vector3i.ZERO
	var alone := {}
	var mirrored := true
	var moving_time := 0.0
	const SAMPLES := 5040
	for tick in SAMPLES:
		run.time = 0.1 * tick
		stage.render_run(run)
		mirrored = mirrored and is_equal_approx(joints.leftWing.rotation.z, -joints.rightWing.rotation.z)
		var moving := Vector3i(int(not joints.leftWing.rotation.is_zero_approx()),
			int(not joints.head.rotation.is_zero_approx()), int(not joints.tail.rotation.is_zero_approx()))
		active += moving
		if moving.length_squared() == 1:
			alone[moving] = true
			moving_time = run.time
	_check(mirrored and alone.size() == 3, "Les ailes battent en miroir et chaque geste peut se produire seul.")
	for i in 3:
		_check(absf(float(active[i]) / SAMPLES - 0.10) < 0.005, "Chaque geste dure environ 10 % du temps.")
	run.time = moving_time
	stage.render_run(run)
	stage.reduced_motion = true
	stage.render_run(run)
	for joint: Node3D in joints.values():
		_check(joint.rotation.is_zero_approx(), "Les articulations du Dragon reviennent au repos.")
	stage.free()


func _test_cone_speed() -> void:
	var run := Run.new()
	var clear_road := Run.new()
	run.start(27)
	clear_road.start(27)
	run.objects.append({"id": -1, "type": "cone", "lane": 0.0, "z": 1.0, "passed": false})
	run.step(0.2, 0, false)
	clear_road.step(0.2, 0, false)
	_check(run.impacts.size() == 1 and run.impacts[0].type == "cone", "Le cône touché se renverse")
	_check(run.speed == clear_road.speed and run.distance == clear_road.distance, "Le cône laisse le bus poursuivre à la même vitesse")

func _test_engine_smoke(fx: Effects, coach: Node3D, color: Callable) -> void:
	var run := Run.new()
	var frame := 1.0 / 60.0
	var smoke := fx._smoke
	run.start(27)
	run.step(frame, 0.0, true)
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "driving" and not smoke.visible, "Freiner en conduite ordinaire garde le moteur sans fumée")
	run.step(frame, 0.0, false)
	run.road_z = Run.Road.stop_z(1) - 45.0
	run.step(frame, 0.0, true)
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "pulling_in" and not smoke.visible, "Le ralentissement à un arrêt voyageurs garde le moteur sans fumée")

	run.start(27)
	run.health = 0.25
	run.objects.append({"id": -1, "type": "barrier", "lane": 0.0, "z": 1.0, "passed": false})
	run.step(frame, 0.0, false)
	coach.position.x = 2.0
	coach.rotation.y = 0.5
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "stopping" and run.speed > 0.0 and not run.finished
		and smoke.visible and smoke.multimesh.visible_instance_count > 0,
		"La première bouffée apparaît dès le freinage final du bus encore en mouvement")
	var count := smoke.multimesh.visible_instance_count
	if DisplayServer.get_name() != "headless" and count > 0:
		var first := coach.to_local(smoke.to_global(smoke.multimesh.get_instance_transform(0).origin))
		_check(absf(first.z + MODEL.headlamp[2]) < 0.8 and absf(first.x) <= MODEL.width * 0.5
			and first.y > 0.0 and first.y < MODEL.height,
			"La première bouffée part de l’avant de la carrosserie, bus déporté et braqué")
	fx.render_run(run, coach, MODEL, color)
	_check(smoke.multimesh.visible_instance_count == count, "Une course en pause conserve ses bouffées")
	for tick in ceili(Run.OUTRO_SECONDS * 5.0) + 1:
		run.step(0.2, 0.0, false)
		fx.render_run(run, coach, MODEL, color)
	_check(run.finished and is_zero_approx(run.speed) and smoke.visible and smoke.multimesh.visible_instance_count > 0,
		"Le moteur fume encore sur la dernière image de l’arrêt")

	run.start(27)
	fx.render_run(run, coach, MODEL, color)
	_check(not smoke.visible, "Rejouer efface la fumée du moteur")
	run.health = 1.0
	run._traffic.add_vehicle("bus", -1, run.lane_x, 1.0)
	run.step(frame, 0.0, false)
	fx.render_run(run, coach, MODEL, color)
	_check(run.phase == "crashing" and smoke.visible and smoke.multimesh.visible_instance_count > 0,
		"Le choc frontal fatal déclenche aussi la fumée du moteur")
	coach.transform = Transform3D.IDENTITY

func _test_exhaust(stage: Stage) -> void:
	var run := Run.new()
	var smoke := stage._exhaust
	for id in ["bloc", "mue"]:
		run.start(27)
		stage.set_coach(id)
		stage.render_run(run)
		var pipes: Array = stage.model.get("exhausts", [])
		_check(smoke.visible and pipes.size() == 2 and smoke._puffs.size() == 2,
			"Deux pots fument en conduite normale sur " + id)
		for frame in 14:
			run.step(1.0 / 60.0, 1.0, false)
			stage.render_run(run)
		var mount: Node3D = stage.trailer_body if stage.trailer_body else stage.coach
		if stage.trailer_body:
			_check(absf(stage._hinge.rotation.y) > 0.01, "La Mue prend le virage avant la mesure des pots")
		for i in mini(pipes.size(), smoke._previous_origins.size()):
			var outlet: Array = pipes[i].outlet
			var direction: Array = pipes[i].direction
			var lip := Vector3(outlet[0], outlet[1], -outlet[2])
			var jet := Vector3(direction[0], direction[1], -direction[2])
			var origin: Vector3 = smoke._previous_origins[i] + Vector3.BACK * run.road_z
			_check(mount.to_local(origin).is_equal_approx(lip + jet * 0.055),
				"La fumée suit la bouche du pot en virage sur " + id)
		var count := smoke.multimesh.visible_instance_count
		_check(count >= 4, "Les deux pots continuent à émettre en roulant")
		stage.render_run(run)
		_check(smoke.multimesh.visible_instance_count == count, "L'échappement se fige en pause")
	run.start(27)
	stage.render_run(run, true)
	_check(smoke.multimesh.visible_instance_count == 2, "Le départ efface la traînée de l'ancienne course")
	_check(smoke.is_visible_in_tree(), "L'échappement est visible au garage")
	stage.reduced_motion = true
	stage.set_coach("alpin")
	stage.render_run(run, true)
	_check(not smoke.visible and smoke.multimesh.visible_instance_count == 0,
		"Un autre bus n'hérite pas de la traînée des pots")

func _test_boss_audio(sound: Audio) -> void:
	var run := Run.new()
	var frame := 1.0 / 60.0
	run.start(41)
	sound.start_run()
	run.event_happened.connect(sound.effect.unbind(1))
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.1
	run.step(frame, 0.0, false)
	var track := sound.boss_music.stream as AudioStreamOggVorbis
	_check(not sound.boss_music.playing and track != null and track.loop and track.get_length() > 79.0,
		"L'approche du taxi ne déclenche pas encore la nouvelle musique.")
	for i in floori((Taxi.ENTRANCE_DRIFT_AT - 0.25) / frame):
		run.step(frame, 0.0, false)
	_check(not sound.boss_music.playing, "La musique attend la manœuvre du taxi.")
	for i in ceili(0.4 / frame):
		run.step(frame, 0.0, false)
	_check(sound.boss_music.playing, "Le drift lance la nouvelle musique rétro en boucle.")
	var squeal: AudioStreamWAV = sound._samples["boss_drift"]
	_check(squeal != null and not squeal.data.is_empty() and is_equal_approx(squeal.get_length(), 0.82)
		and squeal.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Un crissement de pneus joue au début du drift.")
	var voice: AudioStreamWAV = sound._samples["boss_dialogue_voice"]
	_check(not voice.data.is_empty() and voice.get_length() < 0.12, "Le dialogue utilise un son bref de voix 8-bit.")
	sound.effect("boss_dialogue_voice")
	_check(sound._voice_syllable == 1, "La hauteur de la voix varie à chaque groupe de lettres.")
	for kind in ["boss_laugh", "boss_scream", "boss_crash", "boss_explosion"]:
		var wav: AudioStreamWAV = sound._samples[kind]
		_check(not wav.data.is_empty() and wav.get_length() > 0.5, "Son de cinématique chargé pour " + kind)
	_check(sound._samples["boss_hit"] == Audio.BOSS_EXPLOSION, "Un vélo qui touche le taxi déclenche une explosion.")
	_check(sound._samples["boss_barrage"] == sound._samples["boss_attack"], "Une salve partage le signal sonore des tirs.")
	sound.update_run(run, false, 1.0 / 60.0)
	sound.set_suspended(true)
	_check(sound.boss_music.stream_paused, "La pause suspend la musique de combat.")
	sound.set_suspended(false)
	run.end_run()
	sound.update_run(run, false, 1.0)
	_check(not sound.boss_music.playing, "La musique de combat s'arrête en quittant la rencontre.")

	run.start(41)
	sound.start_run()
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.1
	run.step(frame, 0.0, false)
	for i in ceili(Taxi.ENTRANCE_SECONDS / frame) + 2:
		run.step(frame, 0.0, false)
	run.continue_boss_dialogue()
	var duration: float = run.boss.outro_seconds
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	run._begin_boss_outro()
	for i in ceili(duration / frame) + 2:
		run.step(frame, 0.0, false)
		sound.update_run(run, false, frame)
	_check(run.phase == "driving" and sound.motor.playing and not sound.boss_music.playing
		and sound._shutdown_pitch == 0.0 and not sound._finish_cue_played,
		"Le moteur reprend seul après le crash du taxi.")


func _test_alien_audio(sound: Audio) -> void:
	var run := Run.new()
	run.start(41)
	sound.start_run()
	run.event_happened.connect(sound.effect.unbind(1))
	run._begin_boss(Alien)
	var track := sound.boss_music.stream as AudioStreamOggVorbis
	_check(sound.boss_music.playing and track != null and track.loop and track.bpm > 0.0
		and is_equal_approx(track.get_length(), 60.0 * track.beat_count / track.bpm),
		"La descente de la soucoupe lance sa propre musique en boucle.")
	sound.update_run(run, false, 0.5)
	var intro_gain := sound._boss_music_gain
	for i in ceili(Alien.ENTRANCE_SECONDS * 60) + 1:
		run.step(1.0 / 60, 0.0, false)
	sound.update_run(run, false, 0.5)
	_check(run.phase == "boss_dialogue" and sound._boss_music_gain < intro_gain,
		"La musique baisse pendant le monologue de l'Alien.")
	sound.set_suspended(true)
	_check(sound.boss_music.stream_paused, "La pause suspend la musique de l'Alien.")
	sound.set_suspended(false)
	run.continue_boss_dialogue()
	sound.update_run(run, false, 0.5)
	_check(sound.boss_music.stream == track and sound._boss_music_gain > intro_gain,
		"La piste de l'Alien continue en combat.")
	run.end_run()
	sound.update_run(run, false, 1.0)
	_check(not sound.boss_music.playing, "La fin de course arrête la piste de l'Alien.")


func _test_alien_flight_audio(sound: Audio) -> void:
	const FRAME := 1.0 / 60.0
	var run := Run.new()
	run.start(41)
	sound.start_run()
	var player := sound.alien_flight
	var stream := player.stream as AudioStreamWAV
	var pcm := stream.data
	var first := pcm.decode_s16(0)
	var next := pcm.decode_s16(2)
	var last := pcm.decode_s16(pcm.size() - 2)
	_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end == stream.mix_rate * 2
		and absi((first - last) - (next - first)) <= 8, "La propulsion OVNI boucle sans saut de phase.")
	run._begin_alien_transport()
	var quiet_approach := true
	var heard_flight := false
	var launch_pitch := 0.0
	var peak_pitch := 0.0
	var peak_volume := -80.0
	var landing_pitch := 0.0
	for tick in 1800:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
		var phase: String = run.alien_ride.get("phase", "")
		if phase != "carry":
			if heard_flight:
				break
			quiet_approach = quiet_approach and not player.playing
			continue
		if not heard_flight:
			heard_flight = player.playing
			launch_pitch = player.pitch_scale
			sound.set_suspended(true)
			_check(player.stream_paused, "La pause suspend aussi la propulsion OVNI.")
			sound.set_suspended(false)
			_check(not player.stream_paused and player.playing, "La reprise conserve la boucle en cours.")
		peak_pitch = maxf(peak_pitch, player.pitch_scale)
		peak_volume = maxf(peak_volume, player.volume_db)
		landing_pitch = player.pitch_scale
	_check(quiet_approach and heard_flight and peak_volume > -17.0,
		"La propulsion OVNI est réservée au transport et reste audible à pleine vitesse.")
	_check(peak_pitch > launch_pitch + 0.30 and peak_pitch > landing_pitch + 0.30,
		"La hauteur de la propulsion suit l'accélération et le freinage de la soucoupe.")
	_check(run.alien_ride.get("phase") == "drop" and not player.playing,
		"Le rayon de dépose commence après l'arrêt de la propulsion.")

	run.start(41)
	sound.start_run()
	run._begin_alien_transport()
	for tick in 240:
		run.step(FRAME, 0.0, false)
		if run.alien_ride.get("phase") == "carry":
			break
	sound.update_run(run, false, FRAME)
	_check(player.playing, "Un deuxième vol active de nouveau la propulsion.")
	run.end_run()
	sound.update_run(run, false, FRAME)
	_check(not player.playing, "L'arrêt de la course interrompt immédiatement la propulsion OVNI.")


func _test_spider_audio(sound: Audio) -> void:
	const FRAME := 1.0 / 60.0
	var run := Run.new()
	run.start(41)
	sound.start_run()
	run.event_happened.connect(func(kind: String, _points: int) -> void:
		sound.effect(kind, Audio.SPIDER_ID))
	run._begin_boss(Spider)
	var boss := run.boss as Spider
	var track := sound.boss_music.stream as AudioStreamOggVorbis
	_check(sound.boss_music.playing and track.loop and track.bpm == 185.0
		and is_equal_approx(track.get_length(), 60.0 * track.beat_count / track.bpm),
		"La musique à 185 BPM accompagne l’apparition de l’Araignée et peut boucler sur une mesure.")
	for i in ceili(boss.entrance_seconds / FRAME) + 1:
		run.step(FRAME, 0.0, false)
	sound.update_run(run, false, FRAME)
	_check(run.phase == "boss_dialogue" and sound._spider_spoke
		and Audio.SPIDER_GROWL.format == AudioStreamWAV.FORMAT_8_BITS,
		"Le grognement 8-bit accompagne le dialogue même sans animation du texte.")
	run.continue_boss_dialogue()
	boss.sweeping = true
	sound.update_run(run, false, FRAME)
	_check(sound.spider_cannon.playing and sound.spider_cannon.stream == sound._spider_sweep
		and sound._spider_sweep.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"Le laser reste audible pendant tout le balayage.")
	sound.set_suspended(true)
	_check(sound.spider_cannon.stream_paused and sound.boss_music.stream_paused,
		"La pause suspend le rayon et la musique.")
	sound.set_suspended(false)
	boss.sweeping = false
	sound.update_run(run, false, FRAME)
	_check(not sound.spider_cannon.playing, "Le laser se tait entre les attaques.")
	boss.attack_warning = Spider.CHARGE_SECONDS
	sound.update_run(run, false, FRAME)
	_check(sound.spider_cannon.playing and sound.spider_cannon.stream == sound._spider_charge
		and is_equal_approx(sound._spider_charge.get_length(), Spider.CHARGE_SECONDS),
		"La montée en puissance du canon dure autant que l’avertissement.")

	boss.active = false
	run._begin_boss_outro()
	for i in ceili((Spider.COLLAPSE_SECONDS + 0.1) / FRAME):
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(not sound.motor.playing and not sound.rocket.playing and not sound.cue.playing
		and not sound.boss_music.playing and not sound.spider_cannon.playing and not sound._tones.playing,
		"Le moteur, la musique et les effets se taisent après l’effondrement.")
	while run.phase == "boss_outro" and boss.exit_progress * boss.outro_seconds < Spider.EXPLODE_AT + 0.1:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(sound.cue.stream == Audio.SPIDER_EXPLOSION and sound.cue.playing,
		"L’explosion finale rompt le silence.")
	for i in ceili(boss.outro_seconds / FRAME):
		if run.phase != "boss_outro":
			break
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(run.phase == "driving" and sound.motor.playing and sound._tones.playing
		and not sound.boss_music.playing, "Le moteur et les effets reprennent sur la route.")


func _test_snowplow_audio(sound: Audio) -> void:
	const FRAME := 1.0 / 60.0
	var run := Run.new()
	run.start(41)
	sound.start_run()
	var on_event := func(kind: String, _points: int) -> void:
		sound.effect(kind, run.boss.id if run.boss != null else "")
	run.event_happened.connect(on_event)
	run._begin_boss(Snowplow)
	var battle := sound.boss_music.stream as AudioStreamOggVorbis
	_check(sound.boss_music.playing and battle == sound._snowplow_boss_loop and battle.loop and battle.bpm == 156.0
		and is_equal_approx(battle.get_length(), 60.0 * battle.beat_count / battle.bpm),
		"L'arrivée du chasse-neige lance sa musique de combat en boucle.")
	sound.update_run(run, false, 0.5)
	var entrance_gain := sound._boss_music_gain
	for i in ceili(Taxi.ENTRANCE_SECONDS / FRAME) + 1:
		run.step(FRAME, 0.0, false)
	sound.update_run(run, false, 0.5)
	_check(run.phase == "boss_dialogue" and sound.boss_music.stream == battle and sound._boss_music_gain < entrance_gain,
		"Le drift garde la piste du chasse-neige, qui baisse pendant le dialogue.")
	run.continue_boss_dialogue()
	sound.update_run(run, false, 0.5)
	_check(sound.boss_music.stream == battle and sound._boss_music_gain > entrance_gain,
		"La musique du chasse-neige reprend pendant le combat.")
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	run._begin_boss_outro()
	for i in ceili(Snowplow.ASCENT_AT / FRAME) + 1:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	var ascent := sound._samples["snowplow_ascension"] as AudioStreamWAV
	_check(not sound.boss_music.playing and sound.cue.playing and sound.cue.stream == ascent
		and sound.cue.bus == &"SoundEffects" and ascent.loop_mode == AudioStreamWAV.LOOP_DISABLED
		and ascent.get_length() <= Snowplow.OUTRO_SECONDS - Snowplow.ASCENT_AT,
		"L'ascension coupe la musique et joue le son d'envol une fois dans les effets sonores.")
	sound.set_suspended(true)
	_check(sound.cue.stream_paused, "La pause suspend le son d'envol.")
	sound.start_run()
	_check(sound.cue.stream == Audio.HORN and not sound.boss_music.playing
		and sound.boss_music.stream == sound._taxi_boss_loop,
		"Une nouvelle course remplace le son d'envol par le klaxon et réinitialise la piste.")
	run.event_happened.disconnect(on_event)


func _test_coop_collision_audio(sound: Audio) -> void:
	var peaks: Array[int] = []
	for kind: String in ["coop_bus_contact", "coop_bus_impact"]:
		var sample: AudioStreamWAV = sound._samples[kind]
		var pcm := sample.data
		var peak := 0
		for byte in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(byte)))
		peaks.append(peak)
		_check(sample.loop_mode == AudioStreamWAV.LOOP_DISABLED and sample.get_length() < 0.25
			and pcm.decode_s16(0) == 0 and pcm.decode_s16(pcm.size() - 2) == 0,
			"Le choc coop %s est bref et sans coupure sèche dans l'échantillon." % kind)
	_check(peaks[0] > 0 and peaks[1] > peaks[0] * 1.5, "L’impact appuyé se distingue du contact léger.")
	var motor_playback := sound.motor.get_stream_playback()
	var cue_stream := sound.cue.stream
	sound.effect("coop_bus_contact")
	sound.effect("coop_bus_impact")
	_check(sound.motor.playing and sound.motor.get_stream_playback() == motor_playback
		and sound._tones.playing and sound.cue.stream == cue_stream,
		"Les chocs coop passent dans les effets sans couper le moteur ou le klaxon.")


func _test_survivor_engine() -> void:
	const Session := preload("res://arcade/coop_session.gd")
	const STEP := 1.0 / 60.0
	var game := preload("res://arcade.tscn").instantiate()
	var path := OS.get_temp_dir().path_join("bs4-coop-audio-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(path)
	game.storage_dir = path
	root.add_child(game)
	game.set_physics_process(false)
	var sound: Audio = game.get_node("Audio")
	for contact: String in ["bus", "car"]:
		for victim_index in 2:
			game._open_coop()
			game._select_coop_mode(Session.KEYBOARD)
			var session: Session = game._coop
			session.cinematic = false
			session.confirm_coach(0)
			session.confirm_coach(1)
			session.set_ready(0, true)
			session.set_ready(1, true)
			var victim := session.race.players[victim_index]
			var survivor := session.race.players[1 - victim_index]
			var playback := sound.motor.get_stream_playback()
			victim.health = 1.0 if contact == "bus" else 0.5
			victim._hit_traffic(contact, 1.0)
			_check(victim.health == 0.0 and sound.motor.playing, "Le moteur reste audible à la disparition de J%d." % (victim_index + 1))
			game._render_coop_race(STEP)
			game._physics_process(STEP)
			_check(session.race.camera_run() == survivor and sound.motor.playing
				and sound.motor.get_stream_playback() == playback and sound._shutdown_pitch == 0.0,
				"Le moteur du survivant continue après la perte de J%d sur %s." % [victim_index + 1, contact])
			game._home()
	game._on_primary()
	game.run.health = 1.0
	game.run._hit_traffic("bus", 1.0)
	_check(not sound.motor.playing, "Le choc fatal en solo coupe toujours le moteur.")
	sound.finish_run()
	game.queue_free()
	DirAccess.remove_absolute(path)


func _test() -> void:
	_test_cone_speed()
	_test_alpin_wheels()
	_test_coach_lights("alpin")
	_test_coach_lights("lagon")
	_test_roadside_lamps()
	_test_toll_lights()
	_test_rear_visibility()
	_test_spell_pickup()
	_test_roof_spells()
	_test_balloon_flight()
	_test_projectile_reuse()
	_test_coop_snowplow()
	_test_shoulder_vibration()
	_test_pickup_emission()
	_test_coop_pickup_effects()
	_test_rocket_trail()
	_test_rainbow_trail()
	_test_dragon()
	var run := Run.new()
	run.start(27)
	var stage := Stage.new()
	root.add_child(stage)
	_test_daylight(stage, run)
	_test_landscape_light(stage)
	_test_light_clock(stage)
	_test_cloud_shadow_fades(stage)
	_test_twilight_light(stage)
	_test_forest_rays(stage)
	_test_sunset_glare(stage)
	_test_sky_horizon(stage)
	_test_sky_panoramas(stage)
	_test_alien_sky(stage)
	_test_weather(stage, run)
	_test_snow_banks()
	_test_snowstorm(stage)
	_test_spider_night(stage)
	_test_exhaust(stage)
	stage.free()
	run.start(27)
	var coach := Node3D.new()
	var fx := Effects.new()
	var sound := Audio.new()
	for node in [coach, fx, sound]:
		root.add_child(node)
	for kind: String in Effects.IMPACT_COUNTS:
		_check(fx._parts[kind].size() == Effects.IMPACT_COUNTS[kind] and not fx._parts[kind][0].visible,
			"Réserve prête et masquée avant le premier contact de type " + kind)
	_check(sound.boss_music.bus == &"BossMusic", "Les pistes de boss utilisent le bus musique")
	for player in [sound.motor, sound.rocket, sound.cue, sound._tones, sound.alien_flight, sound.spider_cannon]:
		_check(player.bus == &"SoundEffects", "Les bruitages et les boucles d’ambiance utilisent le bus des effets")
	var color := func(_offset: float, _z: float) -> Color: return Color.SADDLE_BROWN
	await _test_boost_sparks(fx, coach, color)
	_test_engine_smoke(fx, coach, color)
	fx.render_run(run, coach, MODEL, color)
	sound.start_run()
	_test_coop_collision_audio(sound)
	var pickup := Props.new().make_prop("repair")
	_check(pickup.mesh.surface_get_material(0).shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "La trousse conserve son éclairage par pixel")
	Props.new().animate_pickup(pickup, "repair", 1, 10)
	_check(is_equal_approx(pickup.position.y, 0.12 * sin(3.6)), "Oscillation de la trousse")
	pickup.free()

	for kind in ["cone", "barrier", "oil", "repair", "boost", "rocket", "ramp"]:
		run.objects.clear()
		run.objects.append({"id": -1, "type": kind, "z": 0.0, "lane": run.lane_x, "passed": false})
		run.step(1.0 / 60, 0, false)
		sound.effect("jump" if kind == "ramp" else kind)
		if kind == "rocket":
			_check(run.release_spell(), "La commande déclenche la propulsion")
		fx.render_run(run, coach, MODEL, color)
		sound.update_run(run, false, 1.0 / 60)
	for i in 12:
		run.step(1.0 / 60, 0, false)
		fx.render_run(run, coach, MODEL, color)
	for kind in ["cone", "barrier", "waterRipple", "waterDrop", "repairSpark", "boostHalo"]:
		_check(fx._drawn.get(kind, 0) >= 1, "Animation active pour %s" % kind)
	_check(fx._drawn.get("repairHalo", 0) == 2, "Double anneau de réparation")
	_check(fx._motor.visible and fx._plume.visible and fx._glow.visible and fx._sparks.visible, "Tuyère, flamme, lumière et étincelles du turbo")
	var glow_paint: ShaderMaterial = fx._glow.get_active_material(0)
	_check(glow_paint.shader == preload("res://view/rocket_glow.gdshader") and glow_paint.get_shader_parameter("rocket_power") > 0.0,
		"La fusée projette une lueur sur les surfaces visibles")
	_check(is_equal_approx(fx._motor.position.y, MODEL.height + 0.20), "Moteur fixé sur le toit")
	_check(sound.rocket.playing, "Boucle de fusée")
	for kind in ["spell_magnet", "spell_super_magnet"]:
		_check(is_equal_approx(sound._samples[kind].get_length(), 3.0), "Trois secondes de son pour " + kind)
	for kind in ["pothole", "cone", "barrier", "oil", "repair", "boost", "spin", "lap", "toll_barrier", "toll_easy", "toll_hard"]:
		var wav: AudioStreamWAV = sound._samples[kind]
		_check(wav.get_length() > 0.17 and not wav.data.is_empty(), "Synthèse de " + kind)
	for kind in ["spell_stored", "pickup_popup"]:
		var sample: AudioStreamWAV = sound._samples[kind]
		var pcm := sample.data
		var peak := 0
		for byte in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(byte)))
		_check(sample.loop_mode == AudioStreamWAV.LOOP_DISABLED and sample.get_length() < 0.30 and peak >= 7000,
			"Le signal de ramassage %s est bref et ressort du bruit du moteur." % kind)
	sound.play_pickup("jump")
	var stored: AudioStreamWAV = sound._samples["spell_stored"]
	for kind: String in Run.SPELLS:
		_check(sound._samples[kind] == stored, "Le ramassage de %s déclenche le signal de mise en réserve." % kind)
	var radar: AudioStreamWAV = sound._samples["speeding"]
	_check(radar.format == AudioStreamWAV.FORMAT_8_BITS and radar.get_length() > 0.0
		and radar.get_length() < 0.25 and radar.data.count(0) < radar.data.size(),
		"L’excès de vitesse déclenche un bruit d’obturateur 8 bits bref.")
	_check(is_equal_approx(sound._samples.lap.get_length(), 0.445), "Quatre notes décalées de 75 ms au changement de tour")
	_check(sound.cue.stream == Audio.RAMP, "L’apparition de l’icône laisse jouer le son du tremplin.")
	sound.set_suspended(true)
	_check(sound.motor.stream_paused and sound.rocket.stream_paused and sound._tones.stream_paused,
		"Suspension des boucles et des bruitages de ramassage")
	sound.set_suspended(false)

	run.start(41)
	fx.render_run(run, coach, MODEL, color)
	_check(fx._drawn.is_empty() and not fx._glow.visible and not fx._sparks.visible, "Réinitialisation des impacts et de la propulsion")
	for i in 240:
		run.step(1.0 / 60, -1.0, false)
		fx.render_run(run, coach, MODEL, color)
	_check(fx._spray.multimesh.visible_instance_count > 0, "Projection aux pneus sur l’accotement")
	sound._shutdown(0)
	var initial_pitch := sound.motor.pitch_scale
	sound._shutdown(0.5)
	_check(sound.motor.pitch_scale < initial_pitch, "Chute de régime à l'arrêt")
	sound._shutdown(1)
	_check(not sound.motor.playing and sound.cue.stream == Audio.AIR_BRAKE, "Frein pneumatique à l'immobilisation")
	_test_boss_audio(sound)
	_test_alien_audio(sound)
	_test_alien_flight_audio(sound)
	_test_spider_audio(sound)
	_test_snowplow_audio(sound)
	_test_survivor_engine()
	sound.finish_run()
	for node in [coach, fx, sound]:
		node.queue_free()
	await create_timer(0.35).timeout
	if not _failed:
		print("Cycle jour/nuit, orages, phares, impacts, projections, propulsion et audio vérifiés.")
	quit(1 if _failed else 0)
