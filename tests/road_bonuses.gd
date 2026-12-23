extends SceneTree

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Snowplow := preload("res://view/snowplow.gd")
const Scene := preload("res://arcade.tscn")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
const PICKUP_POINTS := {"boost": 105, "ticket": 126, "spring": 53, "shock_absorber": 53, "repair": 74,
	"bumper": 53, "shield": 53, "snowflake": 53, "ghost": 53, "rocket": 0, "alien": 53, "balloon": 53,
	Run.AttackSpell.SAW: 53, Run.AttackSpell.EAGLE: 53, Run.Surfer.BALL: 53,
	"warp": 53, "super_spring": 53, "super_shield": 53, "jump": 53, "double_jump": 53,
	"magnet": 53, "super_magnet": 53, "bike": 53, "super_bike": 53, "super_saw": 53,
	"super_eagle": 53, "mega_eagle": 53}

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _quiet_run() -> Run:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	return run


func _quiet_coop() -> CoopRun:
	var race := CoopRun.new()
	race.start(27)
	var driver := race.camera_run()
	driver.objects.clear()
	driver._traffic._next_spawn = INF
	driver._next_road_item_z = INF
	return race


func _place(run: Run, kind: String, z := 0.1, lane := 0.0) -> Dictionary:
	run._object_id += 1
	var object := {"id": run._object_id, "type": kind, "lane": lane, "z": z, "passed": false}
	run.objects.append(object)
	return object


func _collect(run: Run, kind: String) -> void:
	_place(run, kind, 0.1, run.lane_x)
	run.step(FRAME, 0.0, false)


func _test_pickup_combo() -> void:
	for kind: String in Run.LOOT_WEIGHTS:
		var run := _quiet_run()
		_collect(run, kind)
		_check(run.combo_hundredths == 105, "Le ramassage de %s ajoute 0,05 au combo" % kind)
		run.step(FRAME, 0.0, false)
		_check(run.combo_hundredths == 105, "Le ramassage de %s ne compte qu’une fois" % kind)


func _test_rocket_pickups() -> void:
	for kind: String in Run.LOOT_WEIGHTS:
		var run := _quiet_run()
		_collect(run, "rocket")
		_check(run.rocket_remaining == 0.0 and run.release_spell(), "La fusée attend la commande du pilote")
		var fuel := run.rocket_remaining
		var distance := run.distance
		_collect(run, kind)
		_check(run.combo_hundredths == 110, "%s est ramassé pendant la propulsion" % kind)
		match kind:
			"alien":
				_check(run.rocket_remaining > 0.0 and not run.alien_transport_active(),
					"La soucoupe est stockée pendant la propulsion")
				_check(run.release_spell() and run.rocket_remaining == 0.0 and run.alien_transport_active(),
					"La soucoupe prend le relais de la fusée à l’activation")
			"rocket":
				_check(run.rocket_remaining < fuel and run.release_spell() and run.rocket_remaining == fuel,
					"Le pilote peut relancer une seconde fusée pendant la propulsion")
			_:
				_check(run.rocket_remaining > 0.0 and is_equal_approx(run.rocket_remaining, fuel - (run.distance - distance)),
					"La fusée continue de se consommer normalement après le ramassage de %s" % kind)
				var speed_before := run.speed
				run.step(FRAME, 0.0, false)
				_check(run.speed > speed_before, "La fusée continue d’accélérer après le ramassage de %s" % kind)
	var run := _quiet_run()
	run.rocket_grace = 1.0
	_collect(run, "shock_absorber")
	_check(run.active_bonus == "shock_absorber" and is_equal_approx(run.rocket_grace, 1.0 - FRAME),
		"L’amortisseur s’active pendant la protection de la fusée")


func _test_coop_rocket_pickups() -> void:
	for rocket_owner in 2:
		for pickup_owner in 2:
			for kind: String in ["shock_absorber", "alien"]:
				var race := _quiet_coop()
				var driver := race.camera_run()
				var powered := race.players[rocket_owner]
				var collector := race.players[pickup_owner]
				_place(driver, "rocket", 0.1, powered.lane_x)
				race.step(FRAME, NEUTRAL)
				_check(powered.release_spell() and powered.rocket_remaining > 0.0, "J%d démarre la fusée commune" % (rocket_owner + 1))
				_place(driver, kind, 0.1, collector.lane_x)
				race.step(FRAME, NEUTRAL)
				if kind == "alien":
					_check(powered.rocket_remaining > 0.0 and not collector.alien_transport_active(),
						"J%d stocke sa soucoupe pendant la propulsion de J%d" % [pickup_owner + 1, rocket_owner + 1])
					_check(collector.release_spell() and powered.rocket_remaining == 0.0 and collector.alien_transport_active(),
						"La soucoupe de J%d coupe la fusée de J%d" % [pickup_owner + 1, rocket_owner + 1])
				else:
					var speed_before := powered.speed
					race.step(FRAME, NEUTRAL)
					_check(collector.active_bonus == kind and powered.rocket_remaining > 0.0
						and powered.speed > speed_before and race.players[0].speed == race.players[1].speed,
						"L’amortisseur de J%d se cumule avec la fusée de J%d" % [pickup_owner + 1, rocket_owner + 1])


