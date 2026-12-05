extends SceneTree

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Jackie := preload("res://arcade/bosses/jackie.gd")
const STEP := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_test_solo()
	_test_coop()
	if not _failed:
		print("Jackie vérifiée en solo et en coop : formations, objets, contrôle et fuite.")
	quit(1 if _failed else 0)


func _test_solo() -> void:
	var run := Run.new()
	run.start_level_test(Run.JACKIE_BOSS_LAP - 2, 41)
	_check(run.boss == null and run.biome_for_lap(Run.JACKIE_BOSS_LAP) == Jackie.BIOME,
		"Le Village est annoncé avant le cinquantième tour.")
	var events: Array[String] = []
	run.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	_place(run, Road.z_for_lap(Run.JACKIE_BOSS_LAP) - 0.08, 0.0, 0.0)
	run.step(STEP, 0.0, false)
	var boss := run.boss as Jackie
	_check(boss != null and run.phase == "boss_intro" and run.lap == 50 and run.biome == "village",
		"Le gang arrive à la borne du tour 50 dans le Village.")
	if boss == null:
		return
	_check(boss.cars.size() == 10 and boss.cars[5].z > boss.cars[0].z and boss.cars[0].z > 200.0,
		"Deux rangées de cinq voitures arrivent de l’horizon.")
	_drive(run, boss.entrance_seconds + STEP)
	_check(run.phase == "boss_dialogue" and absf(boss.cars[0].yaw) < 0.01
		and events.count("jackie_boss_drift") == 1 and events.count("jackie_boss_growl") == 1,
		"Le dérapage replace les véhicules dans le sens du bus avant le dialogue.")
	run.continue_boss_dialogue()
	var supplies: Array = run.objects.map(func(object: Dictionary): return object.type)
	_check("ramp" in supplies and "boost" in supplies and "shield" in supplies and Run.OIL_SPILL in supplies,
		"Les objets de route du combat comprennent tremplins, turbos, boucliers et flaques.")

	_drive(run, Jackie.FORMATION_SECONDS + STEP)
	_check(boss.cars[2].attack == "hypnosis" and boss.attack_target_lanes.size() == 1,
		"Dans la formation en V, seule la voiture centrale annonce une attaque.")
	_drive(run, Jackie.WARNING_SECONDS + STEP)
	_check(run.objects.any(func(object: Dictionary):
		return object.type == "hypnosis" and object.get("jackie_car_id") == 2),
		"L’hypnose déposée sur la route identifie la voiture qui l’a lâchée.")
	boss._warn_at = INF
	boss._supply_z = INF
	run.objects.clear()

	var centre := boss.cars[2]
	var lane_before: float = centre.lane
	run.step(STEP, -1.0, false)
	_check(centre.lane == lane_before, "Le volant ordinaire ne commande pas les voitures du gang.")
	_link_near_bus(run, run, 2)
	run.step(STEP, 0.0, false)
	_check(run.hypnosis_distance_remaining > 0.0 and centre.controlled,
		"Ramasser le disque permet de contrôler sa voiture.")
	run.step(STEP, -1.0, false)
	_check(centre.lane > lane_before, "Le véhicule suit le braquage inversé du bus.")
	_drive(run, 1.25, -1.0)
	_check(boss.health == 9 and centre.crash_progress >= 0.0 and not centre.controlled,
		"Le bord de la chaussée déclenche un seul dégât et libère la commande.")
	_drive(run, Jackie.SPIN_SECONDS)
	_check(events.count("jackie_car_explosion") == 1, "La voiture explose pendant sa vrille.")

	for car_id in [0, 1, 3, 4]:
		_eliminate(run, boss, car_id)
	_check(boss.health == 5 and boss.active_row == 1 and boss.cars[5].active,
		"La seconde rangée prend le relais au cinquième dégât.")
	run.objects.clear()
	_drive(run, Jackie.FORMATION_SECONDS + 1.0 + STEP)
	_check(boss.cars[6].attack != "" and boss.cars[8].attack != "" and boss.attack_target_lanes.size() == 2,
		"Deux voitures attaquent ensemble dans la formation alternée.")
	_drive(run, Jackie.WARNING_SECONDS + STEP)
	_check(run.objects.any(func(object: Dictionary): return object.type == Jackie.HOTDOG),
		"Une salve alternée dépose également un hot-dog au sol.")
	run.objects.clear()
	boss._warn_at = INF
	run._add_object(run.lane_x, 0.35, Jackie.HOTDOG)
	var health: float = run.health
	run.step(STEP, 0.0, false)
	_check(run.health == health - 0.25, "Le hot-dog au sol coûte un quart de cœur.")
	run.shield_active = true
	run._add_object(run.lane_x, 0.35, Jackie.HOTDOG)
	run.step(STEP, 0.0, false)
	_check(run.health == health - 0.25 and not run.shield_active, "Le bouclier arrête le hot-dog.")
	for car_id in range(5, 10):
		_eliminate(run, boss, car_id)
	_check(run.phase == "boss_outro" and boss.health == 0 and boss.cars[9].fleeing
		and events.count("jackie_boss_escape") == 1,
		"La dernière voiture s’enfuit après le dixième dégât.")
	var escape_z: float = run.road_z + boss.cars[9].z
	_drive(run, 1.0)
	_check(run.road_z + boss.cars[9].z > escape_z + 20.0, "La voiture en fuite accélère.")
	_drive(run, Jackie.OUTRO_SECONDS)
	_check(run.phase == "driving" and run.boss == null and not run.finished,
		"La course normale reprend après le départ de Jackie.")


