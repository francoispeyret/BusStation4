extends SceneTree

const CoopRun := preload("res://arcade/coop_run.gd")
const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const Snowplow := preload("res://arcade/bosses/snowplow.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const STEP := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	for player_index in 2:
		_test_taxi_bicycle(player_index)
		_test_taxi_hotdog(player_index)
		_test_spider_turbo(player_index)
		_test_spider_turbo_on_shoulder(player_index)
		_test_spider_attacks(player_index)
		_test_alien_jump(player_index)
		_test_alien_beam(player_index)
		_test_snowball(player_index)
	_test_alien_follow_depth()
	_test_spider_two_turbos()
	_test_spider_targeting()
	if not _failed:
		print("Objets des quatre boss vérifiés pour chacun des deux joueurs coop.")
	quit(1 if _failed else 0)


func _begin_combat(definition: Script) -> CoopRun:
	var coop := CoopRun.new()
	coop.start(41)
	var driver := coop.camera_run()
	driver.encounters.begin(definition)
	_drive(coop, driver.boss.entrance_seconds + STEP)
	coop.continue_boss_dialogue()
	_check(coop.players.all(func(player): return player.phase == "driving"), "Les deux bus sont en phase de combat.")
	# Placer les impacts de cette suite après les 50 m de reprise.
	for player in coop.players:
		player.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	driver.objects.clear()
	driver.traffic.clear()
	return coop


func _drive(coop: CoopRun, duration: float) -> void:
	for frame in ceili(duration / STEP):
		coop.step(STEP, IDLE)


func _place(player: Run, course_z: float, lane: float, depth: float) -> void:
	player.depth_offset = depth
	player.road_z = player._road_z_at_course(course_z)
	player.lane_x = lane
	player.world_heading = atan(Road.road_slope(player.road_z))
	player.heading = 0.0


func _test_taxi_bicycle(player_index: int) -> void:
	var coop := _begin_combat(Taxi)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Taxi
	boss._next_attack = INF
	boss._next_mark = INF
	var course_z := driver.course_z()
	_place(player, course_z, 0.0, 7.5)
	_place(partner, course_z, -1.7, 0.0)
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, Taxi.BICYCLE)
	coop.step(STEP, IDLE)
	_check(events.count(Taxi.BICYCLE) == 1 and boss.projectiles.size() == 1
		and boss.projectiles[0].kind == "bicycle", "Le Joueur %d lance le vélo depuis la marque." % (player_index + 1))
	_drive(coop, Taxi.BIKE_SECONDS + STEP)
	_check(boss.health == boss.max_health - 1 and driver.objects.is_empty(),
		"Le vélo du Joueur %d touche le taxi une fois." % (player_index + 1))


func _test_taxi_hotdog(player_index: int) -> void:
	var coop := _begin_combat(Taxi)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Taxi
	boss._next_attack = INF
	boss._next_mark = INF
	var course_z := driver.course_z()
	_place(player, course_z, 0.0, 7.5)
	_place(partner, course_z, -1.7, 0.0)
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	var start_z := 2.0 * (player.road_z - driver.road_z + 2.5)
	boss._add_projectile("hotdog", driver.time - Taxi.HOTDOG_SECONDS * 0.5, player.lane_x, start_z, 0.0)
	boss.projectiles.back().target_lane = player.lane_x
	_drive(coop, 0.25)
	_check(events.count("boss_player_hit") == 1 and player.health == Run.MAX_HEALTH - 0.25
		and partner.health == Run.MAX_HEALTH and boss.projectiles.is_empty(),
		"Le hot-dog atteint une fois le Joueur %d à sa profondeur." % (player_index + 1))


func _test_spider_turbo(player_index: int) -> void:
	var coop := _begin_combat(Spider)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Spider
	boss._next_sweep_at = INF
	boss._next_supply_z = INF
	var course_z := driver.course_z()
	_place(player, course_z, Spider.BOOST_LANE, 0.0)
	_place(partner, course_z, 0.0, 0.0)
	driver.speed = Run.INITIAL_TARGET_SPEED
	boss.z = Spider.CONTACT_DISTANCE + 3.0
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	driver.spawns.add_object(player.lane_x, 0.35, "boost")
	_drive(coop, 1.3)
	_check(events.count("boost") == 1 and events.count("spider_boss_hit") == 1
		and boss.health == boss.max_health - 1 and player.boost > 0.0 and partner.boost == 0.0,
		"Le turbo du Joueur %d lui permet de toucher une fois le flanc de l’Araignée." % (player_index + 1))
	_drive(coop, 1.0)
	_check(events.count("spider_boss_hit") == 1 and boss.health == boss.max_health - 1,
		"Le Joueur %d ne peut porter qu’un coup pendant ce turbo." % (player_index + 1))


