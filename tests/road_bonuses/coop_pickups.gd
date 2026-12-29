extends "fixture.gd"

const PICKUP_POINTS := {"boost": 105, "ticket": 126, "spring": 53, "shock_absorber": 53, "repair": 74,
	"bumper": 53, "shield": 53, "snowflake": 53, "ghost": 53, "rocket": 0, "alien": 53, "balloon": 53,
	Run.AttackSpell.SAW: 53, Run.AttackSpell.EAGLE: 53, Run.Surfer.BALL: 53,
	"warp": 53, "super_spring": 53, "super_shield": 53, "jump": 53, "double_jump": 53,
	"magnet": 53, "super_magnet": 53, "bike": 53, "super_bike": 53, "super_saw": 53,
	"super_eagle": 53, "mega_eagle": 53, "hen": 53, "super_hen": 53}


func check_pickups() -> void:
	_test_coop_rocket_pickups()
	_test_coop_pickups()
	_test_simultaneous_pickup()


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
				and not item in player.world_driver().objects and player.world_driver().spawns._loot_ready_z.has(kind),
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
					_check_alien_transport(race, driver, player_index, events, other_events)


func _check_alien_transport(race: CoopRun, driver: Run, player_index: int, events: Array, other_events: Array) -> void:
	var player := race.players[player_index]
	var other := race.players[1 - player_index]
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
	next_driver.contacts.encounter({"type": "stop_sign"})
	race.step(FRAME, NEUTRAL)
	_check(race.camera_run() == next_driver and next_driver.braking
		and next_driver.alien_ride.get("phase") == "depart",
		"La soucoupe termine son départ quand J2 déclenche le freinage commun")


func _test_simultaneous_pickup() -> void:
	var race := _quiet_coop()
	var first := race.players[0]
	var second := race.players[1]
	first.lane_x = -0.38
	second.lane_x = 0.38
	_place(first, "ticket")
	race.step(FRAME, NEUTRAL)
	_check(first.combo_hundredths + second.combo_hundredths == 205 and first.objects.is_empty(),
		"Deux bus qui touchent simultanément un ticket ne le ramassent qu’une fois")