func _test_coop_pickups() -> void:
	_check(Run.LOOT_WEIGHTS.size() == PICKUP_POINTS.size(), "Chaque bonus de route a une vérification coop")
	for player_index in 2:
		for kind: String in Run.LOOT_WEIGHTS:
			var race := _quiet_coop()
			var driver := race.camera_run()
			var player := race.players[player_index]
			var other := race.players[1 - player_index]
			var events := []
			var other_events := []
			player.event_happened.connect(func(event: String, points: int): events.append([event, points]))
			other.event_happened.connect(func(event: String, points: int): other_events.append([event, points]))
			player.depth_offset = 7.0
			player.road_z = player._road_z_at_course(0.0)
			player.health = 1.5
			var item := _place(driver, kind, player.road_z - driver.road_z + 0.1, player.lane_x)
			var barrier := {}
			var car := {}
			if kind == "snowflake":
				barrier = _place(driver, "barrier", float(item.z) + 22.0, other.lane_x)
				car = driver._traffic.add_vehicle("car", -1, other.lane_x, float(item.z) + 27.0)
				_place(driver, "cone", float(item.z) + 22.0, player.lane_x)
				driver._traffic.add_vehicle("car", -1, player.lane_x, float(item.z) + 27.0)
			race.step(FRAME, NEUTRAL)
			_check(events == [["jump_stored" if kind == "jump" else kind, PICKUP_POINTS[kind]]] and other_events.is_empty()
				and player.combo_hundredths == 105 and other.combo_hundredths == 100
				and not item in player.world_driver().objects and player.world_driver()._loot_ready_z.has(kind),
				"%s est ramassé une seule fois et crédité seulement à J%d" % [kind, player_index + 1])
			match kind:
				"boost", "rocket":
					if kind == "rocket":
						_check(player.release_spell(), "Le pilote choisit le départ de la fusée")
					var speed_before := player.speed
					race.step(FRAME, NEUTRAL)
					var powered := player.rocket_remaining > 0.0 if kind == "rocket" else player.boost > 0.0
					_check(powered and player.speed > speed_before and is_equal_approx(other.speed, player.speed),
						"%s ramassé par J%d accélère les deux joueurs" % [kind, player_index + 1])
				"repair":
					_check(player.health == 2.5 and other.health == Run.MAX_HEALTH, "La réparation rend un cœur au pilote")
				"spring":
					_check(player.spring_ready and not other.spring_ready, "Le ressort est chargé pour le bon pilote")
				"shield":
					_check(player.shield_active and not other.shield_active, "Le bouclier protège le bus qui le ramasse")
				"bumper":
					_check(player.bumper_health == 1.0 and other.bumper_health == 0.0, "Le pare-choc équipe le bon bus")
				"ghost", "shock_absorber":
					_check(player.active_bonus == kind and player.bonus_remaining == Run.BONUS_METRES[kind]
						and other.active_bonus.is_empty(), "%s a sa durée habituelle et agit sur le bon bus" % kind)
				"snowflake":
					_check(player.snowplow.is_empty() and player.release_spell(),
						"Le flocon de J%d attend l’activation" % (player_index + 1))
					race.step(FRAME, NEUTRAL)
					_check(not player.snowplow.is_empty() and other.snowplow.is_empty()
						and driver.objects == [barrier] and driver.traffic == [car]
						and player.snowplow.objects.size() == 1 and player.snowplow.traffic.size() == 1,
						"Le chasse-neige de J%d laisse les obstacles et le trafic devant l’autre bus" % (player_index + 1))
				"alien":
					_check(not player.alien_transport_active() and player.release_spell(),
						"La soucoupe de J%d attend l’activation" % (player_index + 1))
					race.step(FRAME, NEUTRAL)
					var player_lane := player.lane_x
					var other_lane := other.lane_x
					_check(race.camera_run() == driver and player.alien_ride.get("phase") == "approach"
						and other.alien_ride == player.alien_ride, "Une soucoupe approche des deux bus à l’activation")
					for tick in 6:
						if player.alien_ride.phase == "lift":
							break
						race.step(0.2, NEUTRAL)
					var car_during_lift := driver._traffic.add_vehicle("car", -1, other.lane_x, other.road_z - driver.road_z)
					race.step(FRAME, NEUTRAL)
					_check(player.alien_ride.phase == "lift" and other.alien_transport_active()
						and player.jump_height > 0.0 and is_equal_approx(other.jump_height, player.jump_height)
						and other.health == Run.MAX_HEALTH and not car_during_lift.has("impact"),
						"Les deux bus sont aspirés à la même hauteur et à l’abri du trafic")
					for tick in 6:
						if player.alien_ride.phase == "carry":
							break
						race.step(0.2, NEUTRAL)
					_check(player.alien_ride.phase == "carry" and other.alien_ride.get("phase") == "carry"
						and is_equal_approx(player.jump_height, Run.AlienRide.CARRIED_HEIGHT)
						and is_equal_approx(other.jump_height, player.jump_height),
						"Les deux bus voyagent à bord de la même soucoupe")
					for tick in 220:
						if player.alien_ride.phase == "drop":
							break
						race.step(0.2, NEUTRAL)
					var marker := Run.Road.z_for_lap(2)
					_check(player.alien_ride.phase == "drop" and player.jump_height > 0.0 and player.speed == 0.0
						and other.alien_ride.get("phase") == "drop" and is_equal_approx(other.jump_height, player.jump_height)
						and player.lap == 2 and other.lap == 2 and is_equal_approx(player.course_z(), marker)
						and is_equal_approx(other.course_z(), marker) and player.depth_offset == 7.0 and other.depth_offset == 0.0,
						"La soucoupe redépose les deux bus ensemble à la borne commune malgré leurs placements différents")
					for tick in 220:
						if not player.alien_transport_active():
							break
						race.step(0.2, NEUTRAL)
					_check(player.alien_ride.phase == "depart" and player.jump_height == 0.0 and player.lap == 2
						and other.jump_height == 0.0 and not other.alien_transport_active()
						and absf(player.lane_x - player_lane) < 0.01 and absf(other.lane_x - other_lane) < 0.01
						and other.lap == player.lap and is_equal_approx(other.course_z(), player.course_z()),
						"Les deux bus reprennent la conduite à la même borne avec leur placement respectif")
					var team_events := events + other_events
					_check(team_events.count(["alien_bonus", 0]) == 1 and team_events.count(["alien_bonus_drop", 0]) == 1,
						"Les deux bus partagent le même signal sonore au décollage et à l’atterrissage")
					var next_driver := race.players[1]
					next_driver._encounter({"type": "stop_sign"})
					race.step(FRAME, NEUTRAL)
					_check(race.camera_run() == next_driver and next_driver.braking
						and next_driver.alien_ride.get("phase") == "depart",
						"La soucoupe termine son départ quand J2 déclenche le freinage commun")

	var race := _quiet_coop()
	var first := race.players[0]
	var second := race.players[1]
	first.lane_x = -0.38
	second.lane_x = 0.38
	_place(first, "ticket")
	race.step(FRAME, NEUTRAL)
	_check(first.combo_hundredths + second.combo_hundredths == 205 and first.objects.is_empty(),
		"Deux bus qui touchent simultanément un ticket ne le ramassent qu’une fois")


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


