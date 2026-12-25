extends SceneTree

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const AlienView := preload("res://view/alien_view.gd")
const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const BOSS_LAP := Run.ALIEN_BOSS_LAP
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array[String] = []
var _failed := false


func _initialize() -> void:
	await process_frame
	_test_saucer()
	_run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	_test_boss_road_objects()
	_test_combat()
	_test_beams()
	_test_wave_sequences()
	_test_ride(4, 200.0, false)
	_test_ride(BOSS_LAP, 960.0, true)
	_test_overlapping_boss_schedule()
	if not _failed:
		print("Alien vérifié : pilote, verrière, feux, objets anticipés, vagues simples et doubles, dix impacts, fuite et transport jusqu’à la borne.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _test_saucer() -> void:
	var view := AlienView.new()
	root.add_child(view)
	var boss := view._boss_ship
	var bonus := view._bonus_ship
	_test_cockpit(bonus)
	_test_beacons(boss, bonus)
	_test_flight(view)
	_test_shared_ride(view)
	view.free()


func _test_cockpit(bonus: AlienView.Saucer) -> void:
	var pilot := bonus.get_node("Pilot") as Node3D
	var rig := pilot.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var body := pilot.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var canopy := bonus.get_node("Vehicle/Soucoupe_Mesa/Verriere/Canopy") as MeshInstance3D
	# Deux coques ellipsoïdales séparées de 44 mm sur les trois axes.
	var box := canopy.global_transform * canopy.get_aabb()
	var radii := box.size * Vector3(0.5, 1.0, 0.5) - Vector3.ONE * 0.044
	var center := box.get_center()
	center.y = box.position.y
	var reach := 0.0
	for frame in 24:
		bonus.sample(bonus._pilot_idle_length * frame / 24.0, false, 0.0)
		var points := SkeletonCheck.vertices_at_pose(body, rig, rig.global_transform)
		for point in points:
			if point.y > center.y:
				reach = maxf(reach, ((point - center) / radii).length())
	_check(reach > 0.85 and reach < 0.99, "Le pilote reste visible et sous la vitre sur toute la boucle assise.")


func _test_beacons(boss: AlienView.Saucer, bonus: AlienView.Saucer) -> void:
	for i in 3:
		_check(boss.outlet(i).is_equal_approx(Vector3((i - 1) * 4.7, -Alien.HULL_UNDERSIDE, 0.0)),
			"Les trois iris du GLB suivent les départs de rayons du combat.")
	var boss_rig := boss.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	boss.sample(0.0, false, 0.0)
	var idle := SkeletonCheck.poses(boss_rig)
	var cabin_energy := boss._cockpit_light.light_energy
	var blue := boss._ground_lights[0]
	var yellow := boss._ground_lights[1]
	_check(blue.light_energy > yellow.light_energy, "Le premier signal éclaire le sol en bleu.")
	boss.sample(0.5 * boss.BEACON_PERIOD, false, 0.0, 0.0, Vector3(1, 0, 1), 1.0)
	_check(blue.light_energy < yellow.light_energy and idle != SkeletonCheck.poses(boss_rig),
		"Le signal passe au jaune et le pilote se penche pour viser.")
	_check(boss._lamp_paint.get_shader_parameter("charge") == 1.0
		and boss._cockpit_light.light_energy > cabin_energy and bonus._cockpit_light.light_energy == cabin_energy,
		"Le signal de tir se reflète dans la cabine du Delta et sur son triangle.")
	_check(boss._irises[0].get_shader_parameter("charge") == 1.0
		and boss._irises[1].get_shader_parameter("charge") == 0.0
		and bonus._irises[0].get_shader_parameter("charge") == 0.0,
		"Une salve n’allume que ses émetteurs et laisse le bonus intact.")
	boss.sample(2.0, true, 0.0, 0.0, Vector3.ZERO, 1.0)
	_check(idle == SkeletonCheck.poses(boss_rig) and blue.light_energy == yellow.light_energy
		and boss._fins[0].rotation.is_zero_approx() and boss._emitters[1].rotation.is_zero_approx(),
		"Les animations réduites stabilisent pilote, feux, dérives et iris.")


func _test_flight(view: AlienView) -> void:
	_begin_intro()
	_start_combat()
	var alien := _run.boss as Alien
	alien.health = 2
	if not _wait_for_phase(alien, Alien.CombatPhase.RETREATING, 0.0, true) \
			or not _wait_for_phase(alien, Alien.CombatPhase.ATTACKING, 0.0, true):
		return
	_drive(0.35, 0.0, true)
	var camera := Camera3D.new()
	root.add_child(camera)
	var ship := view._boss_ship
	view.render_run(_run, camera, false, Vector2.ZERO)
	var attack_pose := ship.transform
	_check(attack_pose.basis.z.y > 0.0 and alien.beams.size() >= 2, "Le Delta relève le nez pour tirer.")
	for i in alien.beams.size():
		var beam := view._attack[i]
		var span: Vector3 = beam._column_paint.get_shader_parameter("span")
		var index := AlienView._outlet_index(alien.beams, i, alien.lane)
		_check(beam.visible and (beam._column.position + span).is_equal_approx(attack_pose * ship.outlet(index)),
			"Les rayons suivent les iris du Delta incliné.")
	view.reduced_motion = true
	view.render_run(_run, camera, false, Vector2.ZERO)
	var level := AlienView._road_pose(_run.road_z, alien.lane, _run.boss_relative_z(alien.z), alien.height, camera)
	_check(ship.transform.is_equal_approx(level), "Les animations réduites désactivent le tangage et le roulis.")
	view.reduced_motion = false
	camera.free()


func _test_shared_ride(view: AlienView) -> void:
	var boss := view._boss_ship
	var bonus := view._bonus_ship
	var coop := CoopRun.new()
	coop.start(17)
	var driver := coop.camera_run()
	driver.store_spell("alien")
	driver.release_spell()
	var camera := Camera3D.new()
	root.add_child(camera)
	for frame in 70:
		coop.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	view.render_run(driver, camera, false, Vector2(3.0, 3.0))
	_check(bonus.visible and not boss.visible and view._tractor.visible and view._partner_tractor.visible,
		"Les deux faisceaux de transport s’allument ensemble.")
	for i in 2:
		var beam := view._tractor if i == 0 else view._partner_tractor
		var span: Vector3 = beam._column_paint.get_shader_parameter("span")
		_check((beam._column.position + span).is_equal_approx(bonus.transform * bonus.outlet(2 * i)),
			"Les rayons des deux bus partent des iris latéraux.")
	camera.free()


func _reset(seed_value: int) -> void:
	_run.start(seed_value)
	_run.objects.clear()
	_run.spawns._next_road_item_z = INF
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


func _collect_spawned_objects(seen: Dictionary) -> Array[String]:
	var kinds: Array[String] = []
	for object in _run.objects:
		if object.type not in ["ramp", "spring"] or seen.has(object.id):
			continue
		_check(object.z > 12.0 and object.z <= Alien.ITEM_LOOKAHEAD + Alien.SPRING_RAMP_CLEARANCE + 0.01,
			"Chaque nouvel objet est placé en amont de la route.")
		seen[object.id] = {"z": _run.road_z + object.z, "lane": object.lane, "type": object.type}
		if object.type not in kinds:
			kinds.append(object.type)
	return kinds


func _initial_boss_objects(seed_value: int) -> Array:
	_begin_intro(seed_value)
	_drive(Alien.ENTRANCE_SECONDS * 0.5)
	var seen := {}
	_collect_spawned_objects(seen)
	return seen.values()


func _test_boss_road_objects() -> void:
	var initial_road := _initial_boss_objects(41)
	_check(initial_road.any(func(object: Dictionary): return object.type == "spring")
		and initial_road.any(func(object: Dictionary): return object.type == "ramp"),
		"Des ressorts et des tremplins sont présents en amont dès l’entrée.")
	_check(initial_road == _initial_boss_objects(41) and initial_road != _initial_boss_objects(42),
		"Les positions des objets sont reproductibles pour une graine et varient d’une course à l’autre.")
	_begin_intro()
	var seen := {}
	for _frame in ceili(Alien.ENTRANCE_SECONDS / FRAME) + 1:
		_collect_spawned_objects(seen)
		_drive(FRAME)
	_run.continue_boss_dialogue()
	var boss := _run.boss as Alien
	var available_by_phase := {}
	var spawned_by_phase := {}
	for _frame in 9600:
		available_by_phase[boss.combat_phase] = _run.objects.any(func(object: Dictionary): return object.type == "ramp" and object.z > 0.0) \
			and _run.objects.any(func(object: Dictionary): return object.type == "spring" and object.z > 0.0) \
			and available_by_phase.get(boss.combat_phase, true)
		var kinds: Dictionary = spawned_by_phase.get_or_add(boss.combat_phase, {})
		for kind in _collect_spawned_objects(seen):
			kinds[kind] = true
		_run.spring_ready = false
		_drive(FRAME, 0.0, true)
	for combat_phase in Alien.CombatPhase.values():
		_check(available_by_phase.get(combat_phase, false) and spawned_by_phase.get(combat_phase, {}).size() == 2,
			"Les deux objets sont disponibles et renouvelés pendant la phase %s." % Alien.CombatPhase.find_key(combat_phase))
	var ramps := seen.values().filter(func(object: Dictionary): return object.type == "ramp")
	var springs := seen.values().filter(func(object: Dictionary): return object.type == "spring")
	var ramp_lanes := {}
	var spring_lanes := {}
	var ramp_spacing := true
	var spring_spacing := true
	var separated := true
	for i in ramps.size():
		ramp_lanes[ramps[i].lane] = true
		if i > 0:
			var gap: float = ramps[i].z - ramps[i - 1].z
			ramp_spacing = ramp_spacing and gap >= Alien.RAMP_GAP.x - 0.01 and gap <= Alien.RAMP_GAP.y + 0.01
	for i in springs.size():
		spring_lanes[springs[i].lane] = true
		if i > 0:
			var gap: float = springs[i].z - springs[i - 1].z
			spring_spacing = spring_spacing and gap >= Alien.SPRING_GAP.x - 0.01 \
				and gap <= Alien.SPRING_GAP.y + 2.0 * Alien.SPRING_RAMP_CLEARANCE + 0.01
		for ramp in ramps:
			separated = separated and absf(springs[i].z - ramp.z) >= Alien.SPRING_RAMP_CLEARANCE - 0.01
	_check(ramps.size() > 30 and ramp_lanes.size() >= 3 and ramp_spacing,
		"Les tremplins sont réguliers et leurs voies varient.")
	_check(springs.size() > 15 and spring_lanes.size() >= 3 and spring_spacing and separated,
		"Les ressorts ont leurs propres positions et gardent un écart avec chaque tremplin.")


func _wait_for_phase(boss: Alien, expected: Alien.CombatPhase, lane := 0.0, clear_traffic := false) -> bool:
	for _frame in 600:
		if boss.combat_phase == expected:
			return true
		if clear_traffic:
			_run.spring_ready = false
		_drive(FRAME, lane, clear_traffic)
	_check(false, "La soucoupe atteint la phase %s." % Alien.CombatPhase.find_key(expected))
	return false


func _jump_toward_boss(boss: Alien, powered: bool) -> void:
	_run.objects.clear()
	var lane := boss.lane
	while _run.jump_height > 0.0:
		_drive(FRAME, lane, true)
	_run.spring_ready = powered
	_run.speed = Run.INITIAL_TARGET_SPEED
	_run.spawns.add_object(lane, 0.35, "ramp")
	var previous_health := boss.health
	for _frame in 120:
		if boss.health < previous_health:
			break
		_drive(FRAME, lane, true)


func _test_combat() -> void:
	_begin_intro()
	_check(_run.lap == BOSS_LAP and _run.biome == "mesa" and _run.phase == "boss_intro"
		and _run.boss.health == 10 and _run.boss.max_health == 10,
		"L’Alien entre à la borne du trentième tour avec dix points de vie.")
	var sky_height: float = _run.boss.height
	_drive(Alien.ENTRANCE_SECONDS * 0.5)
	_check(_run.boss.height < sky_height and _run.boss.height > Alien.FLIGHT_HEIGHT,
		"La soucoupe descend progressivement avant de stabiliser son vol.")
	_start_combat()
	_check(_run.phase == "driving" and _events.count("alien_boss_started") == 1 and _run.biome_for_lap(BOSS_LAP + 8) == "mesa",
		"La confirmation lance le combat dans un mesa continu.")
	var boss := _run.boss as Alien
	_jump_toward_boss(boss, true)
	_check(_events.count("spring_jump") == 1 and boss.health == 9
		and not _run.spring_ready, "Le premier saut renforcé consomme sa charge et retire un point de vie.")
	_check(boss._touches_coach(_run), "Le toit touche le dessous de la soucoupe pendant l’ascension")
	_run.spring_ready = true
	_run.jumps.take_off("double_jump_again")
	_drive(1.0, boss.lane, true)
	_check(_run.jump_height > boss.height + Alien.HULL_UNDERSIDE and not boss._touches_coach(_run)
		and boss.health == 9,
		"Au sommet d’un double saut renforcé, le bus survole la zone de collision")
	if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, 0.0, true) \
			or not _wait_for_phase(boss, Alien.CombatPhase.CLOSE, 0.0, true):
		return
	var ordinary_jumps := _events.count("jump")
	_jump_toward_boss(boss, false)
	_check(_events.count("jump") == ordinary_jumps + 1 and boss.health == 9,
		"Un tremplin ordinaire ne touche pas la soucoupe.")
	for strike in range(2, 11):
		if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, 0.0, true) \
				or not _wait_for_phase(boss, Alien.CombatPhase.CLOSE, 0.0, true):
			return
		_jump_toward_boss(boss, true)
		_check(boss.health == 10 - strike and not _run.spring_ready,
			"Un saut renforcé pendant la phase proche retire un point de vie (%d)." % strike)
	_check(_run.lap == BOSS_LAP and _run.road_lap() > BOSS_LAP
		and _run.biome == "mesa" and _run.biome_for_lap(_run.road_lap() + 1) == "mesa",
		"Les bornes physiques prolongent le mesa pendant que le tour reste figé.")
	_check(_run.phase == "boss_outro" and _events.count("alien_boss_hit") == 10 and _events.count("boss_defeated") == 1,
		"Le dixième choc déclenche la fuite de la soucoupe.")
	var launch_height := boss.height
	_drive(1.0 - _run._phase_time)
	var first_lift := boss.height - launch_height
	_drive(2.0 - _run._phase_time)
	_check(first_lift > 0.0 and first_lift < 3.0 and boss.height - launch_height > 3.0 * first_lift,
		"La montée part doucement et accélère d’une seconde à la suivante.")
	_drive(Alien.ESCAPE_AT - 2.0 * FRAME - _run._phase_time)
	_check(boss.roll < 0.0 and boss.height > launch_height + 22.0 and not _events.has("alien_boss_escape"),
		"La soucoupe monte pendant quatre secondes avant le départ rapide.")
	_drive(Alien.ESCAPE_AT + FRAME - _run._phase_time)
	_check(_events.count("alien_boss_escape") == 1 and boss.pitch > 0.0,
		"Le signal de départ accompagne le cabrage de la soucoupe.")
	_drive(Alien.ESCAPE_AT + 0.4 - _run._phase_time)
	_check(boss.outro_position.z - boss.escape_start.z > 100.0 and boss.height > boss.escape_start.y + 45.0,
		"La seconde du départ rapide emporte la soucoupe vers le haut et loin devant le bus.")
	_drive(Alien.ESCAPE_END + FRAME - _run._phase_time)
	var distant_position := boss.outro_position
	_check(distant_position.z > boss.escape_start.z + 2000.0 and distant_position.y > 1000.0,
		"La soucoupe atteint le ciel lointain en une seconde.")
	_drive(Alien.OUTRO_SECONDS - 2.0 * FRAME - _run._phase_time)
	_check(_run.phase == "boss_outro" and boss.outro_position == distant_position and not _events.has("alien_boss_finished"),
		"Le point de fuite reste fixe pendant les quatre secondes de la traînée.")
	_drive(Alien.OUTRO_SECONDS + FRAME - _run._phase_time)
	_check(_run.boss == null and _run.phase == "driving" and _events.count("alien_boss_escape") == 1
		and _events.count("alien_boss_finished") == 1,
		"La course reprend à la fin de la fuite.")


