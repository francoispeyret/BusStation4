extends SceneTree

const Run := preload("res://arcade/run.gd")
const Snowplow := preload("res://view/snowplow.gd")
const Scene := preload("res://arcade.tscn")
const FRAME := 1.0 / 60.0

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
	run._next_wave = INF
	run._traffic._next_spawn = INF
	return run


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
	_check(counts.size() == Run.LOOT_WEIGHTS.size(), "Le tirage peut fournir tous les bonus de route")
	for kind: String in Run.LOOT_WEIGHTS:
		var percentage := 100.0 * int(counts.get(kind, 0)) / DRAWS
		_check(absf(percentage - int(Run.LOOT_WEIGHTS[kind])) < 1.1,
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
	_collect(run, "alien")
	_check(run.alien_transport_active()
		and run._loot_ready_z.get("alien") == landing + Run.LOOT_COOLDOWN_OVERRIDES.alien,
		"La recharge du transport Alien s’étend au-delà de la borne d’atterrissage")


func _measure_jump(run: Run) -> Dictionary:
	var events := []
	var record := func(kind: String, points: int): events.append([kind, points])
	run.event_happened.connect(record)
	run.speed = 78.0
	run.combo_hundredths = Run.BASE_COMBO_HUNDREDTHS
	_place(run, "ramp", 0.0, run.lane_x)
	const STEP := 1.0 / 240.0
	run.step(STEP, 0.0, false)
	var spring_ready_at_takeoff := run.spring_ready
	var takeoff := run.distance
	var peak := run.jump_height
	for frame in 900:
		if run.jump_height == 0.0:
			break
		run.step(STEP, 0.0, false)
		peak = maxf(peak, run.jump_height)
	run.event_happened.disconnect(record)
	return {"peak": peak, "distance": run.distance - takeoff, "event": events.front() if events else [],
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
	for frame in 150:
		run.step(0.2, 0.0, false)
	_check(run.distance > armed_at + 500.0 and run.spring_ready, "Le ressort reste chargé au-delà de 500 m")
	_collect(run, "spring")
	_collect(run, "shock_absorber")
	_check(run.spring_ready and run.active_bonus == "shock_absorber" and run.bonus_remaining == 300.0,
		"L’amortisseur et le ressort peuvent être actifs simultanément")
	_collect(run, "pothole")
	_check(run.health == 3.0 and run.bumper_health == 1.0 and not run.flat, "L’amortisseur ignore les nids-de-poule")
	var spring := _measure_jump(run)
	_check(absf(spring.peak - 2.0 * normal.peak) < 0.01 and absf(spring.distance - 2.0 * normal.distance) < 0.2
		and normal.event == ["jump", 110] and spring.event == ["spring_jump", 220] and not spring.spring_ready_at_takeoff,
		"Le ressort se consomme au décollage et double la hauteur, la distance et les points du saut")
	var damped := _measure_jump(run)
	_check(absf(damped.peak - 0.25 * normal.peak) < 0.02 and damped.distance < 0.3 * normal.distance
		and damped.event == ["jump", 110], "Le ressort ne se cumule pas et l’amortisseur réduit le saut suivant")
	_collect(run, "shock_absorber")
	_verify_expiry(run, 300.0)
	_collect(run, "spring")
	run.start(27)
	_check(not run.spring_ready, "Une nouvelle course réinitialise le ressort")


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
	_check(run.combo_hundredths == 115 and events == [["jump", 110], ["spin", 58]],
		"La figure ajoute 0,05 au combo une seule fois pendant le saut")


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
	var cone := _place(run, "cone", 18.0)
	var ramp := _place(run, "ramp", 149.0)
	var outside := _place(run, "barrier", 152.0)
	var car := run._traffic.add_vehicle("car", -1, 1.0, 33.0)
	_collect(run, "snowflake")
	_check(run.spring_ready and run.active_bonus.is_empty() and is_equal_approx(run.snowplow.end_z - run.snowplow.z, 150.0)
		and is_equal_approx(run.snowplow.duration, 3.0), "Le flocon conserve le ressort et dégage 150 m à 180 km/h")
	_check(not cone in run.objects and not ramp in run.objects and outside in run.objects and not car in run.traffic
		and run.snowplow.objects.size() == 2 and run.snowplow.traffic.size() == 1,
		"Le chasse-neige retire les objets et véhicules de la distance annoncée")
	var entering := run._traffic.add_vehicle("bus", 1, 1.0, -0.1)
	run.step(0.2, 0.0, false)
	_check(not entering in run.traffic and run.snowplow.traffic.size() == 2,
		"Le trafic entrant dans la portion dégagée est aussi retiré")
	var debris := Snowplow.displaced(run, run.snowplow.objects, false)
	_check(debris.size() == 2 and debris[0].get("height", 0.0) == 0.0,
		"Le cône à 18 m reste au sol après 10 m de passage du chasse-neige")
	run.step(0.2, 0.0, false)
	debris = Snowplow.displaced(run, run.snowplow.objects, false)
	_check(debris.size() == 2 and debris[0].get("height", 0.0) > 0.0 and not is_equal_approx(debris[0].lane, cone.lane),
		"Le premier obstacle est projeté quand la lame l’atteint")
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
	run._next_wave = INF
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
	road.render_run(run)
	_check(road._snowplow.visible and road._visible_props.has(barrier.id), "Le camion et l’obstacle à projeter sont rendus ensemble")
	var initial_truck_z: float = run.road_z - road._snowplow.position.z
	run.step(0.2, 0.0, false)
	road.render_run(run)
	var truck_z: float = run.road_z - road._snowplow.position.z
	_check(is_equal_approx(truck_z - initial_truck_z, 10.0), "Le camion parcourt 10 m en 0,2 s")
	run.step(0.1, 0.0, false)
	road.render_run(run)
	_check(road._visible_props.has(barrier.id) and road._visible_props[barrier.id].position.y > 0.0,
		"La vue met en l’air l’objet dégagé par le chasse-neige")
	var snowplow: Snowplow = road._snowplow
	var beacon: SpotLight3D = snowplow._beacons.front() if snowplow._beacons.size() == 2 else null
	var initial_beacon_angle := beacon.rotation.y if beacon else 0.0
	for frame in 13:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	var before_takeoff := snowplow.position
	_check(snowplow.visible and beacon != null and beacon.light_energy > 0.0
		and not is_equal_approx(beacon.rotation.y, initial_beacon_angle), "Les deux projecteurs du chasse-neige tournent en course")
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(snowplow.visible and snowplow.position.y > before_takeoff.y and snowplow.position.z < before_takeoff.z,
		"Le chasse-neige continue vers l’avant et s’élève après les 150 m")
	run.road_z = run.snowplow.end_z + 1.0
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(snowplow.visible and not run.snowplow.is_empty(), "Dépasser la zone dégagée laisse le chasse-neige finir son vol")
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(not snowplow.visible and run.snowplow.is_empty(), "Le chasse-neige est retiré après son envol")
	root.remove_child(scene)
	scene.free()


func _test() -> void:
	_test_pickup_combo()
	_test_loot_weights()
	_test_loot_cooldown()
	_test_alien_cooldown()
	_test_flight()
	_test_trick_combo()
	_test_ghost()
	_test_snowplow()
	_test_bumper()
	_test_scene()
	await process_frame
	if not _failed:
		print("Bonus de route vérifiés : tirages, recharges, effets et HUD.")
	quit(1 if _failed else 0)
