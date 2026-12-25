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
	_test_stationary_drops()
	_test_coop()
	_test_first_coop_drop()
	if not _failed:
		print("Jackie vérifiée en solo et en coop : formations, boules disco, accotements et fuite.")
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
	_check(is_equal_approx(boss.cars[0].lane, -2.0) and is_equal_approx(boss.cars[4].lane, 2.0)
		and is_equal_approx(boss.cars[5].lane, -2.0) and is_equal_approx(boss.cars[9].lane, 2.0),
		"Les deux rangées occupent aussi le centre des accotements en solo.")
	run.continue_boss_dialogue()
	var supplies: Array = run.objects.map(func(object: Dictionary): return object.type)
	_check("ramp" in supplies and "boost" in supplies and "shield" in supplies and Run.OIL_SPILL in supplies,
		"Les objets de route du combat comprennent tremplins, turbos, boucliers et flaques.")

	var initial_z: float = boss.cars[0].z
	_drive(run, 0.5)
	_check(is_equal_approx(boss.cars[0].z - initial_z, 6.0) and boss.attack_target_lanes.is_empty(),
		"La voiture rejoint progressivement sa formation avant de viser le bus.")
	_drive(run, Jackie.FORMATION_SECONDS - 0.5 + STEP)
	_check(boss.cars[2].attack == Jackie.DISCO_BALL and boss.attack_target_lanes.size() == 1,
		"Dans la formation en V, seule la voiture centrale annonce une attaque.")
	_drive(run, Jackie.WARNING_SECONDS + STEP)
	var attack_objects := run.objects.filter(func(object): return object.has("jackie_car_id"))
	_check(attack_objects.size() == 1 and attack_objects[0].type == Jackie.DISCO_BALL
		and attack_objects[0].jackie_car_id == 2 and events.count("jackie_disco_drop") == 1
		and events.count("jackie_attack_hypnosis") == 0,
		"La voiture lâche une boule neutre qui conserve son identité.")
	boss._warn_at = INF
	boss._supply_z = INF
	if not attack_objects.is_empty():
		var ball: Dictionary = attack_objects[0]
		_check(_gap_before_contact(run, run.road_z + ball.z, ball.lane, "hypnosis") > 24.0,
			"La première boule est visible avant d’atteindre sa distance de révélation.")
		_test_solo_reveal(run, ball, events)
	run.objects.clear()
	_test_drop_rate(run, boss)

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
	_drive(run, 1.12, -1.0)
	_check(boss.health == 10 and centre.lane > run.road_half_width / Run.LANE_WIDTH
		and centre.crash_progress < 0.0, "Entrer sur l’accotement ne détruit pas la voiture.")
	_drive(run, 0.55, -1.0)
	_check(boss.health == 9 and centre.crash_progress >= 0.0 and not centre.controlled,
		"Atteindre le bord extérieur de l’accotement déclenche un seul dégât.")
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
	_check(run.objects.any(func(object: Dictionary):
		return object.type == Jackie.DISCO_BALL and object.jackie_payload == Jackie.HOTDOG),
		"Une salve alternée peut révéler un hot-dog après sa boule disco.")
	run.objects.clear()
	boss._warn_at = INF
	run.spawns.add_object(run.lane_x, 0.35, Jackie.HOTDOG)
	var health: float = run.health
	run.step(STEP, 0.0, false)
	_check(run.health == health - 0.25, "Le hot-dog au sol coûte un quart de cœur.")
	run.shield_active = true
	run.spawns.add_object(run.lane_x, 0.35, Jackie.HOTDOG)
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


func _test_solo_reveal(run: Run, ball: Dictionary, events: Array[String]) -> void:
	var ball_id: int = ball.id
	var world_z: float = run.road_z + ball.z
	for frame in 150:
		if ball.type != Jackie.DISCO_BALL:
			break
		run.step(STEP, 0.0, false)
	var gap := _gap_before_contact(run, world_z, ball.lane, "hypnosis")
	_check(ball.type == "hypnosis" and ball.id == ball_id and ball.jackie_revealed_at >= ball.jackie_dropped_at
		and absf(run.road_z + ball.z - world_z) < 0.00001
		and gap >= 19.5 and gap <= 20.0 and events.count("jackie_attack_hypnosis") == 1
		and run.hypnosis_distance_remaining == 0.0,
		"La boule révèle son objet environ vingt mètres avant le premier contact possible.")


func _test_stationary_drops() -> void:
	var run := Run.new()
	run.start_level_test(Run.JACKIE_BOSS_LAP - 1, 41)
	_drive(run, Jackie.ENTRANCE_SECONDS + STEP)
	run.continue_boss_dialogue()
	run.target_speed = 0.0
	_drive(run, 120.0)
	var balls := run.objects.filter(func(item): return item.has("jackie_car_id"))
	_check(run.speed == 0.0 and balls.size() == Jackie.ROW_SIZE
		and balls.any(func(item): return item.jackie_payload == "hypnosis"),
		"Après deux minutes à l’arrêt, une boule par emplacement et l’hypnose reste accessible.")
	run.target_speed = Run.INITIAL_TARGET_SPEED
	_drive(run, 10.0)
	_check(run.objects.any(func(item): return item.has("jackie_car_id") and item.jackie_dropped_at > 120.0),
		"Les salves reprennent dès que les voitures avancent.")