func _test_spider_turbo_on_shoulder(player_index: int) -> void:
	var coop := _begin_combat(Spider)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Spider
	boss._next_sweep_at = INF
	boss._next_supply_z = INF
	boss.z = Spider.FOLLOW_DISTANCE
	var course_z := driver.course_z()
	_place(player, course_z, Spider.BOOST_LANE, 0.0)
	_place(partner, course_z, -2.8, Run.MAX_DEPTH_OFFSET)
	partner.motion.update_wheel_contact()
	driver.speed = Run.INITIAL_TARGET_SPEED * Run.SHOULDER_SPEED_FACTOR
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, "boost")
	for _frame in ceili(4.1 / STEP):
		course_z = driver.course_z()
		_place(player, course_z, Spider.BOOST_LANE, 0.0)
		_place(partner, course_z, -2.8, Run.MAX_DEPTH_OFFSET)
		coop.step(STEP, IDLE)
	_check(partner.shoulder_contact > 0.0 and is_equal_approx(player.speed, Run.BOOST_SPEED)
		and player.speed == partner.speed,
		"Le turbo accélère les deux bus même si le partenaire roule sur l’accotement.")
	_check(events.count("boost") == 1 and events.count("spider_boss_hit") == 1
		and boss.health == boss.max_health - 1 and player.boost > 0.0 and partner.boost == 0.0,
		"Le Joueur %d rattrape le flanc avec un turbo même derrière son partenaire sur l’accotement." % (player_index + 1))


func _test_spider_two_turbos() -> void:
	var coop := _begin_combat(Spider)
	var driver := coop.camera_run()
	var boss := driver.boss as Spider
	boss._next_sweep_at = INF
	boss._next_supply_z = INF
	boss.z = Spider.FOLLOW_DISTANCE
	var lanes := [-Spider.BOOST_LANE, Spider.BOOST_LANE]
	var depths := [0.0, Run.MAX_DEPTH_OFFSET]
	var hitters: Array[int] = []
	for player_index in 2:
		var player := coop.players[player_index]
		_place(player, driver.course_z(), lanes[player_index], depths[player_index])
		driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, "boost")
		player.event_happened.connect(func(kind: String, _points: int):
			if kind == "spider_boss_hit":
				hitters.append(player_index))
	for _frame in ceili(3.0 / STEP):
		var course_z := driver.course_z()
		for player_index in 2:
			_place(coop.players[player_index], course_z, lanes[player_index], depths[player_index])
		coop.step(STEP, IDLE)
	_check(hitters == [1, 0] and boss.health == boss.max_health - 2,
		"Avec deux turbos, le bus le plus avancé touche en premier, puis son partenaire.")


func _test_spider_attacks(player_index: int) -> void:
	var coop := _begin_combat(Spider)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Spider
	boss._next_supply_z = INF
	var course_z := driver.course_z()
	_place(player, course_z, 1.65, 7.5)
	_place(partner, course_z, -1.65, 0.0)
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	boss._begin_sweep_warning(driver)
	boss._sweep_from = player.lane_x
	boss._sweep_to = player.lane_x - 0.2
	boss.beam_lane = player.lane_x
	boss.beam_z = player.road_z - driver.road_z + 0.35
	_drive(coop, Spider.SWEEP_WARNING_SECONDS - 2.0 * STEP)
	_check(events.count("spider_laser_hit") == 0 and player.health == Run.MAX_HEALTH
		and boss.sweep_warning > 0.0, "Le pré-laser laisse au Joueur %d le temps de réagir." % (player_index + 1))
	_drive(coop, 0.15)
	_check(events.count("spider_laser_hit") == 1 and player.health == Run.MAX_HEALTH - 0.25
		and partner.health == Run.MAX_HEALTH, "Le laser atteint une fois le Joueur %d." % (player_index + 1))
	boss.stop_attacks()
	boss.target_lane = player.lane_x
	boss.charge_z = player.road_z - driver.road_z + 0.35
	boss._charge_at = driver.time + STEP * 0.5
	coop.step(STEP, IDLE)
	_check(events.count("spider_blast_hit") == 1 and player.health == Run.MAX_HEALTH - 0.75
		and partner.health == Run.MAX_HEALTH, "La décharge atteint une fois le Joueur %d." % (player_index + 1))


