extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Snowplow := preload("res://arcade/bosses/snowplow.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
const SnowBanks := preload("res://view/snowplow_banks.gd")
const Stage := preload("res://view/coach_stage.gd")


func check_weather(stage: Stage, run: Run) -> void:
	_test_weather(stage, run)
	_test_snow_banks()
	_test_snowstorm(stage)
	_test_spider_night(stage)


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
	_tree.root.add_child(banks)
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
	run.encounters.begin(Snowplow)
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
	run.encounters.begin_outro()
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
	driver.encounters.begin(Snowplow)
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
	run.route.update_lap()
	run.event_happened.disconnect(record_period)
	_check(announced_period == [regular_period] and run.boss == null and run.toll != null,
		"Le péage du tour 40 se traverse avec le ciel courant.")
	if run.toll == null:
		return
	var before_toll_time := run.time
	run.road_z = run.toll.z + Run.Toll.FORK_FROM - 2.0
	run.objects.clear()
	run.spawns._next_road_item_z = INF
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
	run.encounters.finish_outro()
	run.time = before_toll_time
	daylight.sample(run)
	_check(run.period == regular_period and is_equal_approx(daylight.night, regular_night)
		and is_equal_approx(daylight.storm, regular_storm)
		and daylight.sky_paint.get_shader_parameter("show_clouds") == true, "Le ciel du parcours reprend après le combat.")
