extends SceneTree

const CoopRun := preload("res://arcade/coop_run.gd")
const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Surfer := preload("res://arcade/bosses/surfer.gd")
const CoachStage := preload("res://view/coach_stage.gd")
const SurferModel := preload("res://view/surfer_model.gd")
const SurferView := preload("res://view/surfer_view.gd")
const FRAME := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _failed := false


func _initialize() -> void:
	_run_tests.call_deferred()


func _run_tests() -> void:
	_test_route()
	_test_surf()
	_test_framing()
	_test_standing()
	_test_road_items(false)
	_test_road_items(true)
	_test_attack_cadence()
	_test_landing()
	_test_reserve()
	_test_aim()
	_test_victory()
	_test_road_reward()
	_test_coop_reserve()
	for index in 2:
		_test_coop(index)
	if not _failed:
		print("Brice d’Osgord vérifié au tour 40, de son entrée à sa défaite, en solo et en coop.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _drive(run: Run, duration: float) -> void:
	for _frame in ceili(duration / FRAME):
		run.step(FRAME, 0.0, false)


func _place(player: Run, course_z: float, lane: float, depth := 0.0) -> void:
	player.depth_offset = depth
	player.road_z = player._road_z_at_course(course_z)
	player.lane_x = lane
	player.world_heading = atan(Road.road_slope(player.road_z))
	player.heading = 0.0


func _test_route() -> void:
	var run := Run.new()
	run.start_level_test(38, 41)
	_check(run.lap == 39 and run.boss == null and run.biome_for_lap(40) == "beach",
		"La plage est annoncée avant la borne du tour 40, sans boss au tour 39.")
	_place(run, Road.z_for_lap(40) - 0.25, 0.0)
	_drive(run, FRAME)
	_check(run.boss == null and run.toll != null and run.biome == "beach",
		"Le péage s’ouvre sur la plage avant l’entrée de Brice.")
	_pass_toll(run)
	var boss := run.boss as Surfer
	_check(boss != null and run.lap == 40 and run.biome == "beach" and run.phase == "boss_intro",
		"Brice entre en scène à la sortie du péage du tour 40.")
	if boss == null:
		return
	var entrance_z := boss.z
	_drive(run, boss.entrance_seconds + FRAME)
	_check(boss.health == 10 and boss.max_health == 10 and boss.speaker == "Brice d’Osgord"
		and boss.dialogue.begins_with("Je m'appelle Brice, je viens d'Osgord !")
		and boss.dialogue.ends_with("Je te lance un défi de ballon prisonnier !")
		and boss.z > entrance_z and is_equal_approx(boss.z, Surfer.FAR_DISTANCE),
		"Brice remonte la plage, prend position et prononce son défi avec dix points de vie.")
	var paused_at := run.time
	var paused_z := run.road_z
	_drive(run, 0.6)
	_check(run.phase == "boss_dialogue" and run.time == paused_at and run.road_z == paused_z
		and boss.projectiles.is_empty(), "Le dialogue suspend la progression et les lancers.")
	run.continue_boss_dialogue()
	_drive(run, 0.5)
	_check(run.phase == "driving" and run.road_z > paused_z and boss.z < Surfer.FAR_DISTANCE,
		"Après le dialogue, le bus redémarre et Brice se rapproche.")


func _pass_toll(run: Run) -> void:
	# La mise en place saute les premiers mètres et les objets de l’approche.
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	_place(run, run.toll.z + Run.Toll.OPEN_AT, -1.0)
	for frame in 360:
		if run.boss != null:
			break
		run.step(FRAME, 0.0, false)


func _start_combat(seed_value := 41, wide_road := false) -> Run:
	var run := Run.new(true, true, wide_road)
	run.start_level_test(39, seed_value)
	_pass_toll(run)
	_drive(run, Surfer.ENTRANCE_SECONDS + FRAME)
	run.continue_boss_dialogue()
	_check(run.boss is Surfer and run.phase == "driving", "Level Test lance le combat au tour 40.")
	return run


func _test_surf() -> void:
	var run := _start_combat()
	var boss := run.boss as Surfer
	_quiet_road(run)
	run.speed = 70.0
	run.target_speed = run.speed
	boss._throw_in = INF
	for goal: float in [Surfer.NEAR_DISTANCE, Surfer.FAR_DISTANCE]:
		var previous := boss.z
		var direction := signf(goal - previous)
		for _frame in roundi(Surfer.CROSSING_SECONDS / FRAME):
			_drive(run, FRAME)
			_check((boss.z - previous) * direction > 0.0, "Brice navigue sans à-coup jusqu’au demi-tour.")
			previous = boss.z
		var shore := Surfer.Terrain.tide(run.road_z + boss.z)
		_check(is_equal_approx(boss.z, goal)
			and is_equal_approx(boss.lane * Road.LANE_WIDTH - shore, Surfer.OFFSHORE_METRES),
			"Brice rejoint les deux extrémités de son parcours en suivant le rivage.")


func _test_framing() -> void:
	var viewport := SubViewport.new()
	root.add_child(viewport)
	var stage := CoachStage.new()
	var surfer := SurferView.new()
	viewport.add_child(stage)
	viewport.add_child(surfer)
	for wide in [false, true]:
		var run := _start_combat(41, wide)
		_quiet_road(run)
		run.boss._throw_in = INF
		_drive(run, Surfer.CROSSING_SECONDS)
		if wide:
			# Les deux bus en butée avant ne doivent pas faire sortir la planche du cadre.
			stage.companion = Run.new(true, true, true)
			_place(stage.companion, run.course_z(), 2.0, Run.MAX_DEPTH_OFFSET)
			_place(run, run.course_z(), -2.0, Run.MAX_DEPTH_OFFSET)
			_drive(run, FRAME)
		for size in [Vector2i(1280, 720), Vector2i(720, 1280)]:
			viewport.size = size
			stage.render_run(run)
			surfer.render_boss(run, run.boss, stage.camera, false)
			var tail := surfer._model.to_global(Vector3.BACK * 2.87)
			_check(stage.camera.is_position_in_frustum(tail)
				and stage.camera.is_position_in_frustum(stage.coach.global_position),
				"Le bus et l’arrière de la planche restent visibles au premier plan en %s." % size)
	viewport.free()


func _test_standing() -> void:
	var model := SurferModel.new()
	root.add_child(model)
	var standing := model._animation_length - SurferModel.STANDING_CLIP_SECONDS
	for offset: float in [-0.1, 0.0, 1.0, 2.0, 3.0, 4.0, 4.1]:
		model.pose(standing + offset, 0.0, 0.0, false)
		var upright := model._animation.current_animation_position >= standing - 0.001
		_check(upright == (offset >= 0.0 and offset <= 4.0), "Brice reste debout pendant quatre secondes.")
	model.pose(standing, 0.0, 0.0, false)
	var start := model.hand_world_position()
	model.pose(standing + 2.0, 0.0, 0.0, false)
	_check(start.distance_to(model.hand_world_position()) > 0.05, "Le surfeur continue de bouger debout.")
	model.pose(standing + 2.0, 0.0, 0.0, true)
	_check(is_zero_approx(model._animation.current_animation_position), "Le mode réduit conserve la pose de repos.")
	model.free()


func _test_road_items(wide_road: bool) -> void:
	var run := _start_combat(41, wide_road)
	if wide_road:
		run.powers.inherited.append("hypnosis")
	var boss := run.boss as Surfer
	if boss == null:
		return
	var found: Dictionary[String, bool] = {}
	var waves: Dictionary[float, Dictionary] = {}
	var start := run.road_z
	for metres in range(0, 12000, 150):
		_place(run, start + metres, 0.0)
		boss.fill_road(run)
		for object in run.objects:
			found[object.type] = true
			if object.type != "ramp":
				var wave_z := snappedf(run.road_z + object.z, 0.001)
				var wave: Dictionary = waves.get_or_add(wave_z, {})
				wave[object.id] = object
			_check(object.z >= -Road.REAR_VISIBILITY_METRES and object.z <= Surfer.ROAD_LOOKAHEAD + 50.0,
				"L’objet %s reste autour de la section visible (%.1f m)." % [object.type, object.z])
			object.z -= 150.0
		run.contacts.prune()
	var hazards: Array = Run.HAZARDS + Run.RARE_HAZARDS + ["ramp", "rockfall", "radar", Run.OIL_SPILL]
	if not wide_road:
		hazards.erase("hypnosis")
		_check(not found.has("hypnosis"), "Brice précède Jackie et les premières hypnoses.")
	_check(hazards.all(func(kind): return found.has(kind)),
		"Brice conserve les tremplins et les obstacles ordinaires (observés %s)." % [found.keys()])
	_check(Surfer.BONUS_KINDS.all(func(kind): return found.has(kind))
		and found.keys().all(func(kind): return kind in Surfer.BONUS_KINDS or kind in hazards),
		"La plage distribue les deux protections, le soin, le ressort et l’amortisseur.")
	_check_beach_waves(waves, run.lanes)


func _check_beach_waves(waves: Dictionary[float, Dictionary], lanes: Array) -> void:
	var positions := waves.keys()
	positions.sort()
	for index in positions.size():
		if index > 0:
			var gap: float = positions[index] - positions[index - 1]
			_check(gap >= 26.999 and gap <= 39.001, "Les vagues de plage sont espacées de 27 à 39 m.")
		var slot := (3 + index) % 9
		var wave: Array = waves[positions[index]].values()
		var blocked := {}
		var full_radar := false
		var loot_lane = null
		for object: Dictionary in wave:
			if object.get("shoulder", false):
				continue
			if object.type in Surfer.BONUS_KINDS:
				loot_lane = roundi(object.lane)
				continue
			var width: int = object.get("lane_count", 1)
			full_radar = full_radar or width == lanes.size()
			for offset in width:
				var lane := roundi(object.lane + offset - (width - 1) * 0.5)
				blocked[lane] = true
		_check((slot == 4) == wave.any(func(item: Dictionary): return item.type == "radar")
			and (slot == 7) == wave.any(func(item: Dictionary): return item.type == "rockfall"),
			"Les radars et les éboulis occupent leur vague dédiée dans la séquence de neuf.")
		_check((full_radar or blocked.size() < lanes.size()) and not blocked.has(loot_lane),
			"La chaussée garde une voie libre pour le bonus, avec la règle de vitesse pour les radars pleine largeur.")


func _quiet_road(run: Run) -> void:
	run.objects.clear()
	var boss := run.boss as Surfer
	boss._next_wave_z = INF
	run.target_speed = 0.0
	run.speed = 0.0


func _record_throws(run: Run) -> Array[Dictionary]:
	var boss := run.boss as Surfer
	var landings: Array[Dictionary] = []
	if boss == null:
		return landings
	_quiet_road(run)
	var start := run.time
	run.event_happened.connect(func(kind: String, _points: int):
		if kind == "surfer_ball_land":
			landings.append(boss.last_landing.duplicate())
	)
	_drive(run, 16.0)
	if not landings.is_empty():
		_check(absf(landings[0].time - start - 1.8 - Surfer.THROW_SECONDS) <= FRAME + 1e-8,
			"Brice garde son premier lancer à 1,8 s quelle que soit la difficulté.")
	return landings


func _test_attack_cadence() -> void:
	var landings := _record_throws(_start_combat(41))
	_check(landings == _record_throws(_start_combat(41)) and landings != _record_throws(_start_combat(71)),
		"Les chutes sont reproductibles à graine identique.")
	_check_cadence(landings, 5, 4.0 / 1.40)
	if landings.is_empty():
		return
	var first_z: float = landings.front().absolute_z
	var edge := Road.ROAD_HALF_WIDTH / Road.LANE_WIDTH
	for landing in landings:
		_check(absf(landing.lane) <= edge and landing.absolute_z >= first_z - 4.0
			and landing.absolute_z <= first_z + Surfer.ROAD_LOOKAHEAD,
			"Les lancers restent sur la chaussée visible.")
	# Les cinq péages permettent d’aborder le combat avec des difficultés différentes.
	var easy := _start_combat(41)
	easy.route._difficulty_percent = 10
	_check_cadence(_record_throws(easy), 4, 4.0 / 1.10)
	var hard := _start_combat(41)
	hard.route._difficulty_percent = 145
	_check_cadence(_record_throws(hard), 8, 4.0 / 2.45)
	var far := false
	for seed_value in [41, 52, 63, 74, 85]:
		for landing in _record_throws(_start_combat(seed_value)):
			far = far or landing.absolute_z > first_z + 80.0
	_check(far, "Les lancers peuvent atteindre la route à plus de 80 m du bus.")


func _check_cadence(landings: Array[Dictionary], count: int, interval: float) -> void:
	_check(landings.size() == count, "Brice envoie %d ballons qui touchent la route en 16 s." % count)
	for index in range(1, landings.size()):
		var elapsed: float = landings[index].time - landings[0].time
		_check(absf(elapsed - index * interval) <= FRAME, "Un lancer toutes les %.3f s, sans dérive." % interval)


func _test_landing() -> void:
	var run := _start_combat()
	var boss := run.boss as Surfer
	if boss == null:
		return
	_quiet_road(run)
	var z := run.road_z + 20.0
	boss._land_ball(run, -1.0, z)
	_check(run.objects.size() == 1 and run.objects[0].type == Surfer.BALL
		and run.objects[0].get("pickup_type") == "spell" and run.spawns.roll_loot(30.0, [Surfer.BALL]).is_empty()
		and is_equal_approx(run.objects[0].z, 20.0) and run.objects[0].lane == -1.0,
		"Une chute libre dépose un sort au point d’impact, hors des tirages de la route.")
	run.objects.clear()
	run.spawns.add_object(0.0, 20.0, "ramp", {"lane_count": 3})
	boss._land_ball(run, 1.0, z)
	_check(run.objects.size() == 1 and run.objects[0].get("collected", false),
		"Un ballon qui frappe le côté d’un tremplin large le détruit sans laisser de bonus.")
	run.objects.clear()
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(run.health == Run.MAX_HEALTH and run.objects.is_empty(), "La reprise protège du premier lancer de Brice.")
	run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(run.health == Run.MAX_HEALTH - 0.25 and run.objects.is_empty(),
		"Une chute sur le bus retire un quart de cœur sans laisser de bonus.")
	run.shield_active = true
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(not run.shield_active and run.health == Run.MAX_HEALTH - 0.25 and run.objects.is_empty(),
		"Le bouclier absorbe l’impact du ballon.")
	run.jump_height = 2.0
	boss._land_ball(run, run.lane_x, run.road_z)
	_check(run.health == Run.MAX_HEALTH - 0.25 and run.objects.size() == 1,
		"Un bus suffisamment haut laisse le ballon toucher la route.")


func _test_reserve() -> void:
	var run := Run.new()
	run.start(41, false, 0.0, Run.LIGHT_NOON_SECONDS, {})
	run.store_spell("alien")
	run.encounters.begin(Surfer)
	_drive(run, Surfer.ENTRANCE_SECONDS + FRAME)
	run.continue_boss_dialogue()
	_check(run.spell_capacity() == 1 and run.spell_queue.is_empty(),
		"L’OVNI inutilisable ne bloque pas la seule place d’une carrière sans talent.")
	var boss := run.boss as Surfer
	_quiet_road(run)
	boss._throw_in = INF
	run.spawns.add_object(run.lane_x, 0.45, Surfer.BALL)
	_drive(run, FRAME)
	var combo := run.combo_hundredths
	run.spawns.add_object(run.lane_x, 0.45, Surfer.BALL)
	_drive(run, 1.2)
	_check(run.objects.size() == 1 and run.spell_queue == [Surfer.BALL]
		and boss.projectiles.is_empty() and run.combo_hundredths == combo,
		"Le premier ballon attend le lancer. Une file pleine laisse le second sur la route sans bonus.")
	_check(run.release_spell() and not run.release_spell() and boss.projectiles.size() == 1,
		"Un seul ballon part malgré deux appuis.")
	_drive(run, Surfer.RETURN_SECONDS * 0.5)
	_check(boss.projectiles.size() == 1 and run.objects.is_empty() and run.spell_queue == [Surfer.BALL],
		"Le second ballon peut être ramassé pendant le vol du premier.")
	_drive(run, Surfer.RETURN_SECONDS * 0.5 + 2.0 * FRAME)
	_check(run.spell_completed == 1 and run.objects.is_empty()
		and run.spell_queue == [Surfer.BALL], "Le second ballon entre en réserve dès qu’une place se libère.")
	run.start(41)
	run.store_spell(Surfer.BALL)
	_check(not run.release_spell() and run.spell_queue == [Surfer.BALL],
		"Avant de vaincre Brice, le ballon ne peut pas être lancé sur la route.")


func _test_aim() -> void:
	var targets: Array[float] = []
	for lane: float in [-1.5, 0.0, 1.5]:
		var run := _start_combat()
		var boss := run.boss as Surfer
		_quiet_road(run)
		boss._throw_in = INF
		run.spawns.add_object(run.lane_x, 0.45, Surfer.BALL)
		_drive(run, 0.25)
		_place(run, run.road_z, lane)
		run.speed = 70.0
		run.target_speed = run.speed
		_check(run.release_spell() and boss.projectiles.size() == 1, "Le sort renvoie le ballon en réserve.")
		if boss.projectiles.is_empty():
			return
		var shot := boss.projectiles[0]
		var target: float = shot.target_absolute_z
		var target_lane: float = shot.target_lane
		var travel := Road.z_at_distance(Road.metres_at_z(run.course_z()) + run.speed * Surfer.RETURN_SECONDS / 3.6)
		targets.append(target - travel)
		_place(run, run.road_z, -lane)
		_drive(run, Surfer.RETURN_SECONDS * 0.5)
		_check(shot.from_lane == lane and shot.target_absolute_z == target and shot.target_lane == target_lane
			and shot.height > shot.from_height and shot.lane > shot.from_lane,
			"Le ballon suit sa cloche sans corriger la visée après le départ.")
		_drive(run, Surfer.RETURN_SECONDS * 0.5 + FRAME)
		_check(boss.projectiles.is_empty() and boss.health == boss.max_health - int(lane < 0.0)
			and boss.last_landing.get("water", false) == (lane >= 0.0) and run.objects.is_empty(),
			"Seul le renvoi lointain touche Brice. Les deux autres tombent à l’eau sans créer de bonus.")
	var middle := (Surfer.FAR_DISTANCE + Surfer.NEAR_DISTANCE) * 0.5
	_check(Surfer.FAR_DISTANCE >= targets[0] and targets[0] > targets[1] and targets[1] > targets[2]
		and targets[2] >= Surfer.NEAR_DISTANCE and is_equal_approx(targets[1], middle),
		"À ramassage identique, la position du bus au lancer détermine la portée.")


func _test_victory() -> void:
	var run := _start_combat()
	var boss := run.boss as Surfer
	if boss == null:
		return
	_quiet_road(run)
	boss._throw_in = INF
	for hit in boss.max_health:
		# Viser le milieu à chaque passage, avec une seconde d'avance environ.
		var interval := Surfer.CROSSING_SECONDS * (0.5 if hit == 0 else 1.0)
		_drive(run, interval - Surfer.RETURN_SECONDS - 2.0 * FRAME)
		run.spawns.add_object(run.lane_x, 0.45, Surfer.BALL)
		_drive(run, FRAME)
		_check(run.objects.is_empty() and boss.projectiles.is_empty(), "Le ballon attend dans la file après le ramassage.")
		_check(run.release_spell() and boss.projectiles.size() == 1
			and boss.projectiles[0].returning and boss.health == boss.max_health - hit,
			"Le bonus est ramassé une fois et le ballon revient en cloche avant les dégâts.")
		_drive(run, Surfer.RETURN_SECONDS + FRAME)
		_check(boss.health == boss.max_health - hit - 1 and boss.projectiles.is_empty(),
			"Chaque renvoi bien placé inflige un seul point de dégâts à l’arrivée.")
	_check(run.phase == "boss_outro" and not boss.active and not run.finished and run.spell_queue.is_empty(),
		"Le dixième retour déclenche la scène de victoire.")
	_drive(run, boss.outro_seconds + FRAME)
	_check(run.boss == null and run.phase == "driving" and not run.finished and "surfer" in run.powers.victories,
		"La course continue avec le ballon débloqué après la scène de victoire.")


func _test_road_reward() -> void:
	var run := _start_combat(39)
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	_drive(run, Surfer.OUTRO_SECONDS + 0.1)
	_check(run.lap == 40 and not run._road_loot_unlocked(Surfer.BALL),
		"Le tirage du ballon attend le tour 41 après la victoire.")
	_place(run, Road.z_for_lap(run.road_lap() + 1) + 50.0, 0.0)
	run.route.update_lap()
	var ball := {}
	for draw in 300:
		run.objects.clear()
		run.spawns.add_loot(0.0, 25.0)
		if not run.objects.is_empty() and run.objects[0].type == Surfer.BALL:
			ball = run.objects[0]
			break
	_check(run.boss == null and run.lap == 41 and ball.get("pickup_type") == "spell",
		"Un ballon apparaît dans les tirages normaux à partir du tour 41.")
	if ball.is_empty():
		return
	# Viser le ballon généré, indépendamment des autres sorts proposés sur le trajet.
	var approach: float = ball.z - 10.0
	_place(run, run.road_z + approach, ball.lane)
	run._shift_road_items(-approach)
	for tick in roundi(3.0 / FRAME):
		run.world_heading = atan(Road.road_slope(run.road_z))
		run.step(FRAME, 0.0, false)
		if run.spell_queue.has(Surfer.BALL):
			break
	_check(run.spell_queue == [Surfer.BALL] and not ball in run.objects,
		"Le ballon de route attend sur le toit après le ramassage.")
	_check(run.spawns.roll_loot(50.0, [Surfer.BALL]).is_empty()
		and run.spawns.roll_loot(400.0, [Surfer.BALL]) == Surfer.BALL,
		"Le ballon respecte la distance entre deux ramassages.")
	_check(run.release_spell() and run.attack_spell != null, "Le ballon de route se lance à la demande.")
	run.start(19)
	_check(not run.spawns.add_object(0.0, 100.0, Surfer.BALL) and run.spawns.roll_loot(400.0, [Surfer.BALL]).is_empty()
		and run.spawns.roll_loot(500.0, ["balloon"]) == "balloon",
		"Un profil vierge commence avec le ballon rouge seul.")
	run.start_level_test(Run.SURFER_BOSS_LAP, 19)
	_check(run.spawns.roll_loot(600.0, [Surfer.BALL]) == Surfer.BALL and not run._oil_spills_unlocked,
		"Au tour 41, le ballon est disponible et l’huile reste verrouillée sur la route.")
	run.start_level_test(60, 19)
	_check(run._oil_spills_unlocked and "mechanical_spider" in run.powers.victories,
		"Au tour 61, le Level Test compte aussi la victoire sur l’Araignée.")


func _test_coop_reserve() -> void:
	var coop := CoopRun.new()
	coop.start(41)
	var first := coop.players[0]
	var second := coop.players[1]
	first.spell_queue.assign(["alien", "balloon", "snowflake"])
	second.spell_queue.assign(["alien", "alien"])
	first.encounters.begin(Surfer)
	for tick in ceili(Surfer.ENTRANCE_SECONDS / FRAME) + 1:
		coop.step(FRAME, IDLE)
	coop.continue_boss_dialogue()
	_quiet_road(first)
	_check(first.spell_queue == ["balloon", "snowflake"] and second.spell_queue.is_empty(),
		"Chaque OVNI libère sa place sans changer l’ordre des pouvoirs utilisables.")
	_place(first, first.course_z(), 1.0)
	_place(second, first.course_z(), -2.5)
	first.boss.health = 1
	first.spawns.add_object(second.lane_x, 0.45, Surfer.BALL)
	coop.step(FRAME, IDLE)
	coop.step(FRAME, IDLE, 2)
	for tick in ceili((Surfer.RETURN_SECONDS + Surfer.OUTRO_SECONDS) / FRAME) + 2:
		coop.step(FRAME, IDLE)
	_check(first.boss == null and first.spell_queue == ["alien"] and second.spell_queue == ["alien", "alien"],
		"La victoire de J2 rend à chaque pilote ses propres OVNI.")
	_check("surfer" in first.powers.victories and second.powers == first.powers,
		"La victoire de J2 débloque le ballon pour les deux pilotes.")
	for player in coop.players:
		_place(player, Road.z_for_lap(41) + 50.0, player.lane_x)
		player.route.update_lap()
	second.contacts.encounter({"type": "stop_sign"})
	coop.step(FRAME, IDLE)
	_check(coop.camera_run() == second and second.spawns.roll_loot(600.0, [Surfer.BALL]) == Surfer.BALL,
		"Le ballon reste disponible après le changement de pilote de la route.")


func _test_coop(index: int) -> void:
	var coop := CoopRun.new()
	coop.start(41)
	var driver := coop.camera_run()
	driver.objects.clear()
	driver.traffic.clear()
	driver.spawns._next_road_item_z = INF
	_place(driver, Road.z_for_lap(40) - 0.1, 0.0)
	driver.lap = 39
	coop.step(FRAME, IDLE)
	for player in coop.players:
		_place(player, driver.toll.z + Run.Toll.OPEN_AT, player.lane_x)
	for frame in 360:
		if driver.boss != null:
			break
		coop.step(FRAME, IDLE)
	var boss := driver.boss as Surfer
	_check(boss != null, "Le surfeur arrive aussi dans une course coop.")
	if boss == null:
		return
	for _frame in ceili((boss.entrance_seconds + FRAME) / FRAME):
		coop.step(FRAME, IDLE)
	coop.continue_boss_dialogue()
	_quiet_road(driver)
	boss._throw_in = INF
	var player := coop.players[index]
	var other := coop.players[1 - index]
	var course_z := driver.course_z()
	_place(player, course_z, -2.5, 7.5)
	_place(other, course_z, 1.7)
	var events: Array[String] = []
	player.event_happened.connect(func(kind: String, _points: int): events.append(kind))
	for pilot in coop.players:
		pilot.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	boss._land_ball(driver, player.lane_x, player.road_z)
	_check(player.health == Run.MAX_HEALTH - 0.25 and other.health == Run.MAX_HEALTH,
		"Le ballon atteint le pilote %d à sa profondeur réelle." % (index + 1))
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.45, Surfer.BALL)
	coop.step(FRAME, IDLE)
	coop.step(FRAME, IDLE, 1 << (1 - index))
	_check(events.count(Surfer.BALL) == 1 and player.spell_queue == [Surfer.BALL]
		and other.spell_queue.is_empty() and boss.projectiles.is_empty() and driver.objects.is_empty(),
		"Seul le pilote %d qui a ramassé le ballon peut le lancer." % (index + 1))
	coop.step(FRAME, IDLE, 1 << index)
	for _frame in ceili((Surfer.RETURN_SECONDS + FRAME) / FRAME):
		coop.step(FRAME, IDLE)
	_check(events.count("spell_surfer_ball") == 1 and boss.health == boss.max_health - 1
		and player.spell_queue.is_empty(), "Le pilote %d renvoie une fois le ballon partagé." % (index + 1))
	_place(player, course_z, 2.5, 7.5)
	_place(other, course_z, -2.5)
	driver.spawns.add_object(player.lane_x, player.road_z - driver.road_z + 0.45, Surfer.BALL)
	coop.step(FRAME, IDLE)
	coop.step(FRAME, IDLE, 1 << index)
	for _frame in ceili(Surfer.RETURN_SECONDS / FRAME):
		coop.step(FRAME, IDLE)
	_check(events.count("spell_surfer_ball") == 2 and boss.health == boss.max_health - 1
		and boss.last_landing.get("water", false), "Le pilote %d vise avec son propre bus et peut rater." % (index + 1))