func _test_beams() -> void:
	for health in [10, 6]:
		for seed_value in 3:
			_check(_test_volley(health, seed_value) == 1, "Au-dessus de 5 PV, une attaque matérialise un seul véhicule.")
	for health in [5, 1]:
		var sizes := {}
		for seed_value in 12:
			var count := _test_volley(health, seed_value)
			_check(count in [2, 3], "À 5 PV ou moins, une attaque matérialise deux ou trois véhicules.")
			sizes[count] = true
		_check(sizes.size() == 2 and sizes.has(2) and sizes.has(3),
			"Les salves de la seconde moitié varient selon la graine.")


func _test_volley(health: int, seed_value: int) -> int:
	_begin_intro(seed_value)
	_start_combat()
	var boss := _run.boss as Alien
	# Isoler les collisions au sol. Un ressort peut maintenant survoler toute la salve.
	_run.objects.clear()
	boss._next_ramp_z = INF
	boss._next_spring_z = INF
	if not _wait_for_phase(boss, Alien.CombatPhase.RETREATING, 0.25):
		return 0
	boss.health = health
	if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, 0.25):
		return 0
	var beams := boss.beams
	if beams.is_empty():
		return 0
	_check(absf(beams[0].lane - 0.25) < 0.01 and boss.z >= Alien.ATTACK_DISTANCE - 2.0
		and _run.traffic.is_empty(), "La soucoupe s’éloigne avant de cibler la voie du bus.")
	var count := beams.size()
	var aim: float = beams[0].lane
	_run.objects.clear()
	_drive(Alien.BEAM_TELEPORT_AT + FRAME, aim)
	_check(_run.traffic.size() == count and _run.traffic.all(func(vehicle: Dictionary): return vehicle.z > 50.0),
		"Chaque faisceau matérialise un véhicule à plus de 50 mètres du bus.")
	_drive(1.0, aim)
	_check(_run.health == Run.MAX_HEALTH, "Le joueur a le temps de quitter la voie ciblée.")
	_drive(3.0, aim)
	_check(_run.health < Run.MAX_HEALTH, "Rouler dans la cible cause un véritable choc de circulation.")
	if _wait_for_phase(boss, Alien.CombatPhase.CLOSE, aim, true):
		_check(absf(boss.z - Alien.FLIGHT_DISTANCE) < 1.0, "Après l’attaque, la soucoupe revient à portée du saut.")
	return count


