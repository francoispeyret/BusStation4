extends SceneTree

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const BOSS_LAP := Run.ALIEN_BOSS_LAP
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array[String] = []
var _failed := false


func _initialize() -> void:
	_run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	_test_combat()
	_test_beams()
	_test_ride(4, 200.0, false)
	_test_ride(BOSS_LAP, 960.0, true)
	_test_overlapping_boss_schedule()
	if not _failed:
		print("Alien vérifié : dix impacts de ressort, téléportation à distance, destruction et transport jusqu’à la borne.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _reset(seed_value: int) -> void:
	_run.start(seed_value)
	_run.objects.clear()
	_run._next_wave = INF
	_run._traffic._next_spawn = INF
	_events.clear()


func _drive(seconds: float, lane := 0.0, clear_traffic := false) -> void:
	for _frame in ceili(seconds / FRAME):
		if not _run.alien_transport_active():
			_run.lane_x = lane
			_run.world_heading = atan(Road.road_slope(_run.road_z))
		if clear_traffic:
			_run.traffic.clear()
		_run.step(FRAME, 0.0, false)


func _begin_intro(seed_value := 41) -> void:
	_reset(seed_value)
	_run.road_z = Road.z_for_lap(BOSS_LAP) - 0.10
	_drive(FRAME)


func _start_combat() -> void:
	_drive(Alien.ENTRANCE_SECONDS + FRAME)
	_run.continue_boss_dialogue()


func _wait_for_phase(boss: Alien, expected: Alien.CombatPhase, lane := 0.0, clear_traffic := false) -> bool:
	for _frame in 600:
		if boss.combat_phase == expected:
			return true
		_drive(FRAME, lane, clear_traffic)
	_check(false, "La soucoupe atteint la phase %s." % Alien.CombatPhase.find_key(expected))
	return false


func _drive_attack_window(boss: Alien, powered: bool) -> void:
	var springs := _run.objects.filter(func(object: Dictionary): return object.type == "spring")
	var ramps := _run.objects.filter(func(object: Dictionary): return object.type == "ramp")
	var has_aligned_pair: bool = springs.size() == 1 and ramps.size() == 1 \
		and springs[0].lane == ramps[0].lane and springs[0].z < ramps[0].z
	_check(has_aligned_pair, "Une paire ressort-tremplin alignée est disponible pendant la phase proche.")
	if not has_aligned_pair:
		return
	var lane: float = ramps[0].lane
	var previous_health := boss.health
	for _frame in 360:
		if boss.combat_phase != Alien.CombatPhase.CLOSE or boss.health < previous_health:
			break
		if not powered:
			_run.spring_ready = false
		_drive(FRAME, lane, true)


func _test_combat() -> void:
	_begin_intro()
	_check(_run.lap == BOSS_LAP and _run.biome == "mesa" and _run.phase == "boss_intro"
		and _run.boss.health == 10 and _run.boss.max_health == 10,
		"L’Alien entre à la borne du vingtième tour avec dix points de vie.")
	var sky_height: float = _run.boss.height
	_drive(Alien.ENTRANCE_SECONDS * 0.5)
	_check(_run.boss.height < sky_height and _run.boss.height > Alien.FLIGHT_HEIGHT,
		"La soucoupe descend progressivement avant de stabiliser son vol.")
	_start_combat()
	_check(_run.phase == "driving" and _events.count("alien_boss_started") == 1 and _run.biome_for_lap(BOSS_LAP + 8) == "mesa",
		"La confirmation lance le combat dans un mesa continu.")
	var boss := _run.boss as Alien
	_drive_attack_window(boss, true)
	_check(_events.count("spring") == 1 and _events.count("spring_jump") == 1 and boss.health == 9
		and not _run.spring_ready, "Le premier saut renforcé consomme sa charge et retire un point de vie.")
	if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, 0.0, true) \
			or not _wait_for_phase(boss, Alien.CombatPhase.CLOSE, 0.0, true):
		return
	_drive_attack_window(boss, false)
	_check(_events.count("jump") == 1 and boss.health == 9, "Un tremplin ordinaire ne touche pas la soucoupe.")
	for strike in range(2, 11):
		if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, 0.0, true) \
				or not _wait_for_phase(boss, Alien.CombatPhase.CLOSE, 0.0, true):
			return
		_drive_attack_window(boss, true)
		_check(boss.health == 10 - strike and not _run.spring_ready,
			"La paire de la phase proche permet de retirer un point de vie (%d)." % strike)
	_check(_run.lap > BOSS_LAP and _run.biome == "mesa" and _run.biome_for_lap(BOSS_LAP + 1) == "mesa",
		"La prochaine borne prolonge le mesa pendant le combat.")
	_check(_run.phase == "boss_outro" and _events.count("alien_boss_hit") == 10 and _events.count("boss_defeated") == 1,
		"Le dixième choc ouvre la chute de la soucoupe.")
	_drive(Alien.TOUCHDOWN_AT + FRAME)
	_check(is_equal_approx(boss.roll, -PI * 0.5) and _events.count("alien_boss_crash") == 1
		and boss.breakup_poses.is_empty(),
		"La soucoupe touche le sol sur la tranche.")
	for index in Alien.BREAKUP_TIMES.size():
		_drive(Alien.BREAKUP_TIMES[index] - _run._phase_time + FRAME)
		_check(_events.count("alien_boss_explosion") == index + 1 and boss.breakup_poses.size() == index + 1,
			"L’explosion %d se produit pendant le roulement." % (index + 1))
	_drive(Alien.OUTRO_SECONDS)
	_check(_run.boss == null and _run.phase == "driving" and boss.lane < -10.0 and _events.count("alien_boss_finished") == 1,
		"La soucoupe quitte la route par la gauche et la course reprend.")