func _test_drop_rate(run: Run, boss: Jackie) -> void:
	# La première salve a déjà donné une hypnose. Sur les six suivantes, trois sont possibles.
	var hypnosis_count := 0
	for volley in 6:
		boss._plan_attacks(run)
		boss._release_attacks(run)
		boss.fill_road(run)
		var hypnosis_balls := run.objects.filter(func(object):
			return object.type == Jackie.DISCO_BALL and object.jackie_payload == "hypnosis")
		_check(hypnosis_balls.size() == volley % 2, "Une salve sur deux propose une seule hypnose.")
		hypnosis_count += hypnosis_balls.size()
		run.objects.clear()
	_check(hypnosis_count == 3, "La cadence laisse des salves de hot-dogs sans bloquer le combat.")
	boss._warn_at = INF


func _start_coop_combat() -> CoopRun:
	var coop := CoopRun.new()
	coop.start(41)
	var first := coop.players[0]
	first.encounters.begin(Jackie)
	for frame in ceili((Jackie.ENTRANCE_SECONDS + STEP) / STEP):
		coop.step(STEP, IDLE)
	coop.continue_boss_dialogue()
	return coop


func _test_coop() -> void:
	var coop := _start_coop_combat()
	var first := coop.players[0]
	var second := coop.players[1]
	var boss := first.boss as Jackie
	_check(boss != null and second.boss == boss and second.phase == "driving",
		"Les partenaires partagent le même état de combat.")
	if boss == null:
		return
	_check(is_equal_approx(boss.cars[0].lane, -3.0) and is_equal_approx(boss.cars[4].lane, 3.0),
		"La rangée couvre les accotements de la route à cinq voies en coop.")
	boss._warn_at = INF
	boss._supply_z = INF
	first.objects.clear()
	_test_coop_hypnosis_rotation(boss, first, second)
	_place(first, first.course_z(), -1.0, 0.0)
	_place(second, first.course_z(), 1.0, 7.0)
	_test_coop_reveal(coop, first, second)
	first.objects.clear()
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


func _test_coop_hypnosis_rotation(boss: Jackie, first: Run, second: Run) -> void:
	_place(first, first.course_z(), -1.5, 0.0)
	_place(second, first.course_z(), 1.5, 7.0)
	var hypnosis_lanes: Array[float] = []
	for volley in 3:
		boss._plan_attacks(first)
		boss._release_attacks(first)
		boss.fill_road(first)
		for object in first.objects:
			if object.type == Jackie.DISCO_BALL and object.jackie_payload == "hypnosis":
				hypnosis_lanes.append(object.lane)
		first.objects.clear()
	_check(hypnosis_lanes == [-1.5, 1.5],
		"L’hypnose alterne entre les deux joueurs même avec une salve de hot-dogs entre les deux.")
	boss._warn_at = INF


func _test_coop_reveal(coop: CoopRun, first: Run, second: Run) -> void:
	first.speed = 70.0
	first.spawns.add_object(second.lane_x, second.road_z - first.road_z + 24.7, Jackie.DISCO_BALL, {
		"jackie_car_id": 3, "jackie_payload": Jackie.HOTDOG, "jackie_dropped_at": first.time,
	})
	var ball: Dictionary = first.objects.front()
	coop.step(STEP, IDLE)
	_check(ball.type == Jackie.DISCO_BALL and second.health == Run.MAX_HEALTH,
		"La boule est encore neutre quand le bus avancé est à plus de vingt mètres du contact.")
	for frame in 60:
		if ball.type != Jackie.DISCO_BALL:
			break
		coop.step(STEP, IDLE)
	var world_z: float = first.road_z + ball.z
	var front_gap := _gap_before_contact(second, world_z, ball.lane, Jackie.HOTDOG)
	var rear_gap := _gap_before_contact(first, world_z, ball.lane, Jackie.HOTDOG)
	_check(ball.type == Jackie.HOTDOG and ball.jackie_revealed_at >= ball.jackie_dropped_at
		and front_gap >= 19.5 and front_gap <= 20.0 and rear_gap > 24.0 and second.health == Run.MAX_HEALTH,
		"Le hot-dog se révèle vingt mètres avant le contact avec le bus de tête en coop.")


func _test_first_coop_drop() -> void:
	var coop := _start_coop_combat()
	var first := coop.players[0]
	var second := coop.players[1]
	_place(second, first.course_z(), 0.0, Run.MAX_DEPTH_OFFSET)
	for frame in ceili((Jackie.FORMATION_SECONDS + Jackie.WARNING_SECONDS + STEP) / STEP):
		coop.step(STEP, IDLE)
	var drops := first.objects.filter(func(object): return object.has("jackie_car_id"))
	_check(drops.size() == 1 and drops[0].type == Jackie.DISCO_BALL
		and _gap_before_contact(second, first.road_z + drops[0].z, drops[0].lane, "hypnosis") > 24.0,
		"Le bus avancé au maximum voit la boule disco tomber avant la révélation.")


func _gap_before_contact(run: Run, world_z: float, lane: float, kind: String) -> float:
	var tangent := atan(Road.road_slope(world_z))
	var road_direction := Vector2(sin(tangent), cos(tangent))
	var ball_position := Vector2(Road.road_x(world_z) + lane * Run.LANE_WIDTH, world_z)
	var bus_position := Vector2(Road.road_x(run.road_z) + run.lane_x * Run.LANE_WIDTH, run.road_z)
	var yaw := run.world_heading - tangent
	var projected_nose := Vector2(Run.BUS_HALF_WIDTH, Run.BUS_HALF_LENGTH).dot(Vector2(absf(sin(yaw)), absf(cos(yaw))))
	return (ball_position - bus_position).dot(road_direction) - projected_nose - Run.FOOTPRINTS[kind][1]


func _link_near_bus(driver: Run, player: Run, car_id: int) -> void:
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, "hypnosis",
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