func _test_wave_sequences() -> void:
	var double_waves := 0
	for seed_value in 24:
		var counts := _attack_wave_counts(seed_value)
		_check(counts.size() in [1, 2], "Une attaque de l’OVNI comporte une ou deux vagues.")
		if counts.size() == 2:
			double_waves += 1
			_check(counts == _attack_wave_counts(seed_value), "Les vagues sont reproductibles pour une même graine.")
	_check(double_waves > 0 and double_waves < 24, "Le nombre de vagues varie selon la graine.")


func _attack_wave_counts(seed_value: int) -> Array[int]:
	const TEST_LANE := 0.25
	var counts: Array[int] = []
	var spawn_times: Array[float] = []
	_begin_intro(seed_value)
	_start_combat()
	var boss := _run.boss as Alien
	_run.target_speed = Run.MAX_TARGET_SPEED
	if not _wait_for_phase(boss, Alien.CombatPhase.RETREATING, TEST_LANE):
		return counts
	boss.health = 5
	if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, TEST_LANE):
		return counts
	while boss.combat_phase == Alien.CombatPhase.ATTACKING and counts.size() < 3:
		var count := boss.beams.size()
		var warning := boss.attack_warning
		if counts.is_empty():
			_check(is_equal_approx(warning, Alien.BEAM_TELEPORT_AT), "La première vague garde son avertissement complet.")
		counts.append(count)
		_check(count in [2, 3] and warning > 0.0 and _run.traffic.is_empty(),
			"Chaque vague annonce au plus trois véhicules avant leur téléportation.")
		_drive(warning - 2.0 * FRAME, TEST_LANE)
		_check(_run.traffic.is_empty(), "Aucun véhicule n’apparaît avant la fin de l’avertissement.")
		for _frame in 4:
			_drive(FRAME, TEST_LANE)
			if not _run.traffic.is_empty():
				spawn_times.append(_run.time)
				break
		_check(_run.traffic.size() == count and _run.traffic.all(func(vehicle: Dictionary): return vehicle.z > 45.0),
			"Chaque vague matérialise ses véhicules en amont du bus.")
		for _frame in ceili(Alien.BEAM_SECONDS / FRAME):
			if boss.combat_phase != Alien.CombatPhase.ATTACKING:
				break
			_drive(FRAME, TEST_LANE)
		_check(_run.traffic.size() == count and boss.beams.is_empty() and boss.attack_warning == 0.0,
			"Les rayons disparaissent sans matérialiser de véhicules supplémentaires.")
		if boss.combat_phase != Alien.CombatPhase.RETREATING:
			break
		_run.traffic.clear()
		if not _wait_for_phase(boss, Alien.CombatPhase.ATTACKING, TEST_LANE):
			break
	if counts.size() == 2 and spawn_times.size() == 2:
		var interval := spawn_times[1] - spawn_times[0]
		_check(absf(interval - 1.0) <= FRAME + 0.000001,
			"Il s’écoule une seconde entre les apparitions des deux vagues (mesuré %.3f s)." % interval)
	_check(boss.combat_phase == Alien.CombatPhase.RETURNING and _events.count("alien_boss_beam") == counts.size(),
		"L’OVNI repart vers le bus après sa dernière vague.")
	return counts