func _sample_loot(run: Run, z: float, draws: int) -> Dictionary:
	var counts := {}
	for draw in draws:
		var kind := run._roll_road_loot(z)
		counts[kind] = counts.get(kind, 0) + 1
	return counts


func _test_loot_weights() -> void:
	const DRAWS := 20000
	var run := Run.new(true, false)
	run.start(27)
	run.objects.clear()
	var counts := _sample_loot(run, 200.0, DRAWS)
	for kind: String in Run.EPIC_SPELLS:
		_check(not counts.has(kind) and run._roll_road_loot(200.0, [kind]).is_empty()
			and not run._add_object(0.0, 25.0, kind), "%s reste réservé à AIRSTYLE" % kind)
	_check(counts.size() == Run.LOOT_WEIGHTS.size(), "Le tirage peut fournir tous les bonus de route")
	var total_weight := 0
	for weight: int in Run.LOOT_WEIGHTS.values():
		total_weight += weight
	for kind: String in Run.LOOT_WEIGHTS:
		var percentage := 100.0 * int(counts.get(kind, 0)) / DRAWS
		var expected := 100.0 * int(Run.LOOT_WEIGHTS[kind]) / total_weight
		_check(absf(percentage - expected) < 1.1,
			"La fréquence de %s correspond à son poids (%.2f %%)" % [kind, percentage])
	run.start(27)
	run.objects.clear()
	_check(counts == _sample_loot(run, 200.0, DRAWS), "Relancer une graine reproduit les tirages des bonus")


