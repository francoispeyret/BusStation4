extends "fixture.gd"


func check_pickups() -> void:
	_test_pickup_combo()
	_test_rocket_pickups()


func check_loot() -> void:
	_test_loot_weights()
	_test_loot_cooldown()
	_test_alien_cooldown()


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


func _sample_loot(run: Run, z: float, draws: int) -> Dictionary:
	var counts := {}
	for draw in draws:
		var kind := run.spawns.roll_loot(z)
		counts[kind] = counts.get(kind, 0) + 1
	return counts


func _test_loot_weights() -> void:
	const DRAWS := 20000
	var run := Run.new(true, false)
	run.start(27)
	run.objects.clear()
	var counts := _sample_loot(run, 200.0, DRAWS)
	_check(counts.spring > counts.shock_absorber and counts.super_spring > counts.double_jump,
		"Les ressorts et SUPER ressorts sont plus fréquents que les amortisseurs et doubles sauts")
	for kind: String in Run.EPIC_SPELLS:
		_check(not counts.has(kind) and run.spawns.roll_loot(200.0, [kind]).is_empty()
			and not run.spawns.add_object(0.0, 25.0, kind), "Pas d’apparition directe de %s sur la route" % kind)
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
	_check(run.spawns._loot_ready_z.is_empty() and _sample_loot(run, 100.0, 500).has("ticket"),
		"Un bonus manqué ne déclenche aucune recharge")
	run.objects.clear()
	_collect(run, "ticket")
	var pickup_z := run.road_z
	var eligible_from := Run.LOOT_COOLDOWN_METRES + Run.LOOT_CONTACT_MARGIN
	var close_loot := _sample_loot(run, eligible_from - 1.0, 500)
	_check(run.spawns._loot_ready_z.get("ticket") == pickup_z + Run.LOOT_COOLDOWN_METRES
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
	_check(run.spawns._loot_ready_z.is_empty(), "Une nouvelle course réinitialise les délais de recharge")


func _test_alien_cooldown() -> void:
	var run := _quiet_run()
	var landing := Run.Road.z_for_lap(run.lap + 1)
	run.depth_offset = Run.SOLO_DEPTH_OFFSET
	run.road_z = run._road_z_at_course(0.0)
	_collect(run, "alien")
	_check(run.release_spell() and run.alien_transport_active()
		and run.spawns._loot_ready_z.get("alien") == landing + Run.LOOT_COOLDOWN_OVERRIDES.alien,
		"La recharge du transport Alien s’étend au-delà de la borne d’atterrissage")
	for tick in 220:
		if run.alien_ride.phase == "drop":
			break
		run.step(0.2, 0.0, false)
	_check(run.lap == 2 and run.alien_ride.phase == "drop" and is_equal_approx(run.course_z(), landing)
		and run.depth_offset == Run.SOLO_DEPTH_OFFSET, "En solo, la soucoupe atteint la borne avec un placement avancé")
