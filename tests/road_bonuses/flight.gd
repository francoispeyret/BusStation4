extends "fixture.gd"


func check_flight() -> void:
	_test_flight()
	_test_rocket_jumps()
	_test_trick_combo()
	_test_trick_inputs()
	_test_trick_airtime()
	_test_coop_tricks()


func _measure_jump(run: Run, speed := Run.INITIAL_TARGET_SPEED) -> Dictionary:
	var events := []
	var record := func(kind: String, points: int): events.append([kind, points])
	run.event_happened.connect(record)
	run.speed = speed
	run.target_speed = run.speed
	# Partir du centre à vitesse constante, même après l’essai sur l’accotement.
	run.lane_x = 0.0
	run.world_heading = atan(Run.road_slope(run.road_z))
	run.motion.update_wheel_contact()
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
	run.jumps.take_off()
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
	run.jumps.take_off()
	run.request_dodge(1)
	_check(run.spin_axis == Vector3.DOWN and run.combo_hundredths == 115,
		"À faible vitesse, le ressort permet un 360° même avec un amortisseur")

	run = _quiet_run()
	run.speed = 300.0
	run.active_bonus = "shock_absorber"
	run.jumps.take_off()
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
		player.jumps.take_off()
	race.step(FRAME, [Vector4(1, 0, 0, 0), Vector4(0, 0, -1, 1)])
	_check(first.phase == "driving" and first.spin_axis == Vector3.FORWARD and second.spin_axis == Vector3.RIGHT
		and first.combo_hundredths == 115 and second.combo_hundredths == 115,
		"À proximité du quai, J1 fait un tonneau et J2 un salto arrière sans demander l’arrêt")
	first.health = 1.0
	first.damage.hit_traffic("bus", 1.0)
	var score := first.score
	race.step(FRAME, [Vector4(0, 1, 1, 0), Vector4.ZERO])
	_check(first.phase == "crashing" and first.spin_axis == Vector3.LEFT and first.score == score
		and race.camera_run() == second and not second.braking and second.spin_axis == Vector3.RIGHT,
		"Le pilote accidenté peut encore faire un salto sans agir sur son équipier ni sur son score")
	race.step(FRAME, [Vector4.ZERO, Vector4(0, 1, 0, 0)])
	_check(second.phase == "pulling_in", "Le frein permet toujours de demander l’arrêt pendant un saut")
