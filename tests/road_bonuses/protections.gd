extends "fixture.gd"

const Snowplow := preload("res://view/snowplow.gd")


func check_protections() -> void:
	_test_ghost()
	_test_snowplow()
	_test_bumper()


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
	run.spawns.add_object(-1.0, 12.0, "barrier")
	run.spawns.add_object(1.49, 12.0, "cone")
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
