extends SceneTree

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_test_capacity_and_order()
	_test_airborne_chain()
	_test_all_pairs()
	_test_transport_chain()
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
		and run.snowplow.is_empty() and not run.alien_transport_active(),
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

	_check(run.release_spell() and not run.snowplow.is_empty()
		and run.spell_queue == ["balloon", "alien"] and run.spell_completed == 1,
		"Le flocon libère sa place dès le lancement.")
	_check(run.release_spell() and run.balloon_elapsed == 0.0 and run.spell_queue == ["alien"],
		"Le ballon part sans attendre une seule image.")
	_drive(run, 1.0)
	_check(run.jump_height > 1.0 and run.balloon_elapsed > 0.0 and not run.snowplow.is_empty(),
		"Le chasse-neige poursuit sa course sous le ballon.")
	_drive(run, 2.0)
	var barrier := _collect(run, "barrier")
	_check(not barrier.get("collected", false) and run.health == Run.MAX_HEALTH,
		"Le bus soulevé franchit une barrière sans impact.")
	for _frame in 60:
		if run.balloon_elapsed < 0.0:
			break
		run.step(FRAME, 0.0, false)
	run.spawns.add_object(run.lane_x, -0.05, "ramp")
	_drive(run, 2.0 * FRAME)
	_check(run.balloon_elapsed < 0.0 and run.jump_height > 0.0,
		"Un tremplin reste utilisable dès l’atterrissage.")
	_check(run.spell_queue == ["alien"] and run.spell_completed == 2,
		"Les fins d’effet ne consomment aucune charge en attente.")
	_check(run.release_spell() and run.alien_transport_active(), "Le dernier pouvoir déclenche le transport OVNI.")
	run.start(23)
	_check(run.spell_queue.is_empty() and run.balloon_elapsed < 0.0 and run.spell_completed == 0,
		"Une nouvelle course réinitialise entièrement les pouvoirs.")


func _test_airborne_chain() -> void:
	var run := Run.new()
	run.start(23)
	_clear_road(run)
	run.jumps.take_off()
	run.step(FRAME, 1.0, false)
	_drive(run, 0.20)
	var height := run.jump_height
	for kind in ["balloon", "jump", "rocket"]:
		run.store_spell(kind)
	_check(run.release_spell() and run.jump_height == height and run.spin_axis != Vector3.ZERO,
		"Le ballon prend le relais au milieu d’un tonneau, à la hauteur du bus.")
	_drive(run, 0.3)
	height = run.jump_height
	_check(run.airstyle_count == 1 and run.release_spell() and run.jump_height == height
		and run.balloon_elapsed < 0.0 and run.airstyle_count == 1, "Le saut repart du ballon et conserve la figure.")
	_check(run.release_spell() and run.rocket_remaining > 0.0 and run.spell_queue.is_empty(),
		"La fusée part pendant la nouvelle impulsion.")
	_drive(run, FRAME)
	_check(run.jump_height > height and run.speed > Run.INITIAL_TARGET_SPEED, "Le bus monte et accélère.")
	run.store_spell("jump")
	run.store_spell("jump")
	_check(run.request_power(false) and run.request_power(false) and not run.request_power(false),
		"Deux sauts successifs en vol consomment exactement deux charges.")
	_drive(run, 4.0)
	_check(run.jump_height == 0.0 and run.spell_completed == 5, "L’ancien ballon ne reprend pas au sol.")
	run.store_spell("jump")
	run.jumps.take_off()
	run.contacts.encounter({"type": "hypnosis"})
	_check(run.request_power(true) and run.spell_queue == ["jump"] and run.hypnosis_distance_remaining == 0.0,
		"Un saut en réserve ne détourne pas l’annulation de l’hypnose sur un tremplin.")


func _test_all_pairs() -> void:
	# La carrière avec accès direct permet de garder le second saut tout en lançant le sort suivant.
	var run := Run.new(true, false)
	for first: String in Run.SPELLS:
		for next: String in Run.SPELLS:
			run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {"direct": 1, "capacity": 1})
			_clear_road(run)
			run.jumps.take_off()
			run.step(0.13, 0.0, false)
			run.store_spell(first)
			run.store_spell(next)
			_check(run.release_spell(), "Lancement en vol de " + first)
			run.step(FRAME, 0.0, false)
			_check(run.release_spell(1 if first == "double_jump" else 0),
				"Enchaînement en vol de %s puis %s" % [first, next])
			run.step(FRAME, 0.0, false)
			_check(run.spells.valid_queue() and run.jumps.valid() and Run.EpicSpell.valid(run),
				"État après %s puis %s" % [first, next])


func _test_transport_chain() -> void:
	var race := CoopRun.new()
	race.start(42)
	var driver := race.players[0]
	var other := race.players[1]
	_clear_road(driver)
	driver.store_spell("balloon")
	driver.store_spell("bike")
	other.store_spell("alien")
	other.store_spell("jump")
	race.step(FRAME, NEUTRAL, 1)
	race.step(FRAME, NEUTRAL, 2)
	_check(driver.alien_transport_active() and driver.balloon_elapsed < 0.0 and driver.accepts_controls(),
		"J2 peut appeler l’OVNI pendant le vol de J1 et les pouvoirs restent accessibles.")
	for tick in 120:
		race.step(FRAME, NEUTRAL)
	race.step(FRAME, NEUTRAL, 1)
	_check(driver.attack_spell != null and driver.attack_spell.age > 0.0 and other.alien_transport_active(),
		"Le vélo est lancé depuis la soucoupe.")
	var height := other.jump_height
	race.step(FRAME, NEUTRAL, 2)
	_check(not driver.alien_transport_active() and other.jump_height > height and driver.jump_height > 0.0,
		"Le saut de J2 interrompt le transport et laisse redescendre J1.")
	for tick in 150:
		race.step(FRAME, NEUTRAL)
	_check(driver.jump_height == 0.0 and other.jump_height == 0.0, "Les deux bus retrouvent la route.")
	driver.contacts.encounter({"type": "stop_sign"})
	other.store_spell("rocket")
	race.step(FRAME, NEUTRAL, 2)
	_check(other.spell_queue.is_empty() and other.rocket_remaining == 400.0,
		"La fusée s’active pendant le STOP commun sans perdre de carburant.")
	for tick in 125:
		race.step(FRAME, NEUTRAL)
	_check(other.rocket_remaining < 400.0 and driver.speed == other.speed, "La poussée suit le freinage imposé.")
	driver.store_spell("alien")
	driver.store_spell("magnet")
	driver.release_spell()
	driver.spawns.add_object(driver.lane_x, 3.0, "ticket")
	var combo := driver.combo_hundredths
	_check(driver.release_spell() and driver.combo_hundredths > combo,
		"Un aimant lancé depuis la soucoupe attire le ticket avant la reprise de conduite.")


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