func _test_loot_cooldown() -> void:
	var run := _quiet_run()
	var queued := _place(run, "ticket", 65.0, 1.0)
	var separation := Run.LOOT_COOLDOWN_METRES + 2.0 * Run.LOOT_CONTACT_MARGIN
	_check(not _sample_loot(run, 65.0 + separation - 1.0, 500).has("ticket")
		and _sample_loot(run, 65.0 + separation, 500).has("ticket"),
		"Un ticket préchargé réserve sa zone jusqu’à la marge de contact")
	queued.passed = true
	_check(run._loot_ready_z.is_empty() and _sample_loot(run, 100.0, 500).has("ticket"),
		"Un bonus manqué ne déclenche aucune recharge")
	run.objects.clear()
	_collect(run, "ticket")
	var pickup_z := run.road_z
	var eligible_from := Run.LOOT_COOLDOWN_METRES + Run.LOOT_CONTACT_MARGIN
	var close_loot := _sample_loot(run, eligible_from - 1.0, 500)
	_check(run._loot_ready_z.get("ticket") == pickup_z + Run.LOOT_COOLDOWN_METRES
		and not close_loot.has("ticket") and close_loot.has("boost")
		and _sample_loot(run, eligible_from, 500).has("ticket"),
		"Le ramassage bloque seulement ce type de bonus jusqu’à la distance prévue")
	run.speed = 0.0
	run.target_speed = 0.0
	for frame in 75:
		run.step(0.2, 0.0, false)
	_check(run.road_z == pickup_z and not _sample_loot(run, 100.0, 500).has("ticket"),
		"Le délai reste actif tant que le bus ne parcourt pas la route")
	run.start(27)
	_check(run._loot_ready_z.is_empty(), "Une nouvelle course réinitialise les délais de recharge")


func _test_alien_cooldown() -> void:
	var run := _quiet_run()
	var landing := Run.Road.z_for_lap(run.lap + 1)
	run.depth_offset = Run.SOLO_DEPTH_OFFSET
	run.road_z = run._road_z_at_course(0.0)
	_collect(run, "alien")
	_check(run.release_spell() and run.alien_transport_active()
		and run._loot_ready_z.get("alien") == landing + Run.LOOT_COOLDOWN_OVERRIDES.alien,
		"La recharge du transport Alien s’étend au-delà de la borne d’atterrissage")
	for tick in 220:
		if run.alien_ride.phase == "drop":
			break
		run.step(0.2, 0.0, false)
	_check(run.lap == 2 and run.alien_ride.phase == "drop" and is_equal_approx(run.course_z(), landing)
		and run.depth_offset == Run.SOLO_DEPTH_OFFSET, "En solo, la soucoupe atteint la borne avec un placement avancé")


func _measure_jump(run: Run, speed := Run.INITIAL_TARGET_SPEED) -> Dictionary:
	var events := []
	var record := func(kind: String, points: int): events.append([kind, points])
	run.event_happened.connect(record)
	run.speed = speed
	run.target_speed = run.speed
	# Partir du centre à vitesse constante, même après l’essai sur l’accotement.
	run.lane_x = 0.0
	run.world_heading = atan(Run.road_slope(run.road_z))
	run._update_wheel_contact()
	run.combo_hundredths = Run.BASE_COMBO_HUNDREDTHS
	_place(run, "ramp", 0.0, run.lane_x)
	const STEP := 1.0 / 240.0
	run.step(STEP, 0.0, false)
	var spring_ready_at_takeoff := run.spring_ready
	var takeoff := run.distance
	var started := run.time
	var peak := run.jump_height
	for frame in 720:
		if run.jump_height == 0.0:
			break
		run.step(STEP, 0.0, false)
		peak = maxf(peak, run.jump_height)
	run.event_happened.disconnect(record)
	return {"peak": peak, "distance": run.distance - takeoff, "duration": run.time - started,
		"event": events.front() if events else [],
		"spring_ready_at_takeoff": spring_ready_at_takeoff}


func _verify_expiry(run: Run, length: float) -> void:
	var remaining := run.bonus_remaining
	var before := run.distance
	_check(is_equal_approx(remaining, length), "Le bonus démarre avec %d m restants" % length)
	for frame in 2400:
		if run.active_bonus.is_empty():
			break
		run.step(FRAME, 0.0, false)
	_check(run.active_bonus.is_empty() and run.bonus_remaining == 0.0
		and run.distance - before >= remaining - 0.001 and run.distance - before < remaining + 0.6,
		"Le bonus expire après la distance annoncée")


