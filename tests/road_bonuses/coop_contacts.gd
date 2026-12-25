extends "fixture.gd"


func check_contacts() -> void:
	_test_coop_crossings()
	_test_coop_radar_jump()
	_test_coop_ghost_contact()
	_test_coop_propulsion_stops()


func _test_coop_crossings() -> void:
	var race := _quiet_coop()
	var first := race.players[0]
	var second := race.players[1]
	first.lane_x = -0.38
	second.lane_x = 0.38
	second.spring_ready = true
	_place(first, "ramp", 0.0)
	for tick in 4:
		race.step(FRAME, NEUTRAL)
	_check(first.jump_height > 0.0 and second.jump_height > first.jump_height and not second.spring_ready
		and first.score - floori(first.distance) == 110 and second.score - floori(second.distance) == 220,
		"Les deux bus utilisent le même tremplin et seul le ressort chargé est consommé")
	race.step(FRAME, [Vector4(1, 0, 0, 0), Vector4.ZERO], 0, Vector2i(0, -1))
	_check(first.spin_axis == Vector3.FORWARD and second.spin_axis == Vector3.UP
		and first.combo_hundredths == 115 and second.combo_hundredths == 115,
		"À 70 km/h sur le même tremplin, J1 fait un tonneau et J2 un 360° avec ressort")

	for width in [2, 5]:
		race = _quiet_coop()
		first = race.players[0]
		second = race.players[1]
		first.lane_x = -2.0
		second.lane_x = 2.0
		second.depth_offset = 0.9
		second.road_z = second._road_z_at_course(first.course_z())
		var ramp := _place(first, "ramp", 3.0, -1.5 if width == 2 else 0.0)
		ramp.lane_count = width
		for tick in 20:
			race.step(FRAME, NEUTRAL)
		_check(first.jump_height > 0.0 and (second.jump_height > 0.0) == (width == 5)
			and first.score - floori(first.distance) == 110
			and second.score - floori(second.distance) == (110 if width == 5 else 0),
			"Le tremplin de %d voies déclenche un seul saut pour chaque bus sur une voie couverte" % width)

	for covered in [1, 5]:
		for fast in [false, true]:
			race = _quiet_coop()
			first = race.players[0]
			second = race.players[1]
			first.lane_x = -2.0
			second.lane_x = 2.0
			first.speed = 80.0 if fast else 68.0
			first.target_speed = first.speed
			first.distance = 500.0
			second.distance = 500.0
			second.depth_offset = 0.9
			second.road_z = second._road_z_at_course(first.course_z())
			var radar := _place(first, "radar", 4.0, -2.0 if covered == 1 else 0.0)
			radar.lane_count = covered
			radar.speed_limit = 70
			var flash_first: Array[Vector2] = []
			var flash_second: Array[Vector2] = []
			first.radar_speeding.connect(func(lane: float, z: float): flash_first.append(Vector2(lane, z)))
			second.radar_speeding.connect(func(lane: float, z: float): flash_second.append(Vector2(lane, z)))
			var origin := Vector2(radar.lane, first.road_z + radar.z)
			for tick in 30:
				race.step(FRAME, NEUTRAL)
			var points := -100 if fast else 100
			_check(first.score - floori(first.distance) == points
				and second.score - floori(second.distance) == (points if covered == 5 else 0)
				and is_equal_approx(first.speed, second.speed),
				"Un radar de %d voie(s) à la vitesse %.0f contrôle chaque bus couvert une fois" % [covered, first.speed])
			_check(flash_first == ([origin] if fast else []) and flash_second == ([origin] if fast and covered == 5 else []),
				"En coop, seuls les excès signalent un éclair à la position commune du portique")
			race.step(FRAME, NEUTRAL)
			_check(first.score - floori(first.distance) == points
				and second.score - floori(second.distance) == (points if covered == 5 else 0),
				"Repasser dans la portée du radar ne double pas ses points")


func _test_coop_radar_jump() -> void:
	var race := _quiet_coop()
	var first := race.players[0]
	var second := race.players[1]
	first.distance = 500.0
	second.distance = 500.0
	first.speed = 80.0
	first.target_speed = 80.0
	second.spring_ready = true
	_place(first, "ramp", 0.1, second.lane_x)
	var radar := _place(first, "radar", 16.0)
	radar.lane_count = 5
	radar.speed_limit = 70
	for tick in 60:
		race.step(FRAME, NEUTRAL)
		if radar.passed:
			break
	_check(radar.passed and second.jump_height > 0.0 and first.jump_height == 0.0
		and first.score - floori(first.distance) == -100 and second.score - floori(second.distance) == 220,
		"En coop, le radar sanctionne le bus au sol et laisse passer celui qui saute au-dessus du portique")