func _test_beams() -> void:
	var sizes := {}
	for seed_value in 12:
		_begin_intro(seed_value)
		_start_combat()
		var boss := _run.boss as Alien
		if not _wait_for_phase(boss, Alien.CombatPhase.RETREATING, 0.25) \
				or not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, 0.25):
			return
		var beams := boss.beams
		sizes[beams.size()] = true
		_check(beams.size() in [1, 2, 3] and absf(beams[0].lane - 0.25) < 0.01
			and boss.z >= Alien.ATTACK_DISTANCE - 2.0 and _run.traffic.is_empty(),
			"La soucoupe s’éloigne avant de cibler la voie du bus.")
		if beams.is_empty():
			return
		var count := beams.size()
		var aim: float = beams[0].lane
		_drive(Alien.BEAM_TELEPORT_AT + FRAME, aim)
		_check(_run.traffic.size() == count and _run.traffic.all(func(vehicle: Dictionary): return vehicle.z > 50.0),
			"Chaque faisceau matérialise un véhicule à plus de 50 mètres du bus.")
		_drive(1.0, aim)
		_check(_run.health == Run.MAX_HEALTH, "Le joueur a le temps de quitter la voie ciblée.")
		_drive(3.0, aim)
		_check(_run.health < Run.MAX_HEALTH, "Rouler dans la cible cause un véritable choc de circulation.")
		_check(boss.combat_phase == Alien.CombatPhase.CLOSE and absf(boss.z - Alien.FLIGHT_DISTANCE) < 1.0,
			"Après l’attaque, la soucoupe revient à portée du saut.")
	_check(sizes.size() == 3, "Le nombre de faisceaux varie entre un, deux et trois.")


