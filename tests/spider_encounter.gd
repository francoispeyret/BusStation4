extends SceneTree

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const View := preload("res://view/spider_view.gd")
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array[String] = []
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	_run.event_happened.connect(func(kind: String, _points: int): _events.append(kind))
	_test_entrance()
	_test_sweep()
	_test_stationary_scorches()
	_test_charge_damage()
	_test_stomps()
	_test_model()
	_test_flank()
	_test_combat(41, 70.0)
	_test_combat(72, 90.0)
	_test_puddles()
	_test_deferred_bosses()
	if not _failed:
		print("Araignée vérifiée : arrivée dans le désert, balayages et esquives, dix impacts, trois charges et reprise de la route.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _reset(seed_value: int) -> void:
	_run.start(seed_value)
	_run.objects.clear()
	_run.spawns._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_events.clear()


func _drive(seconds: float, lane := 0.0) -> void:
	for _frame in ceili(seconds / FRAME):
		_run.lane_x = lane
		_run.world_heading = atan(Road.road_slope(_run.road_z))
		_run.step(FRAME, 0.0, false)


func _cross_marker(lap: int) -> void:
	_run.road_z = Road.z_for_lap(lap) - 0.10
	_run.speed = 70.0
	_drive(FRAME)


func _begin_intro(seed_value: int) -> Spider:
	_reset(seed_value)
	_cross_marker(Run.SPIDER_BOSS_LAP)
	return _run.boss as Spider


func _begin_combat(seed_value: int) -> Spider:
	var boss := _begin_intro(seed_value)
	_drive(Spider.ENTRANCE_SECONDS + FRAME)
	_run.continue_boss_dialogue()
	return boss


func _test_entrance() -> void:
	var boss := _begin_intro(41)
	_check(boss != null and _run.lap == 60 and _run.phase == "boss_intro" and _run.biome == "desert"
		and boss.health == 10 and _events.count("spider_boss_started") == 1,
		"L’Araignée entre dans le désert avec dix points de vie.")
	if boss == null:
		return
	var initial_z := _run.road_z + boss.z
	_drive(Spider.ENTRANCE_MOVE_AT - 0.20)
	_check(is_equal_approx(initial_z, _run.road_z + boss.z) and boss.walk_distance == 0.0,
		"L’Araignée reste immobile dans la fumée au début de son entrée.")
	_drive(0.85)
	var walking_z := boss.z
	_drive(0.35)
	_check(absf(boss.z - walking_z) < 0.02 and boss.walk_distance > 2.0,
		"Une fois en marche, l’Araignée conserve son avance sur le bus.")
	var kinds := {}
	for object in _run.objects:
		kinds[object.type] = true
	_check(kinds.size() == 4 and kinds.has("boost") and kinds.has("ramp")
		and kinds.has(Run.OIL_SPILL) and kinds.has("shield"),
		"Le parcours du boss contient les quatre objets, même si le taxi n’a pas été affronté.")
	var boosts := _run.objects.filter(func(object: Dictionary): return object.type == "boost")
	_check(not boosts.is_empty() and boosts.all(func(object: Dictionary): return absf(object.lane) == Spider.BOOST_LANE)
		and Spider.BOOST_LANE * Road.LANE_WIDTH > Road.ROAD_HALF_WIDTH,
		"Les turbos guident vers les flancs depuis les accotements.")
	_drive(Spider.ENTRANCE_SECONDS)
	var paused_at := _run.time
	_drive(0.5)
	_check(_run.phase == "boss_dialogue" and _run.time == paused_at,
		"Le dialogue suspend le parcours jusqu’à la confirmation.")
	_run.continue_boss_dialogue()
	_check(_run.phase == "driving" and _run.biome_for_lap(Run.SPIDER_BOSS_LAP + 1) == "desert",
		"Le désert se prolonge pendant le combat.")


func _test_sweep() -> void:
	var boss := _begin_combat(21)
	_run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	boss._next_stomp_at = INF
	_run.target_speed = 0.0
	_drive(1.7)
	var aim_lane := boss.beam_lane
	var warning_started_at := boss._next_sweep_at - Spider.SWEEP_WARNING_SECONDS
	_run.shield_active = true
	_drive(boss._next_sweep_at - _run.time - 2.0 * FRAME, aim_lane)
	_check(boss.sweep_warning > 0.0 and not boss.sweeping and boss.beam_lane == aim_lane
		and _events.count("spider_sweep_started") == 0 and _run.shield_active and boss.scorches.is_empty(),
		"Le pré-laser verrouille la cible sans toucher le bus ni brûler le sol.")
	_drive(3.0 * FRAME, aim_lane)
	var started_at := boss._sweep_started_at
	_check(boss.sweeping and boss.sweep_warning == 0.0 and _events.count("spider_sweep_started") == 1
		and started_at - warning_started_at >= Spider.SWEEP_WARNING_SECONDS - 0.0001
		and started_at - warning_started_at < Spider.SWEEP_WARNING_SECONDS + FRAME + 0.0001
		and boss._sweep_duration >= 1.0 and boss._sweep_duration <= 3.0,
		"Le laser s’allume après 0,6 seconde de visée pour une à trois secondes.")
	_check(not _run.shield_active and _events.count("shield_used") == 1
		and _run.health == Run.MAX_HEALTH, "Le bouclier intercepte un balayage entier.")
	_drive(boss._sweep_duration - (_run.time - started_at) + FRAME, boss.beam_lane)
	_check(not boss.sweeping and boss.scorches.size() >= 5
		and boss.scorches.front().kind == "sweep", "Le balayage laisse une traînée de marques au sol.")
	var first_ended_at := started_at + boss._sweep_duration
	_drive(first_ended_at + Spider.SWEEP_REST - _run.time - FRAME)
	_check(boss.sweep_warning > 0.0 and not boss.sweeping, "Le pré-laser annonce le prochain balayage pendant la pause.")
	_drive(3.0 * FRAME)
	_check(boss.sweeping and boss._sweep_started_at - first_ended_at >= Spider.SWEEP_REST
		and boss._sweep_started_at - first_ended_at < Spider.SWEEP_REST + 2.0 * FRAME,
		"Le laser reprend après les six secondes de pause.")
	boss.stop_attacks()
	_run.speed = 100.0
	_run.jumps.take_off()
	# Le bus rejoint le point du laser à la hauteur maximale de son saut.
	_drive(0.51)
	boss._begin_sweep_warning(_run)
	boss._begin_sweep(_run)
	var hits := _events.count("spider_laser_hit")
	var health := _run.health
	_check(_run.jump_height > Spider.BEAM_HEIGHT + Spider.BEAM_RADIUS and boss.sweeping,
		"Le tremplin fait passer le bus au-dessus du rayon.")
	_drive(3.0 * FRAME, boss.beam_lane)
	_check(_events.count("spider_laser_hit") == hits, "Le rayon ne touche pas le bus en hauteur.")
	_run.jumps.reset()
	_drive(4.0 * FRAME, boss.beam_lane)
	_check(_events.count("spider_laser_hit") == hits + 1 and _run.health == health - 0.25,
		"Au sol, le même rayon retire exactement un quart de cœur.")


func _test_stationary_scorches() -> void:
	var boss := _begin_combat(41)
	for i in Spider.SCORCH_CAPACITY * 3:
		boss.beam_lane = 1.0 if i % 2 else -1.0
		boss._burn_road(_run)
	boss._add_explosion(0.0, _run.road_z, _run.time, "outro")
	_check(boss.scorches.size() == Spider.SCORCH_CAPACITY and boss.scorches.back().kind == "outro"
		and boss.scorches.front().id == boss.scorches.back().id - Spider.SCORCH_CAPACITY + 1,
		"Les balayages à l’arrêt ne gardent que les traces les plus récentes, cratère final compris.")


func _test_charge_damage() -> void:
	var boss := _begin_combat(21)
	_run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	_run.target_speed = 0.0
	boss._begin_sweep_warning(_run)
	boss._queued_charges = 1
	_drive(FRAME)
	var aim_lane := boss.target_lane
	_drive(Spider.CHARGE_SECONDS - 3.0 * FRAME, aim_lane)
	_check(_run.health == Run.MAX_HEALTH and boss.target_lane == aim_lane
		and boss.attack_warning > 0.0 and boss.charge_progress > 0.9 and boss.sweep_warning == 0.0,
		"Les projecteurs maintiennent la cible durant la charge sans infliger de dégâts.")
	_drive(4.0 * FRAME, aim_lane)
	_check(_run.health == Run.MAX_HEALTH - 0.5 and _events.count("spider_blast_hit") == 1
		and boss.attack_target_lanes.is_empty(), "La décharge retire exactement un demi-cœur dans la zone ciblée.")


func _test_stomps() -> void:
	var boss := _begin_combat(41)
	boss._next_sweep_at = INF
	boss._next_supply_z = INF
	_run.objects.clear()
	_drive(boss._next_stomp_at - _run.time + FRAME)
	_check(is_finite(boss.stomp_started_at) and not is_finite(boss.stomp_impact_z) and _run.objects.is_empty(),
		"L’Araignée lève une patte avant de creuser le premier nid-de-poule.")
	_drive(Spider.STOMP_WINDUP + FRAME)
	_check(_run.objects.size() == 1 and _events.count("spider_stomp") == 1,
		"La patte crée un seul nid-de-poule à l’impact.")
	if _run.objects.size() != 1:
		return
	var hole: Dictionary = _run.objects.front()
	var first_side := signf(hole.lane)
	var edge := absf(hole.lane) * Road.LANE_WIDTH
	_check(hole.type == "pothole" and hole.shoulder and edge > _run.road_half_width
		and edge < _run.drivable_half_width and absf(_run.road_z + hole.z - boss.stomp_impact_z) < 0.001,
		"Le nid-de-poule occupe le point d’impact sur l’accotement.")
	var first_impact := boss.stomp_impact_z
	_drive(0.5)
	_check(absf(_run.road_z + hole.z - first_impact) < 0.001, "Le nid-de-poule reste fixé au sol.")
	_drive(3.0, hole.lane)
	_check(_events.count("pothole") == 1 and _run.health == Run.MAX_HEALTH - 0.25,
		"Un bus qui poursuit sa route sur l’accotement heurte le nid-de-poule.")
	var saw_other_side := false
	var previous_stomp := boss.stomp_started_at
	for _i in range(7):
		_drive(boss._next_stomp_at - _run.time + Spider.STOMP_WINDUP + FRAME)
		var interval := boss.stomp_started_at - previous_stomp
		_check(interval >= Spider.STOMP_INTERVAL.x and interval <= Spider.STOMP_INTERVAL.y + FRAME,
			"Les coups de patte reviennent à des intervalles bornés.")
		previous_stomp = boss.stomp_started_at
		saw_other_side = saw_other_side or signf(boss.stomp_lane) != first_side
	_check(saw_other_side, "Les deux accotements peuvent être frappés.")
	_drive(boss._next_stomp_at - _run.time + FRAME)
	boss.stop_attacks()
	var impacts := _events.count("spider_stomp")
	_drive(Spider.STOMP_INTERVAL.y + Spider.STOMP_WINDUP + FRAME)
	_check(not is_finite(boss.stomp_started_at) and _events.count("spider_stomp") == impacts,
		"L’arrêt des attaques annule le coup de patte en préparation.")


func _test_flank() -> void:
	_check(is_equal_approx(Spider.BOSS_WIDTH, 5.0 * Road.LANE_WIDTH), "L’Araignée fait cinq voies de large.")
	for side in [-1.0, 1.0]:
		var boss := _begin_combat(21)
		boss._next_sweep_at = INF
		_run.objects.clear()
		var angle := atan(Road.road_slope(_run.road_z))
		_run.world_heading = angle + side * Run.MAX_HEADING
		var shoulder_x: float = Road.road_x(_run.road_z) + side * Spider.BOOST_LANE * Road.LANE_WIDTH
		_run.motion.limit_to_roadside(shoulder_x, angle)
		var flank_lane := _run.lane_x
		_check(absf(flank_lane) >= Spider.FLANK_INNER_LANE, "Le flanc reste accessible avec le volant braqué.")
		boss.z = Spider.CONTACT_DISTANCE
		_drive(FRAME, flank_lane)
		_check(boss.health == 10, "Un contact de flanc sans turbo ne blesse pas l’Araignée.")
		boss.z = Spider.CONTACT_DISTANCE
		_run.boost = 4.2
		_drive(0.1)
		_drive(0.1, side * (Spider.FLANK_INNER_LANE - 0.10))
		_check(boss.health == 10, "Le turbo ne blesse pas l’Araignée depuis l’intérieur de son envergure.")
		_drive(0.1, flank_lane)
		_drive(1.0, flank_lane)
		_check(boss.health == 9, "Un turbo touche une seule fois le flanc.")


func _test_combat(seed_value: int, speed: float) -> void:
	var boss := _begin_combat(seed_value)
	_run.target_speed = speed
	var seen_shields := {}
	var starts: Array[float] = []
	var fires: Array[float] = []
	var thresholds: Array[int] = []
	var following_boost := 0.0
	var bound := 120 * 60
	for _frame in bound:
		if not boss.active or _run.health <= 0.0:
			break
		for object in _run.objects:
			if object.type == "shield":
				seen_shields[object.id] = true
		var lane := _safe_lane(boss)
		if boss.attack_warning > 0.0:
			lane = -signf(boss.target_lane)
			_check(boss.attack_target_lanes.size() == 2
				and boss.attack_target_lanes[1] - boss.attack_target_lanes[0] == 1.0,
				"La zone éclairée couvre deux voies contiguës.")
		elif _run.boost > 0.0 and not boss._boost_hits.has(_run.player_index):
			# Revenir sur le bitume pour profiter du turbo, puis viser le flanc à portée de choc.
			lane = following_boost if boss.z <= Spider.CONTACT_DISTANCE + 2.0 else signf(following_boost) * 0.90
		else:
			for object in _run.objects:
				if object.type == "boost" and not object.passed and object.z >= 0.0 and object.z < 20.0:
					following_boost = object.lane
					lane = following_boost
					break
		_drive(FRAME, lane)
		if _events.count("spider_charge_started") > starts.size():
			starts.append(_run.time)
			thresholds.append(boss.health)
		if _events.count("spider_charge_fired") > fires.size():
			fires.append(_run.time)
			_check(boss.explosions.back().kind == "charge", "La décharge explose sur sa zone d’impact.")
	_check(_events.count("boost") == 10 and _events.count("spider_boss_hit") == 10
		and boss.health == 0 and _run.phase == "boss_outro",
		"Dix turbos ramassés et dix chocs de flanc terminent le combat à %.0f km/h de consigne." % speed)
	_check(seen_shields.size() in [1, 2], "Le boss propose un ou deux boucliers de fer sur tout le combat.")
	_check(thresholds == [7, 4, 1] and fires.size() == 3, "Les trois charges surviennent à 7, 4 et 1 PV.")
	_check(_events.count("spider_blast_hit") == 0, "Quitter la zone éclairée évite la décharge.")
	for i in mini(starts.size(), fires.size()):
		_check(absf(fires[i] - starts[i] - Spider.CHARGE_SECONDS) <= FRAME + 0.001,
			"Le canon annonce chaque décharge pendant trois secondes.")
	if _run.phase != "boss_outro":
		return
	_drive(Spider.COLLAPSE_SECONDS + FRAME)
	var crash_z := _run.road_z + boss.z
	_check(boss.collapse_progress == 1.0 and not boss.exploded and boss.outro_glow < 0.02,
		"L’Araignée s’effondre et s’immobilise avant l’explosion.")
	_drive(Spider.EXPLODE_AT - _run._phase_time - 2.0 * FRAME)
	_check(not boss.exploded and boss.outro_glow > 0.95 and is_equal_approx(crash_z, _run.road_z + boss.z),
		"Les yeux s’illuminent pendant les trois secondes de silence.")
	_drive(3.0 * FRAME)
	_check(boss.exploded and _events.count("spider_boss_explosion") == 1
		and boss.scorches.back().kind == "outro" and is_equal_approx(boss.scorches.back().absolute_z, crash_z),
		"L’explosion finale noircit le sol sous l’Araignée.")
	_drive(Spider.OUTRO_SECONDS - _run._phase_time + FRAME)
	_check(_run.phase == "driving" and _run.boss == null and _run.boss_for_scenery() == boss
		and _run._oil_spills_unlocked, "La conduite reprend, la trace reste au sol et l’huile devient disponible.")
	var oil_waves := _count_oil_waves()
	_check(oil_waves > 0 and oil_waves <= 24, "Après la victoire, l’huile apparaît rarement sur la route classique (%d tirages)." % oil_waves)


func _safe_lane(boss: Spider) -> float:
	if boss.sweeping:
		return -signf(boss.beam_lane) * 1.9
	return 0.0


func _count_oil_waves() -> int:
	var total := 0
	var wave_z := 50.0
	while Road.is_stop_clearway(_run.road_z + wave_z) or _run.toll_clearway_at(_run.road_z + wave_z):
		wave_z += 50.0
	for draw in 420:
		_run.objects.clear()
		_run.spawns.add_pattern_row(".X.", wave_z, Road.lap_at_z(_run.road_z + wave_z))
		if _run.objects.any(func(object: Dictionary): return object.type == Run.OIL_SPILL):
			total += 1
	return total


func _test_puddles() -> void:
	_reset(41)
	_run.road_z = Road.z_for_lap(Run.SPIDER_BOSS_LAP + 6) + 110.0
	_check(_count_oil_waves() == 0, "L’huile rare reste absente avant la victoire et après une nouvelle partie.")
	var effects: Array[Vector3] = []
	for kind in ["oil", Run.OIL_SPILL]:
		_reset(12)
		_run.spawns.add_object(0.0, 0.35, kind)
		_drive(FRAME)
		_check(_events.count(kind) == 1 and _run.slip > 0.0,
			"Chaque flaque a son événement et fait déraper le bus.")
		effects.append(Vector3(_run.speed, _run.slip, _run.motion._slide_direction))
	_check(effects[0] == effects[1], "L’huile et l’eau ont le même effet sur la conduite.")


func _test_deferred_bosses() -> void:
	_reset(3)
	_cross_marker(Run.TAXI_BOSS_LAP)
	_drive(_run.boss.entrance_seconds + FRAME)
	_run.continue_boss_dialogue()
	_cross_marker(Run.SNOWPLOW_BOSS_LAP)
	_cross_marker(Run.ALIEN_BOSS_LAP)
	_cross_marker(Run.SURFER_BOSS_LAP)
	_check(_run.lap == Run.TAXI_BOSS_LAP and _run.boss.id == "nyc_taxi",
		"Le taxi garde son tour après plusieurs kilomètres.")
	_finish_current_boss()
	var held_markers := Run.SURFER_BOSS_LAP - Run.TAXI_BOSS_LAP
	for scheduled_lap in [Run.SNOWPLOW_BOSS_LAP, Run.ALIEN_BOSS_LAP]:
		var expected_id: String = Run.BOSS_SCHEDULE[scheduled_lap].new().id
		_cross_marker(scheduled_lap + held_markers)
		var expected_boss_started := _run.boss != null and _run.boss.id == expected_id
		_check(expected_boss_started, "Le tour %d lance le boss %s." % [scheduled_lap, expected_id])
		if not expected_boss_started:
			return
		_drive(_run.boss.entrance_seconds + FRAME)
		_run.continue_boss_dialogue()
		_finish_current_boss()
	var marker := Run.SURFER_BOSS_LAP + held_markers
	_cross_marker(marker)
	_check(_run.boss == null and _run.toll.marker == marker and _run.lap == Run.SURFER_BOSS_LAP,
		"Le péage du tour 40 précède Brice même quand les combats ont décalé les bornes.")
	_pass_toll()
	_check(_run.boss is Run.Surfer and _run.lap == Run.SURFER_BOSS_LAP and _run.toll.paid
		and "toll_easy" in _events and _events.find("toll_easy") < _events.rfind("boss_started"),
		"Brice démarre au tour prévu après la validation du choix.")
	if _run.boss != null:
		var difficulty := _run.difficulty_percent
		_cross_marker(marker + 2)
		_check(_run.lap == Run.SURFER_BOSS_LAP and _run.difficulty_percent == difficulty,
			"Les bornes physiques franchies en combat figent la difficulté et le tour.")
		_finish_current_boss()
		_check(_run.toll_z_at(Road.z_for_lap(marker + 2) + 10.0) == INF
			and _run.toll_z_at(Road.z_for_lap(marker + 2 + Run.Toll.LAP_INTERVAL) + 10.0) != INF,
			"Le péage suivant tient compte des kilomètres de combat sans dupliquer celui du tour 40.")


func _pass_toll() -> void:
	var gate := _run.toll
	_run.road_z = gate.z + Run.Toll.FORK_FROM - 2.0
	for _frame in 600:
		if _run.boss != null:
			return
		_run.world_heading = atan(Road.road_slope(_run.road_z))
		_run.step(FRAME, -1.0 if not gate.sides.has(0) else 0.0, false)


func _finish_current_boss() -> void:
	_run.boss.active = false
	_run.encounters.begin_outro()
	_drive(_run.boss.outro_seconds + FRAME)


func _test_model() -> void:
	var boss := _begin_combat(41)
	var camera := Camera3D.new()
	var view := View.new()
	root.add_child(camera)
	root.add_child(view)
	camera.position = Vector3(Road.road_x(_run.road_z), 6.0, 10.0)
	var model := view._model
	var rig := model._rig.find_children("*", "MeshInstance3D", true, false)
	_check(rig.size() == 49 and rig.all(func(p): return p.mesh.get_surface_count() == 1),
		"Le GLB conserve ses 49 pièces avec une seule surface par maillage.")
	_check(model._legs.size() == 8 and model._lenses.size() == 4 and model._tail.size() == 8,
		"Les huit pattes, quatre optiques, sept maillons et le berceau sont raccordés.")
	# Échantillonner une foulée complète, y compris les poses intermédiaires.
	var lifted := {}
	var grounded := {}
	for frame in 64:
		boss.walk_distance = frame * model.STRIDE_METRES / 64.0
		view.render_boss(_run, boss, camera, false)
		for leg in model._legs:
			var foot := (leg.shoe.get_child(0) as Node3D).global_position
			var height := foot.y - view._foot_ground(foot, _run, camera)
			if height > 1.5:
				lifted[leg.index + leg.side * 4] = true
			if absf(height) < 0.001:
				grounded[leg.index + leg.side * 4] = true
			_check(height > -0.001 and height < model.STEP_LIFT + 0.001 and leg.shoe.global_basis.is_conformal(),
				"La semelle reste au-dessus du terrain et conserve sa forme.")
	_check(lifted.size() == 8 and grounded.size() == 8, "Chaque patte se lève et reprend appui.")
	for side in [-1, 1]:
		boss.stomp_lane = side * (_run.road_half_width + _run.drivable_half_width) * 0.5 / Road.LANE_WIDTH
		boss.stomp_started_at = _run.time - 0.36
		boss.stomp_impact_z = INF
		view.render_boss(_run, boss, camera, false)
		var shoe := model._legs[1 if side < 0 else 5].shoe
		var sole := shoe.get_child(0) as Node3D
		var relative := _run.boss_relative_z(boss.z) - Spider.STOMP_BEHIND
		var hit := view.road_pose(_run.road_z, boss.stomp_lane, relative, -0.03, camera)
		_check(sole.global_position.distance_to(hit.origin + Vector3.UP * 3.2) < 0.002,
			"La deuxième patte se lève au-dessus de l'accotement choisi.")
		boss.stomp_started_at = _run.time - Spider.STOMP_WINDUP
		boss.stomp_impact_z = _run.road_z + relative
		view.render_boss(_run, boss, camera, false)
		_check(sole.global_position.distance_to(hit.origin) < 0.002, "L'appui coïncide avec le nid-de-poule.")
	boss.stop_attacks()
	boss._begin_sweep_warning(_run)
	view.render_boss(_run, boss, camera, false)
	_check(view._sweep_guide.visible and not view._beam.visible, "La visée précède le balayage.")
	boss._begin_sweep(_run)
	view.render_boss(_run, boss, camera, false)
	var beam_target := view.road_pose(_run.road_z, boss.beam_lane, _run.boss_relative_z(boss.beam_z),
		Spider.BEAM_HEIGHT, camera).origin
	_check(view._beam.visible and view._impact_light.visible
		and view._beam.to_global(Vector3.DOWN * 0.5).distance_to(model.muzzle()) < 0.001
		and view._beam.to_global(Vector3.UP * 0.5).distance_to(beam_target) < 0.001
		and model._cannon.global_basis.y.dot(model.muzzle().direction_to(beam_target)) > 0.9999,
		"Le laser relie la bouche du canon à la cible de la simulation.")
	boss.stop_attacks()
	boss._queued_charges = 1
	boss._begin_charge(_run)
	boss.charge_progress = 0.93
	view.render_boss(_run, boss, camera, false)
	_check(view._warning.visible and view._barrel_light.visible and model._barrel.position.y > 0.15,
		"Le tube avance et les bobines éclairent la charge.")
	boss._charge_at = _run.time
	boss._advance_attack(_run)
	view.render_boss(_run, boss, camera, false)
	_check(model._barrel.position.y < -1.0 and view._beam.visible and not view._warning.visible,
		"Le tir provoque le recul et éteint l'avertissement.")
	boss.active = false
	boss.begin_outro(_run)
	var previous := model._cannon.global_basis.get_rotation_quaternion()
	for frame in range(1, 61):
		boss.advance_outro(_run, Spider.COLLAPSE_SECONDS * frame / 60.0)
		view.render_boss(_run, boss, camera, false)
		var orientation := model._cannon.global_basis.get_rotation_quaternion()
		_check(previous.angle_to(orientation) < 0.35 and model._cannon.global_basis.is_conformal(),
			"Le canon accompagne le repli sans changement brusque d'orientation.")
		previous = orientation
	_check(model.to_local(model.muzzle()).x > 2.8 and not view._beam.visible,
		"La queue se rabat sur le côté en reprenant le clip du GLB.")
	boss.advance_outro(_run, Spider.EXPLODE_AT)
	_run.time += 0.30
	view.render_boss(_run, boss, camera, false)
	var burst := view._burst
	_check(not model.visible and burst._parts[0].visible and burst._light.visible
		and burst._fire.visible_instance_count > 0 and burst._sparks.visible_instance_count > 0,
		"L'explosion prend le relais de la carcasse avec ses pièces détachées.")
	var debris := burst._parts[0].transform
	view.render_boss(_run, boss, camera, false)
	_check(burst._parts[0].transform.is_equal_approx(debris), "La pause fige les débris.")
	view.render_boss(_run, boss, camera, true)
	_check(not burst._parts[0].visible and burst._sparks.visible_instance_count == 0
		and not burst._flash.visible and burst._fire.visible_instance_count > 0,
		"Les animations réduites conservent le feu et retirent les projections rapides.")
	_run.time += 3.2
	view.render_boss(_run, boss, camera, false)
	_check(not burst._light.visible and not burst._shock.visible and burst._fire.visible_instance_count == 0
		and burst._dust.visible_instance_count == 0 and view._smoke.visible_instance_count == 0,
		"La fumée et les lumières s'éteignent après la détonation.")
	view.free()
	camera.free()
