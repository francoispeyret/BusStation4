extends SceneTree

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Road := preload("res://arcade/road.gd")
const STEP := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
const RADAR := {"type": "radar", "lane": 0.0, "z": 0.0, "speed_limit": 60}

var _failed := false


func _initialize() -> void:
	_test_trigger()
	_test_late_notice()
	_test_priority()
	_test_repeat()
	_test_toll()
	_test_limiters()
	_test_coop()
	if not _failed:
		print("Michu vérifié en solo et en coop, des vingt infractions à la reprise de la course.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _place(run: Run, z: float, lane := 0.0) -> void:
	run.road_z = z
	run.world_heading = atan(Road.road_slope(z))
	run.lane_x = lane


func _cross(run: Run, marker: int) -> void:
	run.objects.clear()
	run.traffic.clear()
	_place(run, Road.z_for_lap(marker) - 0.05)
	run.speed = 70.0
	run.step(STEP, 0.0, false)


func _speed(run: Run, count: int) -> void:
	run.speed = 70.0
	for i in count:
		run.contacts.encounter(RADAR)


func _test_trigger() -> void:
	var run := Run.new()
	var events: Array[String] = []
	run.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	run.start_level_test(3, 45)
	run.objects.clear()
	var original := run.biome_for_lap(5)
	var later := run.biome_for_lap(6)
	run.speed = 60.0
	run.contacts.encounter(RADAR)
	run.spawns.add_object(1.0, 0.1, "radar", {"speed_limit": 40})
	run.step(STEP, 0.0, false)
	_speed(run, 19)
	_check(run.encounters._infractions == 19 and run.biome_for_lap(5) == original and run.encounters._michu_lap == 0,
		"Un radar respecté ou évité ne compte pas parmi les vingt infractions.")
	run.spawns.add_object(0.0, 0.1, "stop_sign")
	run.step(STEP, 0.0, false)
	_check(run.boss == null and run.biome_for_lap(5) == "city" and run.giant_for_lap(5).is_empty()
		and run.biome_for_lap(6) == later and events.count("michu_announced") == 1,
		"Le STOP réserve la prochaine borne en ville sans décaler la suite du parcours.")
	for i in 125:
		run.step(STEP, 0.0, false)
	_cross(run, 5)
	_check(run.boss is Run.Michu and run.phase == "boss_intro" and run.encounters._infractions == 0
		and events.count("michu_boss_started") == 1, "La vingtième infraction déclenche une seule entrée.")
	run.start(45)
	_speed(run, 20)
	run.start(45)
	_cross(run, 2)
	_check(run.boss == null and run.encounters._infractions == 0, "Le redémarrage annule la convocation.")
	var free := Run.new(true, false)
	free.start(45)
	_speed(free, 20)
	_cross(free, 2)
	_check(free.boss == null and free.encounters._michu_lap == 0, "Les courses sans boss restent libres.")


func _test_late_notice() -> void:
	var run := Run.new()
	run.start(45)
	run.spawns.clear_objects()
	var marker := Road.z_for_lap(2)
	_place(run, marker - 170.0)
	run.spawns._next_road_item_z = marker + 38.0
	run.spawns.fill()
	_check(not run.objects.is_empty(), "Un tour ordinaire est préparé avant sa borne.")
	run._traffic.plan_pattern_vehicle(1.0, marker + 110.0, -1)
	run._traffic.add_vehicle("car", -1, -1.0, 190.0)
	_speed(run, Run.MICHU_INFRACTIONS - 1)
	run.spawns.add_object(0.0, 0.1, "radar", {"speed_limit": 40})
	run.step(STEP, 0.0, false)
	_check(run.michu_lap == 2 and run.objects.size() == 1 and run.objects.front().type == "radar"
		and run.traffic.is_empty() and run._traffic.pattern_queue.is_empty(),
		"La convocation de Michu libère le prochain tour, y compris les rangées déjà préparées.")


func _test_priority() -> void:
	var run := Run.new()
	run.start_level_test(8, 24)
	_speed(run, 20)
	_check(run.encounters._michu_lap == 11, "Le tour 10 est déjà réservé au taxi.")
	_cross(run, 10)
	_check(run.boss != null and run.boss.id == "nyc_taxi", "Le taxi garde sa priorité.")
	if run.boss == null:
		return
	# La borne physique 11 est franchie pendant le combat du tour 10.
	_place(run, Road.z_for_lap(11) + 10.0)
	run.route.update_lap()
	run.encounters.finish_outro()
	_place(run, Road.z_for_lap(12) - 30.0)
	run.spawns.clear_objects()
	run.spawns.fill()
	_check(run.objects.is_empty(), "L’approche de Michu suit la borne décalée par le combat précédent.")
	_cross(run, 12)
	_check(run.lap == 11 and run.boss is Run.Michu, "Michu arrive au prochain tour logique libre.")


func _test_repeat() -> void:
	var run := Run.new()
	run.start(45)
	_speed(run, 40)
	_cross(run, 2)
	_check(run.boss is Run.Michu, "La seconde série d’infractions ne décale pas la première.")
	if not run.boss is Run.Michu:
		return
	run.encounters.finish_outro()
	_check(run.michu_lap == 3, "Les infractions entre la convocation et l’arrivée comptent pour la suite.")


func _test_toll() -> void:
	var run := Run.new()
	run.start_level_test(6, 74)
	_speed(run, 20)
	_cross(run, 8)
	_check(run.boss == null and run.toll != null and run.biome == "city", "La ville est annoncée avant le péage.")
	var clear := true
	for i in 900:
		clear = clear and run.objects.is_empty() and run.traffic.is_empty()
		run.step(STEP, 0.0, false)
		if run.boss != null:
			break
	_check(clear, "Les voies du péage et sa sortie restent libres jusqu’au début du contrôle.")
	_check(run.boss is Run.Michu and run.toll.paid, "Le contrôle attend la sortie du péage.")


func _test_limiters() -> void:
	var run := Run.new()
	run.start(21)
	_speed(run, 20)
	_cross(run, 2)
	if not run.boss is Run.Michu:
		_check(false, "Le vingtième excès de vitesse doit déclencher Michu.")
		return
	for i in 300:
		run.step(STEP, 0.0, false)
	run.continue_boss_dialogue()
	var boss := run.boss
	run.speed = 60.0
	_check(not run.radar_speed_ok(RADAR), "Le portique reste rouge à la limite exacte.")
	run.contacts.encounter(RADAR)
	_speed(run, 20)
	_check(boss.health == boss.max_health and run.encounters._infractions == 0 and run.encounters._michu_lap == 0,
		"Ni égalité ni excès ne blessent Michu. Ses radars ne le convoquent pas à nouveau.")
	run.speed = 59.0
	run.objects.clear()
	run.spawns.add_object(0.0, 0.1, "radar", {"lane_count": 1, "speed_limit": 60})
	run.step(STEP, 0.0, false)
	_check(boss.health == boss.max_health - 1 and boss.invulnerability == 6.0,
		"Un passage sous la limite retire un point et active le bouclier.")
	run.contacts.encounter(RADAR)
	_check(boss.health == boss.max_health - 1, "Le second passage est absorbé pendant six secondes.")
	boss.health = 1
	run.time += 6.01
	run.speed = 40.0
	run.spawns.add_object(0.0, 0.1, "radar", {"lane_count": 1, "speed_limit": 60})
	run.step(STEP, 0.0, false)
	for i in ceili(boss.outro_seconds / STEP) + 3:
		run.step(STEP, 0.0, false)
	_check(run.phase == "driving" and not run.finished and run.boss == null and not run.objects.is_empty(),
		"Après la dernière porte et la sortie du camion, la course reprend.")
	_cross(run, 3)
	_check(run.boss == null and run.lap == 3, "Le tour suivant n’impose aucun nouveau combat.")


func _test_coop() -> void:
	var coop := CoopRun.new()
	coop.start(45)
	var first := coop.players[0]
	var second := coop.players[1]
	_speed(first, 9)
	_speed(second, 10)
	first.objects.clear()
	first.spawns.add_object(1.0, 0.1, "stop_sign")
	for i in 125:
		coop.step(STEP, IDLE)
	_check(coop.camera_run() == second and first.michu_lap == 2 and second.michu_lap == 2,
		"Le STOP du deuxième joueur transfère la route avec la convocation commune.")
	for player in coop.players:
		_place(player, Road.z_for_lap(2) - 0.05, player.lane_x)
		player.speed = 70.0
	for i in 300:
		coop.step(STEP, IDLE)
	_check(first.phase == "boss_dialogue" and second.phase == first.phase and first.boss is Run.Michu,
		"Les deux joueurs arrivent au dialogue de Michu.")
	if not first.boss is Run.Michu:
		return
	coop.continue_boss_dialogue()
	second.objects.clear()
	_place(second, second.road_z, 1.0)
	_place(first, second.road_z, -1.0)
	second.speed = 40.0
	second.spawns.add_object(-1.0, 0.1, "radar", {"lane_count": 1, "speed_limit": 60})
	coop.step(STEP, IDLE)
	_check(second.boss.health == second.boss.max_health - 1 and first.boss == second.boss,
		"Le bus qui ne porte pas la route peut aussi blesser Michu.")