func _test_flight() -> void:
	var normal := _measure_jump(_quiet_run())
	var run := _quiet_run()
	_collect(run, "bumper")
	_collect(run, "shield")
	_collect(run, "spring")
	_check(run.spring_ready and run.active_bonus.is_empty() and run.shield_active and run.bumper_health == 1.0,
		"Le ressort se charge sans annuler le bouclier ni le pare-choc")
	var armed_at := run.distance
	for frame in 220:
		run.step(0.2, 0.0, false)
		if run.distance > armed_at + 500.0:
			break
	_check(run.distance > armed_at + 500.0 and run.spring_ready, "Le ressort reste chargé au-delà de 500 m")
	_collect(run, "spring")
	_collect(run, "shock_absorber")
	_check(run.spring_ready and run.active_bonus == "shock_absorber" and run.bonus_remaining == 300.0,
		"L’amortisseur et le ressort peuvent être actifs simultanément")
	_collect(run, "pothole")
	_check(run.health == 3.0 and run.bumper_health == 1.0 and not run.flat, "L’amortisseur ignore les nids-de-poule")
	var spring := _measure_jump(run)
	_check(absf(normal.peak - 2.99) < 0.02 and absf(normal.distance - 16.3) < 0.2,
		"À 70 km/h, un tremplin ordinaire reste proche de 3 m de haut et 16 m de portée")
	_check(absf(spring.peak - 6.72) < 0.02 and absf(spring.distance - 47.6) < 0.2
		and absf(spring.duration - 2.45) < 0.01, "À 70 km/h, le ressort laisse 2,45 s pour les figures sur environ 48 m")
	_check(normal.event == ["jump", 110] and spring.event == ["spring_jump", 220] and not spring.spring_ready_at_takeoff,
		"Le ressort se consomme au décollage et double les points du saut")
	var damped := _measure_jump(run)
	_check(absf(damped.peak - 0.25 * normal.peak) < 0.02 and damped.distance < 0.3 * normal.distance
		and damped.event == ["jump", 110], "Le ressort ne se cumule pas et l’amortisseur réduit le saut suivant")
	_collect(run, "shock_absorber")
	_verify_expiry(run, 300.0)
	_collect(run, "spring")
	run.start(27)
	_check(not run.spring_ready, "Une nouvelle course réinitialise le ressort")


func _test_rocket_jumps() -> void:
	var run := _quiet_run()
	_collect(run, "rocket")
	_collect(run, "spring")
	_check(run.release_spell(), "La fusée démarre avant le tremplin")
	var spring := _measure_jump(run, Run.ROCKET_SPEED)
	_check(absf(spring.peak - 7.5) < 0.01 and absf(spring.distance - 120.0) < 0.4
		and absf(spring.duration - 1.44) < 0.01 and run.speed == Run.ROCKET_SPEED,
		"À 300 km/h, le ressort culmine à 7,5 m et porte à 120 m sans freiner la fusée")
	_collect(run, "super_spring")
	run.store_spell("double_jump")
	_check(run.release_spell(), "Première impulsion renforcée sous fusée")
	for frame in 43:
		run.step(FRAME, 0.0, false)
	var peak := run.jump_height
	var start := run.distance
	_check(peak > 7.49 and run.release_spell() and run.jump_height == peak,
		"La seconde impulsion repart du sommet de la première sans déplacement instantané")
	for frame in 100:
		run.step(FRAME, 0.0, false)
		peak = maxf(peak, run.jump_height)
		if run.jump_height == 0.0:
			break
	_check(absf(peak - 9.0) < 0.01 and run.jump_height == 0.0 and run.distance - start < 121.5,
		"Le double saut avec SUPER ressort et fusée plafonne à 9 m et retombe en 120 m après la relance")
	var race := _quiet_coop()
	var jumper := race.players[1]
	for player in race.players:
		player.speed = Run.BOOST_SPEED
	jumper.spring_ready = true
	_place(race.camera_run(), "ramp", 0.1, jumper.lane_x)
	race.step(FRAME, NEUTRAL)
	start = jumper.distance
	race.players[0].store_spell("rocket")
	_check(jumper.jump_height > 0.0 and race.players[0].release_spell(), "J1 déclenche la fusée pendant le saut de J2")
	for frame in 150:
		race.step(FRAME, NEUTRAL)
		if jumper.jump_height == 0.0:
			break
	_check(jumper.jump_height == 0.0 and jumper.distance - start < 121.5 and jumper.speed > 220.0,
		"La limite de portée tient aussi compte de l’accélération du coéquipier en vol")