func _test_coop() -> void:
	var coop := CoopRun.new()
	coop.start(41)
	var first := coop.players[0]
	var second := coop.players[1]
	first._begin_boss(Jackie)
	for frame in ceili((Jackie.ENTRANCE_SECONDS + STEP) / STEP):
		coop.step(STEP, IDLE)
	coop.continue_boss_dialogue()
	var boss := first.boss as Jackie
	_check(boss != null and second.boss == boss and second.phase == "driving",
		"Les partenaires partagent le même état de combat.")
	if boss == null:
		return
	boss._warn_at = INF
	boss._supply_z = INF
	first.objects.clear()
	_place(first, first.course_z(), -1.0, 0.0)
	_place(second, first.course_z(), 1.0, 7.0)
	_link_near_bus(first, first, 2)
	_link_near_bus(first, second, 3)
	coop.step(STEP, IDLE)
	var car_one := boss.cars[2]
	var car_two := boss.cars[3]
	_check(car_one.controlled_player == 0 and car_two.controlled_player == 1,
		"Chaque hypnose lie son propre joueur et son propre véhicule.")
	var lane_one: float = car_one.lane
	var lane_two: float = car_two.lane
	var depth_two: float = car_two.z
	var inputs: Array[Vector4] = [Vector4(-1.0, 0.0, 0.0, 0.0), Vector4(1.0, 1.0, 0.0, 0.0)]
	for frame in 15:
		coop.step(STEP, inputs)
	_check(car_one.lane > lane_one and car_two.lane < lane_two and car_two.z > depth_two,
		"Les commandes inversées horizontales et longitudinales agissent séparément.")
	first.health = 0.0
	first.end_run()
	var car_absolute_z: float = first.road_z + car_two.z
	coop.step(STEP, IDLE)
	_check(coop.camera_run() == second and car_two.controlled_player == 1 and car_one.controlled_player == -1,
		"La relève conserve le lien du joueur survivant et libère le véhicule de son partenaire.")
	_check(absf(second.road_z + car_two.z - car_absolute_z) < 1.0,
		"La relève préserve la position du véhicule dans le monde.")


func _link_near_bus(driver: Run, player: Run, car_id: int) -> void:
	driver._add_object(player.lane_x, player.road_z - driver.road_z + 0.35, "hypnosis",
		{"jackie_car_id": car_id})


func _eliminate(run: Run, boss: Jackie, car_id: int) -> void:
	run.objects.clear()
	_link_near_bus(run, run, car_id)
	run.step(STEP, 0.0, false)
	var car := boss.cars[car_id]
	var direction := -1.0 if car.lane >= 0.0 else 1.0
	for frame in 110:
		if not car.active:
			return
		run.step(STEP, direction, false)
	_check(false, "La voiture %d doit atteindre le bord." % car_id)


func _place(player: Run, course_z: float, lane: float, depth: float) -> void:
	player.depth_offset = depth
	player.road_z = player._road_z_at_course(course_z)
	player.lane_x = lane
	player.world_heading = atan(Road.road_slope(player.road_z))
	player.heading = 0.0


func _drive(run: Run, seconds: float, steering := 0.0) -> void:
	for frame in ceili(seconds / STEP):
		run.step(STEP, steering, false)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
