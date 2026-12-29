extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const Stage := preload("res://view/coach_stage.gd")
const Terrain := preload("res://view/biomes/terrain.gd")


func check_daylight(stage: Stage, run: Run) -> void:
	_test_daylight(stage, run)
	_test_landscape_light(stage)
	_test_light_clock(stage)
	_test_cloud_shadow_fades(stage)
	_test_twilight_light(stage)
	_test_forest_rays(stage)
	_test_sunset_glare(stage)
	_test_sky_horizon(stage)
	_test_sky_panoramas(stage)
	_test_cloud_cover(stage)
	_test_alien_sky(stage)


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
		if biome == "geode":
			_check(is_equal_approx(daylight.interior, 1.0) and is_equal_approx(environment.fog_density, 0.93)
				and environment.fog_depth_begin == 46.0 and environment.fog_depth_end == 186.0
				and is_equal_approx(environment.fog_depth_curve, 0.92),
				"La voûte de la Géode masque le fond et laisse les premiers mètres dégagés")
			fog_colors.append(environment.fog_light_color)
			continue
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
	var sun := daylight.sun
	_check(sun.shadow_enabled and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		and sun.directional_shadow_blend_splits, "Les deux cascades du soleil se fondent sans coupure")
	_check(sun.directional_shadow_split_1 > 0.0 and sun.directional_shadow_split_1 < sun.directional_shadow_fade_start
		and sun.directional_shadow_fade_start < 1.0, "Les ombres lointaines s’estompent après la première cascade")
	_check(daylight.cloud_shadows.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
		"Les nuages se projettent avec les objets sans recouvrir le panorama")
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
	run.set_route(["harbor", "geode", "geode", "salines"])
	for marker in [2, 3, 4]:
		run.road_z = Run.Road.z_for_lap(marker)
		light.sample(run)
		_check(absf(light.interior - (1.0 if marker == 3 else 0.5)) < 0.001,
			"La lumière s’adapte aux deux entrées et reste stable entre deux Géodes")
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
	_check(panoramas.size() == 6, "Les quatre périodes, l’orage et le blizzard ont leurs propres panoramas")
	if panoramas.size() != 6:
		return
	var minimum := [3, 4, 3, 4, 2, 2]
	for profile in panoramas.size():
		var variants: Dictionary = panoramas[profile]
		var seen := {}
		for cycle in variants.size():
			var variant := daylight._choose_panorama(run.course_seed, profile, cycle)
			_check(variant in variants and variant not in seen
				and variant == daylight._choose_panorama(run.course_seed, profile, cycle + variants.size()),
				"Le tirage du ciel %d est reproductible et sans répétition avant épuisement" % profile)
			_check(variant.has_mipmaps(), "Le panorama %s possède ses niveaux de détail" % variant.resource_path)
			if profile == daylight.SkyProfile.NIGHT:
				_check(variant.get_width() == 3 * variant.get_height(),
					"La nuit %s respecte la projection panoramique 3:1" % variant.resource_path)
			seen[variant] = true
		_check(seen.size() >= minimum[profile], "Nombre de panoramas distincts pour le ciel %d" % profile)

	var clear_weights := Vector4(1.0, 0.0, 0.0, 0.0)
	var sample_fractions := [0.03, 0.31, 0.68, 0.875]
	for period in sample_fractions.size():
		run.time = sample_fractions[period] * Run.LIGHT_CYCLE_SECONDS
		daylight.sample(run)
		var expected := daylight._choose_panorama(run.course_seed, period, 0)
		_check(paint.get_shader_parameter("panorama") == expected
			and paint.get_shader_parameter("panorama_night") == (period == daylight.SkyProfile.NIGHT)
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
		var outgoing := daylight._choose_panorama(run.course_seed, outgoing_period, 0)
		var incoming := daylight._choose_panorama(run.course_seed, incoming_period, incoming_cycle)
		var boundary: float = boundaries[outgoing_period]
		var preceding_weight := 1.0
		var blend_offset: float = blend_offsets[outgoing_period]
		for offset: float in [-blend_offset, -0.5, 0.0, 0.5, blend_offset]:
			run.time = boundary + offset
			daylight.sample(run)
			var weights: Vector4 = paint.get_shader_parameter("panorama_weights")
			_check(paint.get_shader_parameter("panorama") == outgoing
				and paint.get_shader_parameter("panorama_next") == incoming
				and paint.get_shader_parameter("panorama_night") == (outgoing_period == daylight.SkyProfile.NIGHT)
				and paint.get_shader_parameter("panorama_next_night") == (incoming_period == daylight.SkyProfile.NIGHT)
				and is_equal_approx(weights.x + weights.y, 1.0)
				and is_zero_approx(weights.z) and is_zero_approx(weights.w)
				and weights.x < preceding_weight and weights.x > 0.0,
				"Le fondu conserve les deux panoramas de part et d’autre de %.0f s" % boundary)
			if offset == 0.0:
				_check(weights.is_equal_approx(Vector4(0.5, 0.5, 0.0, 0.0)),
					"Les deux panoramas se partagent également la transition à %.0f s" % boundary)
			preceding_weight = weights.x


func _test_cloud_cover(stage: Stage) -> void:
	var run := Run.new(false, false)
	var light := stage.daylight
	for instant: float in [Run.LIGHT_NOON_SECONDS, 238.0]:
		var clear := Vector4.INF
		var cloudy := -Vector4.INF
		for course_seed in 16:
			run.start(course_seed, false, 0.0, 0.0)
			run.time = instant
			light.sample(run)
			if light.storm > 0.0:
				continue
			var cover: float = light.sky_paint.get_shader_parameter(&"cloud_cover")
			var sample := Vector4(cover, light.sun.light_energy, light.sun.shadow_opacity, light.environment.ambient_light_energy)
			if cover < clear.x:
				clear = sample
			if cover > cloudy.x:
				cloudy = sample
		_check(cloudy.x - clear.x > 0.4 and clear.y > cloudy.y and clear.z > cloudy.z and clear.w < cloudy.w,
			"À %.0f s, les éclaircies renforcent la lumière directe et les ombres dans le même paysage" % instant)

	run.start(1591927987, false, 0.0, 0.0)
	for boundary: float in Run.LIGHT_PERIOD_STARTS.slice(1) + [Run.LIGHT_CYCLE_SECONDS]:
		var covers: Array[float] = []
		for offset: float in [-6.0, 0.0, 6.0]:
			run.time = boundary + offset
			light.sample(run)
			covers.append(light.sky_paint.get_shader_parameter(&"cloud_cover"))
		_check(is_equal_approx(covers[1], 0.5 * (covers[0] + covers[2])),
			"La couverture suit le fondu des deux panoramas à %.0f s" % boundary)


func _test_alien_sky(stage: Stage) -> void:
	var run := Run.new()
	run.start(1591927987, false, 0.0, 0.0)
	run.time = 0.31 * Run.LIGHT_CYCLE_SECONDS
	var daylight := stage.daylight
	var paint := daylight.sky_paint
	daylight.sample(run)
	var clear_weights: Vector4 = paint.get_shader_parameter("panorama_weights")
	run.encounters.begin(Alien)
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
	run.encounters.finish_outro()
	daylight.sample(run)
	var restored_weights: Vector4 = paint.get_shader_parameter("panorama_weights")
	_check(is_zero_approx(paint.get_shader_parameter("alien_shadow")) and restored_weights.is_equal_approx(clear_weights),
		"Le panorama de la course revient après le combat de l’Alien.")