func _test_trick_combo() -> void:
	var run := _quiet_run()
	var events: Array = []
	run.event_happened.connect(func(kind: String, points: int): events.append([kind, points]))
	run.speed = 85.0
	run.target_speed = 85.0
	_place(run, "ramp", 0.0)
	run.step(FRAME, 0.0, false)
	_check(run.jump_height > 0.0 and run.combo_hundredths == 110 and events == [["jump", 110]],
		"Le tremplin ajoute 0,1 au combo au décollage")
	run.step(FRAME, 1.0, false)
	run.step(FRAME, -1.0, false)
	_check(run.spin_axis == Vector3.FORWARD and run.combo_hundredths == 115
		and events == [["jump", 110], ["spin", 58]],
		"Un changement immédiat de direction n’interrompt pas la figure et ne double pas le gain")
	for frame in 20:
		run.step(FRAME, 0.0, false)
	run.step(FRAME, 0.0, false, 1.0)
	_check(run.spin_axis == Vector3.FORWARD and events.size() == 2, "Le salto attend la fin du tonneau")
	for frame in 6:
		run.step(FRAME, 0.0, false, 1.0)
	_check(run.spin_axis == Vector3.LEFT and run.combo_hundredths == 120 and events.back() == ["spin", 60],
		"Le salto enchaîné rapporte ses propres points et ajoute 0,05 au combo")
	for frame in 28:
		run.step(FRAME, -1.0 if frame % 2 else 1.0, false)
	_check(run.jump_height == 0.0 and run.spin_axis == Vector3.ZERO and run.spin_angle == 0.0
		and events.size() == 3, "Marteler les touches ne prolonge ni le saut ni le combo")
	# Il reste 0,804 s au premier appui. Les deux tours tiennent en 0,80 s.
	run = _quiet_run()
	run.speed = 73.0
	run._take_off()
	run.step(0.05, 0.0, false)
	for frame in 30:
		run.step(FRAME, 1.0, false, 1.0 if frame == 22 else 0.0)
	_check(run.spin_axis == Vector3.LEFT and run.combo_hundredths == 120,
		"Un appui anticipé est honoré même quand la fin du tour tombe entre deux images")


func _test_trick_inputs() -> void:
	var run := _quiet_run()
	run.speed = 90.0
	run.spring_ready = true
	_place(run, "ramp", 0.0)
	for frame in 4:
		run.step(FRAME, 0.0, false, 1.0)
	_check(run.can_spin and run.combo_hundredths == 110, "Accélérer avant le tremplin ne déclenche pas de salto")
	for frame in 32:
		run.step(FRAME, -1.0, false, 1.0)
	_check(run.can_spin and run.combo_hundredths == 115, "Un seul tonneau sur un appui maintenu en diagonale")
	run.step(FRAME, 0.0, false, 1.0)
	_check(run.can_spin, "Relâcher un axe ne relance pas l’autre")
	run.request_dodge(-1)
	_check(run.spin_axis == Vector3.UP and not run.dodging, "Le drift en l’air conserve le 360° horizontal")
	run.store_spell("alien")
	_check(run.release_spell() and run.spin_axis == Vector3.ZERO and not run.can_spin,
		"La soucoupe annule la figure en cours")


func _test_trick_airtime() -> void:
	var run := _quiet_run()
	run.speed = 30.0
	run.spring_ready = true
	run.active_bonus = "shock_absorber"
	run._take_off()
	run.request_dodge(1)
	_check(run.spin_axis == Vector3.DOWN and run.combo_hundredths == 115,
		"À faible vitesse, le ressort permet un 360° même avec un amortisseur")

	run = _quiet_run()
	run.speed = 300.0
	run.active_bonus = "shock_absorber"
	run._take_off()
	run.step(FRAME, 0.0, false, -1.0)
	_check(not run.can_spin and run.spin_axis == Vector3.ZERO and run.combo_hundredths == 110,
		"Même à 300 km/h, un saut amorti reste trop court pour une figure")

	run = _quiet_run()
	_collect(run, "ramp")
	for frame in 32:
		run.step(FRAME, 0.0, false)
	run.step(FRAME, 1.0, false)
	_check(run.jump_height > 0.0 and not run.can_spin and run.spin_axis == Vector3.ZERO
		and run.combo_hundredths == 110, "Un appui trop tardif ne déclenche ni figure ni bonus")


func _test_coop_tricks() -> void:
	var race := _quiet_coop()
	var first := race.players[0]
	var second := race.players[1]
	for player in race.players:
		player.road_z = Run.Road.stop_z(1) - 65.0
		player.speed = 90.0
		player._take_off()
	race.step(FRAME, [Vector4(1, 0, 0, 0), Vector4(0, 0, -1, 1)])
	_check(first.phase == "driving" and first.spin_axis == Vector3.FORWARD and second.spin_axis == Vector3.RIGHT
		and first.combo_hundredths == 115 and second.combo_hundredths == 115,
		"À proximité du quai, J1 fait un tonneau et J2 un salto arrière sans demander l’arrêt")
	first.health = 1.0
	first._hit_traffic("bus", 1.0)
	var score := first.score
	race.step(FRAME, [Vector4(0, 1, 1, 0), Vector4.ZERO])
	_check(first.phase == "crashing" and first.spin_axis == Vector3.LEFT and first.score == score
		and race.camera_run() == second and not second.braking and second.spin_axis == Vector3.RIGHT,
		"Le pilote accidenté peut encore faire un salto sans agir sur son équipier ni sur son score")
	race.step(FRAME, [Vector4.ZERO, Vector4(0, 1, 0, 0)])
	_check(second.phase == "pulling_in", "Le frein permet toujours de demander l’arrêt pendant un saut")