func _test_coop_ghost_contact() -> void:
	for ghost_index in 2:
		var race := _quiet_coop()
		var first := race.players[0]
		var second := race.players[1]
		var ghost := race.players[ghost_index]
		var other := race.players[1 - ghost_index]
		first.lane_x = -0.36
		second.lane_x = 0.36
		_place(first, "ghost", 0.1, ghost.lane_x)
		race.step(FRAME, NEUTRAL)
		var direction := 1.0 if ghost_index == 0 else -1.0
		ghost.world_heading += 0.32 * direction
		for tick in 45:
			if (ghost.lane_x - other.lane_x) * direction >= 0.0:
				break
			race.step(FRAME, NEUTRAL)
		_check((ghost.lane_x - other.lane_x) * direction >= 0.0 and absf(ghost.lane_x - other.lane_x) < 0.09
			and first.impacts.all(func(impact: Dictionary): return impact.type != "coop_bump"),
			"J%d traverse le bus partenaire sous l’effet du fantôme, sans étincelles" % (ghost_index + 1))
		ghost.bonus_remaining = 0.1
		race.step(FRAME, NEUTRAL)
		_check(ghost.active_bonus.is_empty() and absf(ghost.lane_x - other.lane_x) < 0.18,
			"Le fantôme peut expirer pendant le chevauchement sans éjection")
		for tick in 45:
			race.step(FRAME, NEUTRAL)
			if (ghost.lane_x - other.lane_x) * direction > 0.75:
				break
		ghost.world_heading = atan(Run.road_slope(ghost.road_z)) - 0.42 * direction
		var hit := false
		for tick in 45:
			race.step(FRAME, NEUTRAL)
			hit = first.impacts.any(func(impact: Dictionary): return impact.type == "coop_bump")
			if hit:
				break
		_check(hit and ghost.health == Run.MAX_HEALTH and other.health == Run.MAX_HEALTH,
			"La poussée et les étincelles reviennent au contact suivant")


func _test_coop_propulsion_stops() -> void:
	for player_index in 2:
		for kind in ["boost", "rocket"]:
			var race := _quiet_coop()
			var driver := race.camera_run()
			var powered := race.players[player_index]
			var other := race.players[1 - player_index]
			_place(driver, kind, 0.1, powered.lane_x)
			race.step(FRAME, NEUTRAL)
			if kind == "rocket":
				_check(powered.release_spell(), "Fusée déclenchée avant le STOP")
			_check(powered.boost > 0.0 or powered.rocket_remaining > 0.0, "Le bonus de propulsion s’active avant le STOP")
			_place(driver, "stop_sign", 0.1, other.lane_x)
			race.step(FRAME, NEUTRAL)
			_check(other._stop_sign_remaining > 0.0 and powered.boost == 0.0 and powered.rocket_remaining == 0.0,
				"Un STOP touché par l’équipier annule %s de J%d" % [kind, player_index + 1])
			for tick in 132:
				race.step(FRAME, NEUTRAL)
			_check(powered.rocket_grace == 0.0 and powered.speed < Run.INITIAL_TARGET_SPEED and other.speed == powered.speed,
				"Les deux bus reprennent au régulateur après le STOP")

			var station := _quiet_coop()
			driver = station.camera_run()
			powered = station.players[player_index]
			var approach := Run.Road.stop_z(1) - 80.0
			for player in station.players:
				player.road_z = approach
				player.world_heading = atan(Run.road_slope(approach))
			_place(driver, kind, 0.1, powered.lane_x)
			station.step(FRAME, NEUTRAL)
			if kind == "rocket":
				_check(powered.release_spell(), "Fusée déclenchée avant le quai")
			_check(powered.boost > 0.0 or powered.rocket_remaining > 0.0, "Le bonus de propulsion s’active avant le quai")
			var commands: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
			commands[1 - player_index].w = 1.0
			station.step(FRAME, commands)
			_check(powered.phase == "pulling_in" and powered.boost == 0.0 and powered.rocket_remaining == 0.0,
				"L’arrêt au quai annule %s de J%d dès l’approche" % [kind, player_index + 1])