func _test_spider_targeting() -> void:
	var coop := _begin_combat(Spider)
	var first := coop.players[0]
	var second := coop.players[1]
	var boss := first.boss as Spider
	var course_z := first.course_z()
	_place(first, course_z, -2.0, 0.0)
	_place(second, course_z, 2.0, Run.MAX_DEPTH_OFFSET)
	boss._begin_sweep_warning(first)
	_check(minf(boss._sweep_from, boss._sweep_to) <= first.lane_x
		and maxf(boss._sweep_from, boss._sweep_to) >= first.lane_x
		and maxf(boss._sweep_from, boss._sweep_to) < second.lane_x
		and is_equal_approx(first.boss_relative_z(boss.beam_z), Spider.BEAM_AHEAD),
		"Le premier balayage vise la voie extérieure et la profondeur du Joueur 1.")
	boss._queued_charges = 1
	boss._begin_charge(first)
	_check(boss.target_lane == second.lane_x
		and is_equal_approx(second.boss_relative_z(boss.charge_z), Spider.CHARGE_AHEAD),
		"La décharge suivante se centre sur le Joueur 2 à l’autre bout de la route.")
	var blast_z := first.road_z + boss.charge_z
	second._take_shared_road(first)
	_check(is_equal_approx(second.road_z + boss.charge_z, blast_z),
		"Le changement de pilote du monde conserve la position annoncée de la décharge.")
	boss._fire_charge(second)
	_check(second.health == Run.MAX_HEALTH - 0.5 and first.health == Run.MAX_HEALTH,
		"La décharge touche le Joueur 2 à la profondeur visée.")
	boss._next_stomp_at = second.time
	boss._advance_stomp(second)
	var stomp_x := boss.stomp_lane * Road.LANE_WIDTH
	_check(stomp_x < -second.road_half_width and stomp_x > -second.drivable_half_width,
		"La patte suivante frappe l’accotement du côté du Joueur 1 après le changement de pilote.")
	boss._begin_sweep_warning(second)
	_check(minf(boss._sweep_from, boss._sweep_to) > first.lane_x
		and minf(boss._sweep_from, boss._sweep_to) <= second.lane_x
		and maxf(boss._sweep_from, boss._sweep_to) >= second.lane_x
		and is_equal_approx(second.boss_relative_z(boss.beam_z), Spider.BEAM_AHEAD),
		"Le balayage suivant revient à la voie extérieure du Joueur 2.")


func _test_alien_jump(player_index: int) -> void:
	var coop := _begin_combat(Alien)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Alien
	boss._next_ramp_z = INF
	boss._next_spring_z = INF
	var course_z := driver.course_z()
	_place(player, course_z, 0.0 if player_index == 0 else 2.0, 0.0 if player_index == 0 else 7.5)
	_place(partner, course_z, -1.7 if player_index == 0 else 0.0, 0.0)
	boss.lane = 0.0
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, "spring")
	coop.step(STEP, IDLE)
	_check(player.spring_ready and not partner.spring_ready, "Le Joueur %d ramasse le ressort." % (player_index + 1))
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.35, "ramp")
	# Les bus repartent à l’arrêt. Laisser le temps de rejoindre le tremplin puis de retomber.
	_drive(coop, Run.SPRING_JUMP_SECONDS + 0.5)
	_check(events.count("spring_jump") == 1 and events.count("alien_boss_hit") == 1
		and boss.health == boss.max_health - 1 and player.jump_height == 0.0,
		"Le saut renforcé du Joueur %d atteint la soucoupe dans son repère de profondeur." % (player_index + 1))


func _test_alien_follow_depth() -> void:
	var coop := _begin_combat(Alien)
	var driver := coop.camera_run()
	var partner := coop.players[1]
	var boss := driver.boss as Alien
	boss._next_ramp_z = INF
	boss._next_spring_z = INF
	for rear_index in 2:
		var rear := coop.players[rear_index]
		var front := coop.players[1 - rear_index]
		var course_z := driver.course_z()
		_place(rear, course_z, -1.0, 0.0)
		_place(front, course_z, 1.0, Run.MAX_DEPTH_OFFSET)
		coop.step(STEP, IDLE)
		_check(coop.camera_run() == driver and absf(rear.boss_relative_z(boss.z) - Alien.FLIGHT_DISTANCE) <= 0.56,
			"L’ovni prend le Joueur %d pour repère de profondeur quand il est derrière." % (rear_index + 1))
	boss._return_from_z = Alien.ATTACK_DISTANCE
	boss._set_combat_phase(Alien.CombatPhase.RETURNING, driver.time - Alien.RETURN_SECONDS * 0.5)
	coop.step(STEP, IDLE)
	var progress := smoothstep(0.0, Alien.RETURN_SECONDS, driver.time - boss._phase_started_at)
	var return_z := lerpf(partner.boss_relative_z(Alien.ATTACK_DISTANCE), Alien.FLIGHT_DISTANCE, progress)
	_check(is_equal_approx(partner.boss_relative_z(boss.z), return_z),
		"L’ovni revient vers la profondeur du bus arrière après l’attaque.")
	_drive(coop, Alien.RETURN_SECONDS * 0.5)
	partner.health = 0.0
	coop.step(STEP, IDLE)
	_check(boss.combat_phase == Alien.CombatPhase.CLOSE and absf(boss.z - Alien.FLIGHT_DISTANCE) <= 0.56,
		"L’ovni suit la profondeur du bus encore en jeu quand l’autre est éliminé.")


