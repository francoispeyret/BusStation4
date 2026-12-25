extends SceneTree

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_test_capacity_and_order()
	_test_balloon_radars()
	_test_balloon_rebound()
	_test_coop_balloon()
	_test_shared_pickup()
	if not _failed:
		print("File de pouvoirs vérifiée : ramassage, capacité, ordre, durée et propriété en coop.")
	quit(1 if _failed else 0)


func _test_capacity_and_order() -> void:
	var run := Run.new()
	run.start(23)
	_clear_road(run)
	_check(not run.release_spell(), "La commande d’une file vide reste sans effet.")
	for kind in ["snowflake", "balloon", "alien"]:
		_collect(run, kind)
	_check(run.spell_queue == ["snowflake", "balloon", "alien"]
		and run.active_spell.is_empty() and run.snowplow.is_empty() and not run.alien_transport_active(),
		"Les trois pouvoirs entrent dans la file dans l’ordre sans s’activer.")

	var combo := run.combo_hundredths
	var refused := _collect(run, "balloon")
	_check(run.spell_queue.size() == 3 and not refused.get("collected", false)
		and run.combo_hundredths == combo, "Une file pleine refuse un quatrième pouvoir sans accorder de combo.")
	run.objects.clear()
	run.health = 2.0
	_collect(run, "repair")
	_check(run.health == Run.MAX_HEALTH and run.spell_queue.size() == 3,
		"La réparation s’applique immédiatement même lorsque la file est pleine.")

	_check(run.release_spell() and run.active_spell == "snowflake" and not run.snowplow.is_empty(),
		"La commande déclenche le premier pouvoir.")
	_check(not run.release_spell() and run.spell_queue.size() == 3,
		"Le flocon actif occupe sa place et bloque un nouveau déclenchement.")
	_drive(run, 0.5 * Run.SNOWPLOW_SECONDS)
	_check(absf(run.spell_progress - 0.5) <= 0.03, "La jauge du flocon suit la durée du chasse-neige.")
	_drive(run, 0.5 * Run.SNOWPLOW_SECONDS + 2.0 * FRAME)
	_check(is_equal_approx(run.spell_progress, 1.0) and run.spell_queue.size() == 3,
		"L’anneau du socle est entièrement éteint avant le retrait de l’icône.")
	_drive(run, Run.SPELL_FINISH_SECONDS)
	_check(run.active_spell.is_empty() and run.spell_queue == ["balloon", "alien"] and run.spell_completed == 1,
		"L’expiration retire seulement le flocon et laisse la suite en attente.")

	# Le camion quitte le périmètre bien après la fin de la jauge.
	for _frame in 600:
		if run.snowplow.is_empty():
			break
		run.step(FRAME, 0.0, false)
	_check(run.release_spell() and run.active_spell == "balloon", "Le ballon est le prochain pouvoir disponible.")
	_drive(run, 1.0)
	_check(run.jump_height > 1.0 and run.spell_progress > 0.0, "Le ballon soulève le bus pendant son utilisation.")
	var barrier := _collect(run, "barrier")
	_check(not barrier.get("collected", false) and run.health == Run.MAX_HEALTH,
		"Le bus soulevé franchit une barrière sans impact.")
	for _frame in 360:
		if run.spell_progress >= 1.0:
			break
		run.step(FRAME, 0.0, false)
	run.spawns.add_object(run.lane_x, -0.05, "ramp")
	_drive(run, 2.0 * FRAME)
	_check(run.active_spell == "balloon" and run.jump_height > 0.0,
		"Un tremplin reste utilisable pendant la fin du pouvoir après l’atterrissage.")
	_drive(run, Run.SPELL_FINISH_SECONDS)
	_check(run.spell_queue == ["alien"] and run.spell_completed == 2,
		"La fin du ballon libère la première place pour l’OVNI.")
	_check(run.release_spell() and run.alien_transport_active(), "Le dernier pouvoir déclenche le transport OVNI.")
	run.start(23)
	_check(run.spell_queue.is_empty() and run.active_spell.is_empty() and run.spell_completed == 0,
		"Une nouvelle course réinitialise entièrement les pouvoirs.")


