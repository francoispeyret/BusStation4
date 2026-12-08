extends SceneTree

const CoopRun := preload("res://arcade/coop_run.gd")
const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Surfer := preload("res://arcade/bosses/surfer.gd")
const FRAME := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_test_route()
	_test_road_items(false)
	_test_road_items(true)
	_test_attack_cadence()
	_test_landing()
	_test_victory()
	for index in 2:
		_test_coop(index)
	if not _failed:
		print("Brice d’Osgord vérifié au tour 60, de son entrée à sa défaite, en solo et en coop.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _drive(run: Run, duration: float) -> void:
	for _frame in ceili(duration / FRAME):
		run.step(FRAME, 0.0, false)


func _place(player: Run, course_z: float, lane: float, depth := 0.0) -> void:
	player.depth_offset = depth
	player.road_z = player._road_z_at_course(course_z)
	player.lane_x = lane
	player.world_heading = atan(Road.road_slope(player.road_z))
	player.heading = 0.0


func _test_route() -> void:
	var run := Run.new()
	run.start_level_test(58, 41)
	_check(run.lap == 59 and run.boss == null and run.biome_for_lap(60) == "beach",
		"La plage est annoncée avant la borne du tour 60, sans boss au tour 59.")
	_place(run, Road.z_for_lap(60) - 0.25, 0.0)
	_drive(run, FRAME)
	var boss := run.boss as Surfer
	_check(boss != null and run.lap == 60 and run.biome == "beach" and run.phase == "boss_intro",
		"Brice entre en scène au franchissement de la borne du tour 60.")
	if boss == null:
		return
	var entrance_z := boss.z
	_drive(run, boss.entrance_seconds + FRAME)
	_check(boss.health == 10 and boss.max_health == 10 and boss.speaker == "Brice d’Osgord"
		and boss.dialogue.begins_with("Je m'appelle Brice, je viens d'Osgord !")
		and boss.dialogue.ends_with("Je te lance un défi de ballon prisonnier !")
		and boss.z > entrance_z and is_equal_approx(boss.z, Surfer.FOLLOW_DISTANCE),
		"Brice remonte la plage, prend position et prononce son défi avec dix points de vie.")
	var paused_at := run.time
	var paused_z := run.road_z
	_drive(run, 0.6)
	_check(run.phase == "boss_dialogue" and run.time == paused_at and run.road_z == paused_z
		and boss.projectiles.is_empty(), "Le dialogue suspend la progression et les lancers.")
	run.continue_boss_dialogue()
	_drive(run, 0.5)
	_check(run.phase == "driving" and run.road_z > paused_z and is_equal_approx(boss.z, Surfer.FOLLOW_DISTANCE),
		"Le combat reprend la conduite et le surfeur suit l’allure du bus.")


func _start_combat(seed_value := 41, wide_road := false) -> Run:
	var run := Run.new(true, true, wide_road)
	run.start_level_test(59, seed_value)
	_drive(run, Surfer.ENTRANCE_SECONDS + FRAME)
	run.continue_boss_dialogue()
	_check(run.boss is Surfer and run.phase == "driving", "Level Test lance le combat au tour 60.")
	return run


func _test_road_items(wide_road: bool) -> void:
	var run := _start_combat(41, wide_road)
	var boss := run.boss as Surfer
	if boss == null:
		return
	var found: Dictionary[String, bool] = {}
	var waves: Dictionary[float, Dictionary] = {}
	var start := run.road_z
	for metres in range(0, 12000, 150):
		_place(run, start + metres, 0.0)
		boss.fill_road(run)
		for object in run.objects:
			found[object.type] = true
			if object.type != "ramp":
				var wave_z := snappedf(run.road_z + object.z, 0.001)
				var wave: Dictionary = waves.get_or_add(wave_z, {})
				wave[object.id] = object
			_check(object.z >= -Road.REAR_VISIBILITY_METRES and object.z <= Surfer.ROAD_LOOKAHEAD + 50.0,
				"L’objet %s reste autour de la section visible (%.1f m)." % [object.type, object.z])
			object.z -= 150.0
		run._prune_objects()
	var hazards: Array = Run.HAZARDS + Run.RARE_HAZARDS + ["ramp", "rockfall", "radar", Run.OIL_SPILL]
	_check(hazards.all(func(kind): return found.has(kind)),
		"Brice conserve les tremplins et les obstacles ordinaires (observés %s)." % [found.keys()])
	_check(Surfer.BONUS_KINDS.all(func(kind): return found.has(kind))
		and found.keys().all(func(kind): return kind in Surfer.BONUS_KINDS or kind in hazards),
		"La plage distribue les deux protections, le soin, le ressort et l’amortisseur.")
	_check_beach_waves(waves, run.lanes)


func _check_beach_waves(waves: Dictionary[float, Dictionary], lanes: Array) -> void:
	var positions := waves.keys()
	positions.sort()
	for index in positions.size():
		if index > 0:
			var gap: float = positions[index] - positions[index - 1]
			_check(gap >= 26.999 and gap <= 39.001, "Les vagues de plage sont espacées de 27 à 39 m.")
		var slot := (3 + index) % 9
		var wave: Array = waves[positions[index]].values()
		var blocked := {}
		var full_radar := false
		var loot_lane = null
		for object: Dictionary in wave:
			if object.get("shoulder", false):
				continue
			if object.type in Surfer.BONUS_KINDS:
				loot_lane = roundi(object.lane)
				continue
			var width: int = object.get("lane_count", 1)
			full_radar = full_radar or width == lanes.size()
			for offset in width:
				var lane := roundi(object.lane + offset - (width - 1) * 0.5)
				blocked[lane] = true
		_check((slot == 4) == wave.any(func(item: Dictionary): return item.type == "radar")
			and (slot == 7) == wave.any(func(item: Dictionary): return item.type == "rockfall"),
			"Les radars et les éboulis occupent leur vague dédiée dans la séquence de neuf.")
		_check((full_radar or blocked.size() < lanes.size()) and not blocked.has(loot_lane),
			"La chaussée garde une voie libre pour le bonus, avec la règle de vitesse pour les radars pleine largeur.")


func _quiet_road(run: Run) -> void:
	run.objects.clear()
	var boss := run.boss as Surfer
	boss._next_wave_z = INF
	run.target_speed = 0.0
	run.speed = 0.0


func _record_throws(seed_value: int) -> Array[Dictionary]:
	var run := _start_combat(seed_value)
	var boss := run.boss as Surfer
	var landings: Array[Dictionary] = []
	if boss == null:
		return landings
	_quiet_road(run)
	run.event_happened.connect(func(kind: String, _points: int):
		if kind == "surfer_ball_land":
			landings.append(boss.last_landing.duplicate())
	)
	_drive(run, 16.0)
	return landings


func _test_attack_cadence() -> void:
	var landings := _record_throws(41)
	_check(landings.size() == 4 and landings == _record_throws(41)
		and landings != _record_throws(71), "Les quatre chutes sont reproductibles à graine identique.")
	if landings.size() < 2:
		return
	var first_z: float = landings.front().absolute_z
	var edge := Road.ROAD_HALF_WIDTH / Road.LANE_WIDTH
	for landing in landings:
		_check(absf(landing.lane) <= edge and landing.absolute_z >= first_z - 4.0
			and landing.absolute_z <= first_z + Surfer.ROAD_LOOKAHEAD,
			"Les lancers restent sur la chaussée visible.")
	for index in range(1, landings.size()):
		_check(absf(landings[index].time - landings[index - 1].time - Surfer.THROW_INTERVAL) <= FRAME,
			"Brice espace ses lancers de quatre secondes.")
	var far := false
	for seed_value in [41, 52, 63, 74, 85]:
		for landing in _record_throws(seed_value):
			far = far or landing.absolute_z > first_z + 80.0
	_check(far, "Les lancers peuvent atteindre la route à plus de 80 m du bus.")


func _test_landing() -> void:
	var run := _start_combat()
	var boss := run.boss as Surfer
	if boss == null:
		return
	_quiet_road(run)
	var z := run.road_z + 20.0
	boss._land_ball(run, -1.0, z)
	_check(run.objects.size() == 1 and run.objects[0].type == Surfer.BALL
		and is_equal_approx(run.objects[0].z, 20.0) and run.objects[0].lane == -1.0,
		"Une chute libre dépose un bonus ballon au point d’impact.")
	run.objects.clear()
	run._add_object(0.0, 20.0, "ramp", {"lane_count": 3})
	boss._land_ball(run, 1.0, z)
	_check(run.objects.size() == 1 and run.objects[0].get("collected", false),
		"Un ballon qui frappe le côté d’un tremplin large le détruit sans laisser de bonus.")
	run.objects.clear()
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(run.health == Run.MAX_HEALTH - 0.25 and run.objects.is_empty(),
		"Une chute sur le bus retire un quart de cœur sans laisser de bonus.")
	run.shield_active = true
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(not run.shield_active and run.health == Run.MAX_HEALTH - 0.25 and run.objects.is_empty(),
		"Le bouclier absorbe l’impact du ballon.")
	run.jump_height = 2.0
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(run.health == Run.MAX_HEALTH - 0.25 and run.objects.size() == 1,
		"Un bus suffisamment haut laisse le ballon toucher la route.")


func _test_victory() -> void:
	var run := _start_combat()
	var boss := run.boss as Surfer
	if boss == null:
		return
	_quiet_road(run)
	boss._throw_in = INF
	for hit in boss.max_health:
		run._add_object(run.lane_x, 0.45, Surfer.BALL)
		_drive(run, FRAME)
		_check(run.objects.is_empty() and boss.projectiles.size() == 1
			and boss.projectiles[0].returning and boss.health == boss.max_health - hit,
			"Le bonus est ramassé une fois et le ballon revient en cloche avant les dégâts.")
		_drive(run, Surfer.RETURN_SECONDS + FRAME)
		_check(boss.health == boss.max_health - hit - 1 and boss.projectiles.is_empty(),
			"Chaque retour inflige un seul point de dégâts à l’arrivée.")
	_check(run.phase == "boss_outro" and not boss.active and not run.finished,
		"Le dixième retour déclenche la scène de victoire.")
	_drive(run, boss.outro_seconds + FRAME)
	_check(run.boss == null and run.phase == "driving" and not run.finished,
		"La course continue après la scène de victoire.")


func _test_coop(index: int) -> void:
	var coop := CoopRun.new()
	coop.start(41)
	var driver := coop.camera_run()
	_place(driver, Road.z_for_lap(60) - 0.1, 0.0)
	driver.lap = 59
	coop.step(FRAME, IDLE)
	var boss := driver.boss as Surfer
	_check(boss != null, "Le surfeur arrive aussi dans une course coop.")
	if boss == null:
		return
	for _frame in ceili((boss.entrance_seconds + FRAME) / FRAME):
		coop.step(FRAME, IDLE)
	coop.continue_boss_dialogue()
	_quiet_road(driver)
	boss._throw_in = INF
	var player := coop.players[index]
	var other := coop.players[1 - index]
	var course_z := driver.course_z()
	_place(player, course_z, 0.0, 7.5)
	_place(other, course_z, -1.7)
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	boss._land_ball(driver, player.lane_x, player.road_z)
	_check(player.health == Run.MAX_HEALTH - 0.25 and other.health == Run.MAX_HEALTH,
		"Le ballon atteint le pilote %d à sa profondeur réelle." % (index + 1))
	driver._add_object(player.lane_x, player.road_z - driver.road_z + 0.45, Surfer.BALL)
	for _frame in ceili((Surfer.RETURN_SECONDS + 2.0 * FRAME) / FRAME):
		coop.step(FRAME, IDLE)
	_check(events.count("surfer_ball_pickup") == 1 and boss.health == boss.max_health - 1
		and driver.objects.is_empty(), "Le pilote %d renvoie une fois le ballon partagé." % (index + 1))