func _test_ride(destination: int, starting_distance: float, reaches_max_speed: bool) -> void:
	_reset(11)
	var marker := Road.z_for_lap(destination)
	_run.road_z = marker - starting_distance
	_drive(FRAME, 1.0)
	_run._add_object(1.0, 0.35, "alien")
	_drive(FRAME, 1.0)
	_check(_run.alien_transport_active() and _run.alien_ride.phase == "approach" and _events.count("alien") == 1,
		"Le bonus au sol appelle un deuxième exemplaire de la soucoupe.")
	for _frame in 240:
		if _run.alien_ride.get("phase", "") not in ["approach", "lift"]:
			break
		_run.step(FRAME, -1.0, true, -1.0)
	_check(_run.alien_ride.phase == "carry" and _run.alien_ride.beam == 0.0 and _run.alien_ride.z == 0.0
		and _run.jump_height > 6.0 and _run.speed == 0.0 and _run.target_speed == Run.INITIAL_TARGET_SPEED,
		"Le puits soulève le bus, s’éteint et verrouille les commandes pendant le transport.")
	var carried_at := Road.progress_at(_run.road_z) * Road.LAP_METRES
	var distance_at_launch := _run.distance
	_drive(0.2)
	var travelled := Road.progress_at(_run.road_z) * Road.LAP_METRES - carried_at
	var acceleration := Run.AlienRide.ACCELERATION
	_check(is_equal_approx(_run.speed, acceleration * 0.2 * 3.6)
		and absf(travelled - 0.5 * acceleration * 0.2 * 0.2) < 0.001,
		"La soucoupe part à l’arrêt et accélère progressivement sur la ligne centrale du parcours.")
	var max_speed := Run.AlienRide.MAX_SPEED_KMH
	var peak := _run.speed
	var peak_frames := 0
	var greatest_deceleration := 0.0
	var greatest_acceleration := 0.0
	for _frame in 1200:
		if _run.alien_ride.get("phase", "") != "carry":
			break
		var previous_speed := _run.speed
		_run.step(FRAME, 0.0, false)
		peak = maxf(peak, _run.speed)
		if is_equal_approx(_run.speed, max_speed):
			peak_frames += 1
		var change := (_run.speed - previous_speed) / (3.6 * FRAME)
		greatest_acceleration = maxf(greatest_acceleration, change)
		greatest_deceleration = maxf(greatest_deceleration, -change)
	_check(greatest_acceleration <= acceleration + 0.01 and greatest_deceleration <= Run.AlienRide.BRAKING + 0.01
		and greatest_deceleration > 0.0, "La vitesse monte et descend dans les limites d’accélération et de freinage.")
	if reaches_max_speed:
		_check(is_equal_approx(peak, 400.0) and peak_frames * FRAME < 2.0,
			"Le vol long atteint 400 km/h brièvement avant de freiner.")
	else:
		_check(peak > 0.0 and peak < max_speed and peak_frames == 0,
			"La vitesse de pointe diminue quand la prochaine borne est plus proche.")
	_check(_run.road_z == marker and _run.speed == 0.0 and _run.lap == destination and _run.distance == distance_at_launch
		and _run.alien_ride.phase == "drop" and _run.boss == null,
		"La soucoupe s’arrête exactement au prochain tour et suspend l’arrivée d’un boss le temps de l’atterrissage.")
	_drive(0.4)
	_check(_run.alien_ride.beam > 0.9 and _run.jump_height < 6.0 and _run.jump_height > 0.0,
		"Le second puits redépose le bus en douceur.")
	for _frame in 180:
		if not _run.alien_transport_active():
			break
		_run.step(FRAME, 0.0, false)
	_check(_run.alien_ride.phase == "depart" and _run.jump_height == 0.0 and _events.count("alien_bonus_drop") == 1,
		"La fin de la descente rend les commandes au joueur.")
	_drive(2.0)
	_check(_run.alien_ride.is_empty() and _run.road_z > marker and _run.health == Run.MAX_HEALTH,
		"La soucoupe s’en va et la course reprend sans choc à la borne.")
	if destination == BOSS_LAP:
		_check(_run.boss != null and _run.boss.id == "alien" and _run.biome == "mesa",
			"Le combat prévu à cette borne commence après le retour du bus.")


func _test_overlapping_boss_schedule() -> void:
	_reset(3)
	_run.road_z = Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.10
	_drive(FRAME)
	_drive(_run.boss.entrance_seconds + FRAME)
	_run.continue_boss_dialogue()
	_run.road_z = Road.z_for_lap(BOSS_LAP) - 0.10
	_run.speed = 70.0
	_drive(FRAME)
	_check(_run.lap == BOSS_LAP and _run.biome == "city", "Un taxi encore actif garde sa ville au tour réservé à l’Alien.")
	_run.boss.active = false
	_run._begin_boss_outro()
	_drive(_run.boss.outro_seconds + FRAME)
	_check(_run.boss == null and _run.biome_for_lap(BOSS_LAP + 1) == "mesa", "La première borne libre annonce le mesa.")
	_run.road_z = Road.z_for_lap(BOSS_LAP + 1) - 0.10
	_run.speed = 70.0
	_drive(FRAME)
	_check(_run.boss != null and _run.boss.id == "alien" and _run.biome == "mesa",
		"L’Alien attend la première borne libre lorsque le taxi s’éternise.")