func _test_ghost() -> void:
	var run := _quiet_run()
	_collect(run, "spring")
	_collect(run, "ghost")
	_check(run.active_bonus == "ghost" and run.bonus_remaining == 200.0, "Le fantôme s’active pour 200 m")
	_place(run, "ramp", 0.0)
	_place(run, "barrier")
	_place(run, "bumper")
	var car := run._traffic.add_vehicle("car", -1, 0.0, 0.0)
	var bus := run._traffic.add_vehicle("bus", -1, 0.0, 2.0)
	var bonus := run.score - floori(run.distance)
	var combo := run.combo_hundredths
	run.step(FRAME, 0.0, false)
	_check(run.health == 3.0 and run.jump_height == 0.0 and run.spring_ready and run.bumper_health == 0.0 and not car.has("impact")
		and not bus.has("impact") and run.score - floori(run.distance) == bonus and run.combo_hundredths == combo,
		"Le fantôme traverse les tremplins, obstacles, véhicules et objets à ramasser en conservant le ressort")
	run = _quiet_run()
	_collect(run, "ghost")
	_verify_expiry(run, 200.0)
	_collect(run, "barrier")
	_check(run.health == 2.75, "Les collisions reviennent à l’expiration du fantôme")


func _test_snowplow() -> void:
	var run := _quiet_run()
	_collect(run, "spring")
	_collect(run, "snowflake")
	run.lane_x = 0.5
	var limit := Run.Road.z_at_distance(Run.Road.metres_at_z(run.road_z) + 80.0) - run.road_z
	var cone := _place(run, "cone", 18.0, 0.0)
	var ramp := _place(run, "ramp", limit - 0.01, 1.0)
	var outside := _place(run, "barrier", limit + 0.01, 1.0)
	var edge := _place(run, "barrier", 20.0, -0.5)
	var car := run._traffic.add_vehicle("car", -1, 1.0, 33.0)
	_check(run.snowplow.is_empty() and run.release_spell(), "Le flocon déclenche le chasse-neige à l’activation")
	run.step(FRAME, 0.0, false)
	_check(run.spring_ready and run.active_bonus.is_empty() and is_equal_approx(run.snowplow.end_z - run.snowplow.z, limit)
		and is_equal_approx(run.snowplow.duration, 1.6), "Le flocon conserve le ressort et dégage 80 m à 180 km/h")
	_check(not cone in run.objects and not ramp in run.objects and run.objects == [outside, edge] and not car in run.traffic
		and run.snowplow.objects.size() == 2 and run.snowplow.traffic.size() == 1,
		"Le chasse-neige retire les objets et véhicules de la distance annoncée")
	var entering := run._traffic.add_vehicle("bus", 1, 1.0, -0.1)
	run.step(0.2, 0.0, false)
	_check(not entering in run.traffic and run.snowplow.traffic.size() == 2,
		"Le trafic entrant dans la portion dégagée est aussi retiré")
	var debris := Snowplow.displaced(run, "objects", false)
	_check(debris.size() == 2 and debris[0].get("height", 0.0) == 0.0,
		"Le cône à 18 m reste au sol après 10 m de passage du chasse-neige")
	run.step(0.2, 0.0, false)
	debris = Snowplow.displaced(run, "objects", false)
	_check(debris.size() == 2 and debris[0].get("height", 0.0) > 0.0 and debris[0].lane < cone.lane,
		"Le premier obstacle est projeté à gauche du centre de la lame quand elle l’atteint")
	run.lane_x = -1.0
	run._add_object(-1.0, 12.0, "barrier")
	run._add_object(1.49, 12.0, "cone")
	_check(run.objects.back().lane == -1.0 and run.snowplow.objects.back().lane == 1.49,
		"Après un déplacement, les nouveaux obstacles sont triés selon le couloir du lancement")
	run.start(27)
	_check(run.snowplow.is_empty(), "Une nouvelle course réinitialise le chasse-neige")


func _test_bumper() -> void:
	var run := _quiet_run()
	_collect(run, "bumper")
	_collect(run, "barrier")
	_check(run.health == 3.0 and run.bumper_health == 0.75, "Le pare-choc absorbe un quart avant les cœurs")
	run.health = 2.0
	_collect(run, "repair")
	_check(run.health == 3.0 and run.bumper_health == 0.75, "Le bonus de réparation ne répare que les cœurs")
	for frame in 50:
		run.step(0.2, 0.0, false)
	_check(run.bumper_health == 0.75, "Le pare-choc n’expire pas avec la distance")
	_collect(run, "rockfall")
	var events := []
	run.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	_collect(run, "rockfall")
	_check(run.health == 2.75 and run.bumper_health == 0.0 and events.count("bumper_used") == 1,
		"Les dégâts excédentaires passent aux cœurs et le pare-choc ne casse qu’une fois")


