extends SceneTree

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const AttackSpell := preload("res://arcade/attack_spell.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const FRAME := 1.0 / 60.0
const NEUTRAL: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_test_queue()
	_test_saw()
	_test_bike()
	_test_super_bike()
	_test_coop_bikes()
	_test_super_saw()
	_test_chain_eagles()
	_test_ultra_eagle()
	_test_beach_ball()
	_test_eagle_takeoff()
	_test_eagle()
	_test_eagle_ignores_harmless_targets()
	_test_eagle_oncoming_traffic()
	_test_eagle_retargets()
	_test_eagle_targets_boss()
	_test_coop_eagle_aim()
	_test_coop_driver_switch()
	if not _failed:
		print("Scies, vélos, ballon et aigles vérifiés en solo et en coop.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _clear_road(run: Run) -> void:
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF


func _quiet_run() -> Run:
	var run := Run.new(true, false)
	run.start(37)
	_clear_road(run)
	run.target_speed = 0.0
	run.speed = 0.0
	return run


func _drive(run: Run, duration: float) -> void:
	for index in ceili(duration / FRAME):
		run.step(FRAME, 0.0, false)


func _relative_z(run: Run, metres: float) -> float:
	return Run.Road.z_at_distance(Run.Road.metres_at_z(run.road_z) + metres) - run.road_z


func _collect(run: Run, kind: String) -> void:
	run.spawns.add_object(run.lane_x, 0.2, kind)
	_drive(run, FRAME)


func _test_queue() -> void:
	var run := _quiet_run()
	for kind in ["balloon", AttackSpell.EAGLE, AttackSpell.SAW]:
		_collect(run, kind)
	_collect(run, AttackSpell.SAW)
	_check(run.spell_queue == ["balloon", AttackSpell.EAGLE, AttackSpell.SAW] and run.attack_spell == null
		and run.objects.size() == 1, "Les deux pouvoirs sont stockés et une file pleine laisse le suivant sur la chaussée.")
	run.objects.clear()
	_check(run.release_spell() and run.balloon_elapsed >= 0.0, "Le ballon se déploie en premier.")
	_drive(run, 0.25)
	_check(run.release_spell() and run.release_spell() and not run.release_spell()
		and run.attack_spells.size() == 2 and run.attack_spells[0].kind == AttackSpell.EAGLE
		and run.attack_spells[1].kind == AttackSpell.SAW and run.spell_queue.is_empty(),
		"L’aigle et la scie partent sur deux appuis consécutifs pendant le vol du ballon.")
	_drive(run, 0.1)
	var copy := Snapshot.decode(Snapshot.encode(run))
	_check(copy != null and copy.attack_spells.size() == 2 and copy.balloon_elapsed == run.balloon_elapsed,
		"Les deux tirs et le ballon reprennent en même temps.")
	if copy == null:
		return
	for player in [run, copy]:
		_drive(player, AttackSpell.SAW_SECONDS)
		_check(player.attack_spells.size() == 1 and player.attack_spell.kind == AttackSpell.EAGLE
			and player.balloon_elapsed > 0.0, "Seule la scie expire en premier.")
		_drive(player, 1.5)
		_check(player.attack_spells.is_empty() and player.balloon_elapsed < 0.0 and player.spell_completed == 3,
			"Chaque tir termine son vol sans consommer une autre charge.")
	_check(Snapshot.encode(run) == Snapshot.encode(copy), "La salve reste déterministe après reprise.")


func _test_saw() -> void:
	var run := _quiet_run()
	var events: Array[String] = []
	run.event_happened.connect(func(event: String, _points: int): events.append(event))
	_collect(run, AttackSpell.SAW)
	run.spawns.add_object(1, _relative_z(run, 6.7), "barrier")
	var barrier := run.objects.back() as Dictionary
	run.spawns.add_object(0, _relative_z(run, 12.3), "repair")
	var repair := run.objects.back() as Dictionary
	run.spawns.add_object(1, _relative_z(run, 8.5), "oil")
	var puddle := run.objects.back() as Dictionary
	var bus := run._traffic.add_vehicle("bus", -1, 1.0, _relative_z(run, 10.0))
	bus.speed = 0.0
	var car := run._traffic.add_vehicle("car", 1, -1.0, _relative_z(run, 15.9))
	car.speed = 0.0
	car.swerve_at = -1.0
	_check(run.release_spell(), "La scie se lance depuis la file.")
	var shot := run.attack_spell
	_check(is_equal_approx(shot.direction.x, shot.direction.z), "Le départ est à 45° par rapport à la chaussée.")
	_drive(run, 0.15)
	_check(shot.direction.x < 0.0 and shot.position.x <= run.road_half_width - AttackSpell.SAW_RADIUS + 0.001
		and events.has("spell_saw_ricochet"), "Au bord extérieur la scie repart à 45° dans l’autre sens.")
	_drive(run, 0.40)
	_check(barrier.get("collected", false) and car.get("destroyed", false) and not repair.get("collected", false),
		"La scie détruit une barrière et une voiture après le rebond en épargnant les bonus.")
	_check(puddle.get("collected", false) and not bus.get("destroyed", false),
		"La scie conserve ses propres cibles et traverse le bus après avoir détruit la flaque.")
	_drive(run, AttackSpell.SAW_SECONDS)
	_check(events.count("spell_saw_ricochet") > 1 and not car in run.traffic and run.attack_spell == null
		and run.spell_queue.is_empty() and run.health == Run.MAX_HEALTH, "Les ricochets cessent en fin de vol et la voiture ne gêne plus la route.")


func _test_bike() -> void:
	var run := _quiet_run()
	_collect(run, AttackSpell.BIKE)
	_check(run.release_spell() and run.attack_spell != null, "Le vélo se lance sur commande.")
	var shot := run.attack_spell
	if shot == null:
		return
	var landing := shot.position.z + 50.0
	var goal := run.road_z + _relative_z(run, landing)
	run.spawns.add_object(0, _relative_z(run, shot.position.z + 20.0), "barrier")
	var below := run.objects.back() as Dictionary
	run.spawns.add_object(0, _relative_z(run, shot.position.z + 100.0), "barrier")
	var beyond := run.objects.back() as Dictionary
	run.spawns.add_object(-0.9, _relative_z(run, landing), "barrier")
	var edge := run.objects.back() as Dictionary
	run.spawns.add_object(-1.5, _relative_z(run, landing), "barrier")
	var outside := run.objects.back() as Dictionary
	var car := run._traffic.add_vehicle("car", 1, 0.9, _relative_z(run, landing))
	car.speed = 0.0
	car.swerve_at = -1.0
	_drive(run, 0.25)
	_check(shot.position.y > 4.0 and is_equal_approx(shot.landing_z(), goal)
		and not below.get("collected", false) and not edge.get("collected", false),
		"Le vélo survole la barrière à 20 m et annonce sa réception à 50 m.")
	_drive(run, 0.25)
	_check(shot.finished and is_zero_approx(shot.position.y) and is_equal_approx(shot.absolute_z(), goal)
		and not below.get("collected", false) and not beyond.get("collected", false)
		and edge.get("collected", false) and car.get("destroyed", false) and not outside.get("collected", false),
		"À 0,5 s, le vélo frappe sur deux voies à 50 m et épargne la barrière à 100 m.")


func _test_super_bike() -> void:
	var run := _quiet_run()
	_collect(run, AttackSpell.SUPER_BIKE)
	_check(run.release_spell() and run.attack_spell != null, "Le SUPER vélo démarre.")
	var shot := run.attack_spell
	if shot == null:
		return
	var start := shot.position.z
	var obstacles: Array[Dictionary] = []
	for kind in ["oil", "repair", "duck", "tree_trunk"]:
		run.spawns.add_object(0.0, _relative_z(run, start + 5.0), kind)
		obstacles.append(run.objects.back())
	run.spawns.add_object(0.0, _relative_z(run, start + 101.0), "barrier")
	var beyond := run.objects.back() as Dictionary
	run.spawns.add_object(-1.0, _relative_z(run, start + 70.0), "barrier")
	var adjacent := run.objects.back() as Dictionary
	var bus := run._traffic.add_vehicle("bus", 1, 0.0, _relative_z(run, start + 96.0))
	bus.speed = 0.0
	var moto := run._traffic.add_vehicle("motorcycle", 1, 0.0, _relative_z(run, start + 9.0))
	moto.speed = 0.0
	_drive(run, AttackSpell.SUPER_BIKE_SECONDS * 0.5)
	_check(obstacles[0].get("collected", false) and not bus.get("destroyed", false),
		"Le SUPER vélo nettoie la voie au fur et à mesure de sa progression.")
	_drive(run, AttackSpell.SUPER_BIKE_SECONDS * 0.5)
	_check(shot.finished and is_zero_approx(shot.position.y) and is_equal_approx(shot.position.z - start, 100.0)
		and not beyond.get("collected", false) and not adjacent.get("collected", false),
		"Le SUPER vélo roule 100 m sur une voie.")
	_check(obstacles[3].get("collected", false) and bus.get("destroyed", false)
		and not obstacles[1].get("collected", false) and not obstacles[2].get("collected", false)
		and not moto.get("destroyed", false), "Il épargne les bonus, les animaux et les deux-roues.")


func _test_coop_bikes() -> void:
	var race := CoopRun.new()
	race.start(42)
	var driver := race.players[0]
	var second := race.players[1]
	_clear_road(driver)
	second.depth_offset = 12.0
	second.road_z = second._road_z_at_course(driver.course_z())
	driver.bonuses.ignite_rocket()
	driver.speed = Run.ROCKET_SPEED
	second.speed = driver.speed
	driver.store_spell(AttackSpell.BIKE)
	second.store_spell(AttackSpell.SUPER_BIKE)
	for player in race.players:
		var reach := 50.0 if player == driver else 100.0
		var goal := player.road_z + _relative_z(player, Run.BUS_HALF_LENGTH + 0.40 + reach)
		driver.spawns.add_object(player.lane_x, goal - driver.road_z, "barrier")
	var quarter := ceili(0.25 / FRAME)
	for i in quarter:
		race.step(FRAME, NEUTRAL, 3 if i == 0 else 0)
	for player in race.players:
		_check(player.attack_spell != null and player.attack_spell.absolute_z() > player.road_z + Run.BUS_HALF_LENGTH,
			"À 300 km/h, chaque vélo garde de l’avance sur son lanceur.")
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise des deux vélos sous fusée.")
	if copy == null:
		return
	for i in quarter:
		race.step(FRAME, NEUTRAL)
		copy.step(FRAME, NEUTRAL)
	_check(driver.attack_spell == null and second.attack_spell != null and driver.objects.size() == 1,
		"À 300 km/h, le vélo atteint sa cible à 50 m pendant que le SUPER vélo continue.")
	for i in 2 * quarter + 1:
		race.step(FRAME, NEUTRAL)
		copy.step(FRAME, NEUTRAL)
	_check(driver.objects.is_empty() and Snapshot.encode_coop(race) == Snapshot.encode_coop(copy),
		"Après reprise, les vélos atteignent leurs cibles à 50 et 100 m de leurs départs décalés.")


func _test_super_saw() -> void:
	var race := CoopRun.new()
	race.start(42)
	var driver := race.players[0]
	var second := race.players[1]
	_clear_road(driver)
	second.store_spell(AttackSpell.SUPER_SAW)
	for side in [-1, 1]:
		driver.spawns.add_object(second.lane_x + side, _relative_z(driver, 8.0), "barrier")
	race.step(FRAME, NEUTRAL, 2)
	var shot := second.attack_spell
	_check(shot != null and shot.twin != null, "J2 lance les deux scies ensemble.")
	if shot == null or shot.twin == null:
		return
	_check(is_equal_approx(shot.direction.x, shot.direction.z)
		and is_equal_approx(shot.twin.direction.x, -shot.direction.x), "Les deux lames partent à ±45°.")
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "La sauvegarde contient les deux lames.")
	for i in 12:
		race.step(FRAME, NEUTRAL)
		if copy:
			copy.step(FRAME, NEUTRAL)
	_check(driver.objects.is_empty() and shot.direction.x < 0.0 and shot.twin.direction.x < 0.0,
		"Les lames dégagent les deux côtés puis celle de droite rebondit seule.")
	if copy:
		_check(Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Les deux ricochets survivent à la reprise.")


func _test_chain_eagles() -> void:
	for kind in [AttackSpell.SUPER_EAGLE, AttackSpell.MEGA_EAGLE]:
		var run := _quiet_run()
		_collect(run, kind)
		for i in 6:
			run.spawns.add_object(float(i % 3 - 1), _relative_z(run, 20.0 + 10.0 * i), "barrier")
		_check(run.release_spell(), "Lancement de " + kind)
		_drive(run, 1.5)
		var limit := 3 if kind == AttackSpell.SUPER_EAGLE else 5
		_check(run.objects.size() == 6 - limit and run.attack_spell == null and run.spell_queue.is_empty(),
			"Le sort %s disparaît après %d cibles distinctes." % [kind, limit])

	var duel := Run.new()
	duel.start_level_test(Run.TAXI_BOSS_LAP - 1, 38)
	var boss := duel.boss
	_drive(duel, boss.entrance_seconds + FRAME)
	duel.continue_boss_dialogue()
	boss.attack_spell_recovery = 0.0
	duel.store_spell(AttackSpell.MEGA_EAGLE)
	_check(duel.release_spell(), "Le MÉGA aigle peut viser un boss.")
	_drive(duel, 1.2)
	_check(boss.health == boss.max_health - 1, "Un boss sans délai de récupération compte pour une seule cible.")


func _test_ultra_eagle() -> void:
	var run := _quiet_run()
	var hits: Array[int] = []
	run.event_happened.connect(func(kind: String, points: int):
		if kind == "gwen_eagle_hit":
			hits.append(points))
	for row in 6:
		for lane in [-1, 0, 1]:
			run.spawns.add_object(lane, _relative_z(run, 20.0 + 16.0 * row), "barrier")
	_check(run.store_spell(AttackSpell.ULTRA_EAGLE) and run.release_spell(), "Stockage et lancement de l’ULTRA aigle")
	var lead := run.attack_spell
	if lead == null:
		return
	_drive(run, 0.25)
	_check(hits.size() == 3 and lead._remaining_hits == 4 and lead.left_wing._remaining_hits == 4
		and lead.right_wing._remaining_hits == 4, "Chaque aigle saisit une cible différente de la première rangée.")
	_drive(run, 1.25)
	_check(hits.size() == 15 and run.objects.size() == 3 and run.attack_spell == null and run.spell_queue.is_empty()
		and lead._remaining_hits == 0 and lead.left_wing._remaining_hits == 0 and lead.right_wing._remaining_hits == 0,
		"Les trois aigles s’arrêtent chacun après cinq impacts et consomment un seul emplacement.")
	var race := CoopRun.new()
	race.start(42)
	var driver := race.camera_run()
	_clear_road(driver)
	for player in race.players:
		player.store_spell(AttackSpell.ULTRA_EAGLE)
	for lane in [-2, 0, 2]:
		driver._traffic.add_vehicle("car", -1, lane, 65.0)
	race.step(FRAME, NEUTRAL, 3)
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise de deux trios lancés simultanément")
	if copy == null:
		return
	for frame in 64:
		race.step(FRAME, NEUTRAL)
		copy.step(FRAME, NEUTRAL)
	_check(Snapshot.encode_coop(race) == Snapshot.encode_coop(copy)
		and driver.traffic.all(func(car): return car.get("destroyed", false)),
		"Le rejeu conserve les six trajectoires et les impacts sur les voitures en mouvement.")


func _test_beach_ball() -> void:
	var run := _quiet_run()
	var events: Array[String] = []
	run.event_happened.connect(func(event: String, _points: int): events.append(event))
	_collect(run, Run.Surfer.BALL)
	_collect(run, "balloon")
	run.spawns.add_object(0.0, _relative_z(run, 12.0), "barrier")
	var barrier := run.objects.back() as Dictionary
	run.spawns.add_object(1.0, _relative_z(run, 12.0), "barrier")
	var adjacent := run.objects.back() as Dictionary
	run.spawns.add_object(0.0, _relative_z(run, 25.0), "repair")
	var repair := run.objects.back() as Dictionary
	var car := run._traffic.add_vehicle("car", -1, 0.0, _relative_z(run, 48.0))
	car.swerve_at = -1.0
	var bus := run._traffic.add_vehicle("bus", 1, 0.0, _relative_z(run, 64.0))
	_check(run.release_spell() and run.spell_queue == ["balloon"] and run.attack_spell != null,
		"Le ballon de plage part devant le bus sans activer le ballon rouge.")
	var shot := run.attack_spell
	if shot == null:
		return
	run.lane_x = 1.0
	for bounce in 3:
		_drive(run, 0.35)
		_check(shot.position.y > AttackSpell.BALL_RADIUS + 1.0 and is_zero_approx(shot.position.x),
			"Le ballon rebondit dans la voie du départ même si le bus se déplace.")
		_drive(run, 0.35)
		_check(is_equal_approx(shot.position.y, AttackSpell.BALL_RADIUS), "Le ballon retombe sur la chaussée.")
	_drive(run, FRAME * 2.0)
	_check(barrier.get("collected", false) and car.get("destroyed", false)
		and not adjacent.get("collected", false) and not repair.get("collected", false)
		and not bus.get("destroyed", false), "Le tir épargne la voie voisine, les bonus et les poids lourds.")
	_check(events.count("surfer_ball_land") == 3 and run.attack_spell == null and run.spell_queue == ["balloon"]
		and run.release_spell() and run.balloon_elapsed >= 0.0, "Après trois rebonds, le ballon rouge prend le relais.")


func _test_eagle_takeoff() -> void:
	for kind in AttackSpell.EAGLES:
		var run := _quiet_run()
		run.spawns.add_object(0.0, _relative_z(run, 88.0), "barrier")
		var barrier := run.objects.back() as Dictionary
		run.store_spell(kind)
		_check(run.release_spell(), "Décollage de " + kind)
		var shot := run.attack_spell
		var initial := shot.position.y
		_drive(run, 0.10)
		_check(shot.position.y > initial + 1.4 and shot.direction.y > 0.12, "Montée de " + kind)
		_drive(run, 0.24)
		_check(absf(shot.direction.y) < 0.05, "Vol plané de " + kind)
		_drive(run, 0.95)
		_check(barrier.get("collected", false), "Piqué sur la cible de " + kind)


func _test_eagle() -> void:
	var run := _quiet_run()
	_collect(run, AttackSpell.EAGLE)
	var car := run._traffic.add_vehicle("car", -1, 1.0, _relative_z(run, 34.0))
	car.swerve_at = -1.0
	run.spawns.add_object(-1, _relative_z(run, 46.0), "tree_trunk")
	var trunk := run.objects.back() as Dictionary
	_check(run.release_spell(), "L’aigle s’envole sur commande.")
	_drive(run, 0.10)
	_check(run.attack_spell.direction.x > 0.0, "L’aigle se dirige d’abord vers la voiture à droite.")
	car.lane = -1.0
	car.home_lane = -1.0
	_drive(run, 0.12)
	_check(run.attack_spell != null and run.attack_spell.direction.x < 0.0,
		"L’aigle modifie sa direction quand sa cible change de voie.")
	_drive(run, 0.57)
	_check(car.get("destroyed", false) and not trunk.get("collected", false) and run.attack_spell == null,
		"Un lancer détruit une seule cible.")
	_collect(run, AttackSpell.EAGLE)
	_check(run.release_spell(), "Un nouvel aigle peut être lancé après le premier.")
	_drive(run, 0.90)
	_check(trunk.get("collected", false), "Sans voiture devant lui, l’aigle détruit l’obstacle sur sa trajectoire.")


func _test_eagle_ignores_harmless_targets() -> void:
	var run := _quiet_run()
	_collect(run, AttackSpell.EAGLE)
	for kind in ["oil", Run.OIL_SPILL, "cone", "stop_sign", "hypnosis", "delivery_box", "duck", "cow_pat"]:
		run.spawns.add_object(0.0, _relative_z(run, 8.0 + run.objects.size() * 2.0), kind)
	for kind in Run.Traffic.BUMPERS:
		var bike := run._traffic.add_vehicle(kind, 1, 0.0, _relative_z(run, 26.0))
		bike.speed = 0.0
	run.spawns.add_object(-1.0, _relative_z(run, 3.5), "barrier")
	_check(run.release_spell(), "L’aigle décolle même sans cible utile.")
	_drive(run, 0.6)
	_check(run.attack_spell != null and run.attack_spell.position.z > 30.0,
		"L’aigle dépasse les objets sans dégâts, les motos et la barrière déjà à côté du bus.")


func _test_eagle_oncoming_traffic() -> void:
	for kind in Run.Traffic.HEAVY_VEHICLES:
		var run := _quiet_run()
		_collect(run, AttackSpell.EAGLE)
		run.speed = Run.INITIAL_TARGET_SPEED
		run.target_speed = run.speed
		run.spawns.add_object(-1.0, _relative_z(run, 8.0), "oil")
		run.spawns.add_object(-1.0, _relative_z(run, 14.0), "barrier")
		var vehicle := run._traffic.add_vehicle(kind, -1, 0.0, _relative_z(run, 32.0))
		_check(run.release_spell(), "L’aigle décolle face au poids lourd.")
		_drive(run, 1.6)
		_check(vehicle.get("destroyed", false) and vehicle not in run.traffic and run.health == Run.MAX_HEALTH
			and run.objects.size() == 2, "L’aigle intercepte %s avant le choc et laisse la flaque et la barrière à gauche." % kind)


func _test_eagle_retargets() -> void:
	var run := _quiet_run()
	_collect(run, AttackSpell.EAGLE)
	var car := run._traffic.add_vehicle("car", 1, 0.0, _relative_z(run, 6.0))
	car.speed = 0.0
	car.swerve_at = -1.0
	run.spawns.add_object(1.0, _relative_z(run, 32.0), "barrier")
	var barrier := run.objects.back() as Dictionary
	_check(run.release_spell(), "L’aigle décolle vers la voiture.")
	_drive(run, FRAME)
	_check(is_zero_approx(run.attack_spell.direction.x), "L’aigle vise d’abord la voiture droit devant.")
	car.lane = -1.0
	_drive(run, 0.5)
	_check(not car.get("destroyed", false) and barrier.get("collected", false),
		"L’aigle abandonne la voiture sortie du cône de visée pour la barrière encore accessible.")


func _test_eagle_targets_boss() -> void:
	var run := Run.new()
	run.start_level_test(Run.TAXI_BOSS_LAP - 1, 38)
	var boss := run.boss
	_drive(run, boss.entrance_seconds + FRAME)
	run.continue_boss_dialogue()
	run.target_speed = 0.0
	run.spawns.add_object(0, _relative_z(run, 9.0), "barrier")
	var barrier := run.objects.back() as Dictionary
	_collect(run, AttackSpell.EAGLE)
	_check(run.release_spell(), "L’aigle en réserve reste utilisable pendant un combat.")
	_drive(run, 0.80)
	_check(boss.health == boss.max_health - 1 and boss.invulnerability > 0.0
		and not barrier.get("collected", false), "L’aigle vise le taxi en priorité et laisse sa protection se réarmer.")


func _test_coop_eagle_aim() -> void:
	var race := CoopRun.new()
	race.start(42)
	var first := race.players[0]
	var second := race.players[1]
	_clear_road(first)
	second.store_spell(AttackSpell.EAGLE)
	first.spawns.add_object(first.lane_x, _relative_z(first, 22.0), "barrier")
	var barrier := first.objects.back() as Dictionary
	first.spawns.add_object(second.lane_x, _relative_z(first, 9.0), "pothole")
	second.contacts.mark_passed(first.objects.back())
	var bus := first._traffic.add_vehicle("bus", -1, second.lane_x, _relative_z(first, 36.0))
	race.step(FRAME, NEUTRAL, 1 << 1)
	for index in 30:
		race.step(FRAME, NEUTRAL)
	_check(bus.get("destroyed", false) and not barrier.get("collected", false),
		"L’aigle protège le joueur qui le lance, même si l’autre bus est le repère de la route.")


func _test_coop_driver_switch() -> void:
	var race := CoopRun.new()
	race.start(42)
	var first := race.players[0]
	var second := race.players[1]
	_clear_road(first)
	first.spawns.add_object(second.lane_x, 0.2, AttackSpell.EAGLE)
	first.spawns.add_object(-1.0, _relative_z(first, 22.0), "barrier")
	var barrier := first.objects.back() as Dictionary
	race.step(FRAME, NEUTRAL)
	race.step(FRAME, NEUTRAL, 1 << 1)
	var shot := second.attack_spell
	_check(first.spell_queue.is_empty() and first.attack_spell == null and shot != null,
		"Le second joueur lance sa propre réserve via les entrées coop.")
	if shot == null:
		return
	var start := shot.absolute_z()
	first.health = 0.0
	first.end_run()
	race.step(FRAME, NEUTRAL)
	_check(race.camera_run() == second and shot.absolute_z() > start,
		"Le projectile conserve sa trajectoire au changement de bus de référence.")
	for index in 50:
		race.step(FRAME, NEUTRAL)
	_check(barrier.get("collected", false) and second.attack_spell == null,
		"L’aigle du second joueur détruit l’obstacle de la route commune.")