func _test_ride(destination: int, starting_distance: float, reaches_max_speed: bool) -> void:
	_reset(11)
	var marker := Road.z_for_lap(destination)
	_run.road_z = marker - starting_distance
	_drive(FRAME, 1.0)
	_run.spawns.add_object(1.0, 0.35, "alien")
	_drive(FRAME, 1.0)
	_check(_run.spell_queue == ["alien"] and not _run.alien_transport_active(),
		"Le bonus de soucoupe attend dans la file après le ramassage.")
	_check(_run.release_spell(), "La commande de pouvoir appelle la soucoupe.")
	_check(_run.alien_transport_active() and _run.alien_ride.phase == "approach" and _events.count("alien") == 1,
		"La commande appelle un deuxième exemplaire de la soucoupe.")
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
	_run.road_z = Road.z_for_lap(Run.SNOWPLOW_BOSS_LAP) - 0.10
	_drive(FRAME)
	_drive(_run.boss.entrance_seconds + FRAME)
	_run.continue_boss_dialogue()
	_run.road_z = Road.z_for_lap(BOSS_LAP) - 0.10
	_run.speed = 70.0
	_drive(FRAME)
	var held_markers := BOSS_LAP - Run.SNOWPLOW_BOSS_LAP
	_check(_run.lap == Run.SNOWPLOW_BOSS_LAP and _run.biome == "snow",
		"Le chasse-neige garde son tour même après dix bornes physiques.")
	_run.boss.active = false
	_run.encounters.begin_outro()
	_drive(_run.boss.outro_seconds + FRAME)
	_run.road_z = Road.z_for_lap(BOSS_LAP + 1) - 0.10
	_run.speed = 70.0
	_drive(FRAME)
	_check(_run.boss == null and _run.lap == Run.SNOWPLOW_BOSS_LAP + 1
		and _run.biome_for_lap(BOSS_LAP + held_markers) == "mesa",
		"Après la victoire, le cycle reprend et le mesa reste prévu au tour de l’Alien.")
	_run.road_z = Road.z_for_lap(BOSS_LAP + held_markers) - 0.10
	_drive(FRAME)
	_check(_run.boss != null and _run.boss.id == "alien" and _run.biome == "mesa",
		"L’Alien apparaît à son tour après les neuf niveaux de conduite.")