func _test_scene() -> void:
	var scene := Scene.instantiate()
	scene.storage_dir = "user://test-road-bonuses"
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.screen = scene.Screen.DRIVING
	scene._show_drive()
	var run: Run = scene.run
	run.event_happened.disconnect(scene._on_event)
	run.start(27)
	run.objects.clear()
	run._next_road_item_z = INF
	run._traffic._next_spawn = INF
	_collect(run, "bumper")
	_collect(run, "spring")
	var road := scene.get_node("Road")
	road.render_run(run)
	scene._refresh_hud(run, 0.0)
	_check(scene.get_node("%Life").custom_minimum_size.x == 148.0 and "Pare-choc" in scene.get_node("%Life").tooltip_text,
		"Le pare-choc est affiché à côté des trois cœurs")
	_check(scene.get_node("%Effect").text == "Ressort prêt", "Le HUD indique la charge du ressort")
	var barrier := _place(run, "barrier", 12.0)
	_collect(run, "snowflake")
	_check(run.release_spell(), "Le flocon est disponible en course")
	road.render_run(run)
	_check(road._snowplow.visible and road._visible_props.has(barrier.id), "Le camion et l’obstacle à projeter sont rendus ensemble")
	var initial_truck_z: float = run.road_z - road._snowplow.position.z
	run.step(0.2, 0.0, false)
	road.render_run(run)
	var truck_z: float = run.road_z - road._snowplow.position.z
	_check(is_equal_approx(Run.Road.metres_at_z(truck_z) - Run.Road.metres_at_z(initial_truck_z), 10.0),
		"Le camion parcourt 10 m en 0,2 s")
	run.step(0.1, 0.0, false)
	road.render_run(run)
	_check(road._visible_props.has(barrier.id) and road._visible_props[barrier.id].position.y > 0.0,
		"La vue met en l’air l’objet dégagé par le chasse-neige")
	var snowplow: Snowplow = road._snowplow
	var beacon: SpotLight3D = snowplow._beacons.front() if snowplow._beacons.size() == 2 else null
	var initial_beacon_angle := beacon.rotation.y if beacon else 0.0
	for frame in 6:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	var before_takeoff := snowplow.position
	_check(snowplow.visible and beacon != null and beacon.light_energy > 0.0
		and not is_equal_approx(beacon.rotation.y, initial_beacon_angle), "Les deux projecteurs du chasse-neige tournent en course")
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(snowplow.visible and snowplow.position.y > before_takeoff.y and snowplow.position.z < before_takeoff.z,
		"Le chasse-neige continue vers l’avant et s’élève après les 80 m")
	run.road_z = run.snowplow.end_z + 1.0
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(snowplow.visible and not run.snowplow.is_empty(), "Dépasser la zone dégagée laisse le chasse-neige finir son vol")
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(not snowplow.visible and run.snowplow.is_empty(), "Le chasse-neige est retiré après son envol")
	run.start(27)
	_collect(run, "rocket")
	_check(run.release_spell(), "Fusée déclenchée pour le HUD")
	_collect(run, "shock_absorber")
	scene._refresh_hud(run, 0.0)
	var status: String = scene.get_node("%Effect").text
	_check(status.begins_with("Fusée · ") and "Amortisseur · " in status,
		"Le HUD affiche les distances restantes de la fusée et de l’amortisseur")
	run.start(27)
	_collect(run, "ramp")
	scene._refresh_hud(run, 0.0)
	_check(run.can_spin and "Salto" in scene.get_node("%Effect").text,
		"Le HUD propose les figures dès le décollage à la vitesse de départ")
	run.step(FRAME, 0.0, false, -1.0)
	scene._refresh_hud(run, 0.0)
	_check(run.spin_axis == Vector3.RIGHT and scene.get_node("%Effect").text == "Salto arrière · +58 pts",
		"Le salto à 70 km/h rapporte les points annoncés en vol")
	root.remove_child(scene)
	scene.free()


func _test() -> void:
	_test_pickup_combo()
	_test_rocket_pickups()
	_test_coop_rocket_pickups()
	_test_coop_pickups()
	_test_coop_crossings()
	_test_coop_radar_jump()
	_test_coop_ghost_contact()
	_test_coop_propulsion_stops()
	_test_loot_weights()
	_test_loot_cooldown()
	_test_alien_cooldown()
	_test_flight()
	_test_rocket_jumps()
	_test_trick_combo()
	_test_trick_inputs()
	_test_trick_airtime()
	_test_coop_tricks()
	_test_ghost()
	_test_snowplow()
	_test_bumper()
	_test_scene()
	await process_frame
	if not _failed:
		print("Bonus de route vérifiés en solo et en coop : ramassages, recharges, tremplins, radars, effets et HUD.")
	quit(1 if _failed else 0)