func _test_balloon_radars() -> void:
	var run := Run.new()
	run.start(23)
	_clear_road(run)
	run.distance = 500.0
	run.combo_hundredths = 280
	var flashes := []
	run.radar_speeding.connect(func(_lane: float, z: float): flashes.append(z))
	run.spell_queue.append("balloon")
	run.release_spell()
	_drive(run, 0.75)
	for limit in [40, 90]:
		run.spawns.add_object(0.0, 0.2, "radar", {"lane_count": 3, "speed_limit": limit})
		var radar: Dictionary = run.objects.back()
		run.step(FRAME, 0.0, false)
		_check(radar.passed and run.jump_height > Run.RADAR_HEIGHT and flashes.is_empty()
			and run.score == floori(run.distance) and run.combo_hundredths == 280,
			"Le ballon passe au-dessus du radar à %d km/h sans flash, amende ni récompense." % limit)
		_drive(run, 1.0)
	_drive(run, Run.BALLOON_SECONDS - run.time)
	run.spawns.add_object(run.lane_x, 0.2, "radar", {"speed_limit": 40})
	run.step(FRAME, 0.0, false)
	_check(run.jump_height == 0.0 and flashes.size() == 1 and run.score == floori(run.distance) - 100,
		"Le radar contrôle à nouveau le bus dès l’atterrissage.")


func _test_balloon_rebound() -> void:
	var run := Run.new()
	run.start(23)
	_clear_road(run)
	run.spring_ready = true
	run.spell_queue.append("balloon")
	run.release_spell()
	run.time = Run.BALLOON_TOUCHDOWN - FRAME
	run.spawns.add_object(run.lane_x, 0.1, "ramp")
	run.step(FRAME, 0.0, false)
	_check(run.objects.front().passed and run.spring_ready and run.combo_hundredths == 100,
		"Le premier contact du rebond ne consomme pas le ressort sur un tremplin.")
	run.request_dodge(1)
	_check(not run.dodging, "Le drift attend la fin du rebond du ballon.")
	_drive(run, Run.BALLOON_SECONDS - run.time + FRAME)
	run.request_dodge(1)
	_check(run.dodging, "Le drift est disponible dès l’atterrissage, pendant la disparition du pouvoir.")


func _test_coop_balloon() -> void:
	var race := CoopRun.new()
	race.start(23)
	var driver := race.players[0]
	var partner := race.players[1]
	_clear_road(driver)
	driver.distance = 500.0
	partner.distance = 500.0
	partner.spell_queue.append("balloon")
	driver.spawns.add_object(0.0, 20.0, "radar", {"lane_count": 5, "speed_limit": 40})
	var radar: Dictionary = driver.objects.back()
	race.step(FRAME, NEUTRAL, 2)
	for tick in 90:
		race.step(FRAME, NEUTRAL)
		if radar.passed:
			break
	_check(radar.passed and driver.jump_height == 0.0 and partner.jump_height > Run.RADAR_HEIGHT
		and driver.score == floori(driver.distance) - 100 and partner.score == floori(partner.distance),
		"Sur cinq voies, seul le pilote qui a activé le ballon échappe au radar.")


func _test_shared_pickup() -> void:
	var race := CoopRun.new()
	race.start(23)
	var driver := race.players[0]
	var partner := race.players[1]
	_clear_road(driver)
	for kind in ["alien", "balloon", "snowflake"]:
		driver.spawns.add_object(driver.lane_x, 0.2, kind)
		race.step(FRAME, NEUTRAL)
	_check(driver.spell_queue.size() == 3 and partner.spell_queue.is_empty(),
		"Chaque joueur possède sa propre file.")
	var lane := driver.lane_x
	driver.spawns.add_object(lane, 0.2, "balloon")
	race.step(FRAME, NEUTRAL)
	_check(driver.objects.size() == 1 and not driver.objects[0].get("collected", false),
		"Le pouvoir refusé reste sur la route commune.")
	driver.lane_x = 1.0
	partner.lane_x = lane
	race.step(FRAME, NEUTRAL)
	_check(partner.spell_queue == ["balloon"] and driver.spell_queue.size() == 3,
		"Le coéquipier peut ramasser le pouvoir refusé.")


func _clear_road(run: Run) -> void:
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF


func _collect(run: Run, kind: String) -> Dictionary:
	var previous_count := run.objects.size()
	run.spawns.add_object(run.lane_x, 0.2, kind)
	if run.objects.size() <= previous_count:
		_check(false, "Le test a besoin d’un objet %s sur la route." % kind)
		return {}
	var object: Dictionary = run.objects[previous_count]
	run.step(FRAME, 0.0, false)
	return object


func _drive(run: Run, duration: float) -> void:
	for _frame in ceili(duration / FRAME):
		run.step(FRAME, 0.0, false)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)