func _test_alien_beam(player_index: int) -> void:
	var coop := _begin_combat(Alien)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Alien
	boss._next_ramp_z = INF
	boss._next_spring_z = INF
	var course_z := driver.course_z()
	_place(player, course_z, 0.0, 7.5)
	_place(partner, course_z, -1.7, 0.0)
	boss._set_combat_phase(Alien.CombatPhase.ATTACKING, driver.time - Alien.BEAM_TELEPORT_AT)
	boss._attack_z = driver.road_z + Alien.ATTACK_DISTANCE
	boss._open_beams(driver)
	var beam: Dictionary = boss.beams.front()
	beam.lane = player.lane_x
	beam.absolute_z = player.road_z + 0.60
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	coop.step(STEP, IDLE)
	var event := String(beam.vehicle) + "_hit"
	var damage := 1.0 if beam.vehicle == "bus" else 0.5
	_check(beam.teleported and events.count(event) == 1 and player.health == Run.MAX_HEALTH - damage
		and partner.health == Run.MAX_HEALTH, "Le véhicule téléporté par le rayon atteint le Joueur %d." % (player_index + 1))


func _test_snowball(player_index: int) -> void:
	var coop := _begin_combat(Snowplow)
	var driver := coop.camera_run()
	var player := coop.players[player_index]
	var partner := coop.players[1 - player_index]
	var boss := driver.boss as Snowplow
	boss._next_shield_z = INF
	var outer_lane := driver.road_half_width / Road.LANE_WIDTH - 0.06
	var first_z := boss.course.start_z
	_check(boss.course.end_z == first_z and boss.course.bank_side(outer_lane, first_z) == 0,
		"Les jets commencent sans banc de neige prédéposé en coop.")
	driver.speed = Run.INITIAL_TARGET_SPEED
	for _frame in 2 * 60:
		var reference_z := driver.course_z()
		_place(driver, reference_z, 0.0, 0.0)
		_place(coop.players[1], reference_z, 0.0, 7.5)
		coop.step(STEP, IDLE)
	var course_z := driver.course_z()
	var left_edge := boss.course.bounds(course_z, -1).y
	var right_edge := boss.course.bounds(course_z, 1).x
	_check(is_equal_approx(right_edge - left_edge, 2.5), "Le couloir du chasse-neige laisse deux voies et demie à deux joueurs.")
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	_place(player, course_z, -outer_lane, 7.5)
	_place(partner, course_z, 0.0, 0.0)
	coop.step(STEP, IDLE)
	_check(events.count("snowplow_bank_hit") == 1 and player.health == Run.MAX_HEALTH - 0.25
		and partner.health == Run.MAX_HEALTH, "Le banc gauche atteint le Joueur %d sur l’extérieur de la chaussée." % (player_index + 1))
	course_z = driver.course_z()
	_place(player, course_z, 0.0, 7.5)
	_place(partner, course_z, 0.0, 0.0)
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.3, "shield")
	coop.step(STEP, IDLE)
	_check(player.shield_active and not partner.shield_active,
		"Le Joueur %d ramasse le bouclier du chasse-neige." % (player_index + 1))
	_place(player, driver.course_z(), outer_lane, 7.5)
	coop.step(STEP, IDLE)
	_check(not player.shield_active and events.count("snowplow_snowball") == 1
		and boss.projectiles.size() == 1, "Le Joueur %d transforme la neige en projectile." % (player_index + 1))
	var cleared_z := player.road_z
	_check(boss.course.is_cleared(cleared_z - 4.0, 1) and boss.course.is_cleared(cleared_z + 20.0, 1)
		and not boss.course.is_cleared(cleared_z - 4.1, 1) and not boss.course.is_cleared(cleared_z + 20.1, 1)
		and not boss.course.is_cleared(cleared_z, -1),
		"Le Joueur %d dégage le banc sur 20 m devant son bus et 4 m derrière." % (player_index + 1))
	if not boss.projectiles.is_empty():
		var shot: Dictionary = boss.projectiles.front()
		_check(is_equal_approx(shot.z, 1.0 - player.boss_relative_z(0.0)),
			"La boule apparaît à l’avant du bus du Joueur %d." % (player_index + 1))
	_drive(coop, Snowplow.SNOWBALL_SECONDS + STEP)
	_check(boss.health == boss.max_health - 1,
		"La boule du Joueur %d touche le chasse-neige." % (player_index + 1))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)
