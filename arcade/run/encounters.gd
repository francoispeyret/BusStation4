extends "res://arcade/run/controller.gd"
## Calendrier des boss, mise en scène des duels et reprise de la route.

var _pending_bosses: Array[Script] = []
var _pending_boss_lap := 0
var _infractions := 0
var _michu_lap := 0
var _boss_entry_lane := 0.0


## Faux dès que le combat cède la place à la scène de victoire.
func advance_combat(dt: float, command: Vector2, partner_command: Vector2) -> bool:
	var run := current_run()
	if run.boss.active and run.boss is Jackie:
		run.boss.advance_controls(run, dt, command, partner_command)
	if run.boss.active:
		run.boss.advance(run, dt)
	if run.boss.active:
		return true
	if run.phase == "driving":
		begin_outro()
	return false


func reset_infractions() -> void:
	_infractions = 0
	_michu_lap = 0


func clear_pending() -> void:
	_pending_bosses.clear()
	_pending_boss_lap = 0


func take_schedule(previous: Run) -> void:
	_pending_bosses.assign(previous.encounters._pending_bosses)
	_pending_boss_lap = previous.encounters._pending_boss_lap
	_infractions = previous.encounters._infractions
	_michu_lap = previous.encounters._michu_lap
	previous.encounters.clear_pending()


func planned_for_lap(level: int) -> Script:
	if not _pending_bosses.is_empty() and level == _pending_boss_lap:
		return _pending_bosses.front()
	return for_lap(level)


## Le quai précédent reste dégagé jusqu’à l’entrée du boss.
func road_limit_z() -> float:
	var run := current_run()
	if run.boss != null or run.scenic:
		return INF
	# Le tour courant ne reste réservé que si le boss attend le péage, un STOP
	# ou l’OVNI. Après la victoire, ce même tour reprend sa circulation.
	var level := _pending_boss_lap
	if level == 0:
		level = run.lap + 1
		if for_lap(level) == null:
			return INF
	var marker := level + run.route._held_lap_markers.size()
	return Road.stop_z(marker - 1) - Road.STOP_CLEAR_BEFORE


func restore_past_bosses(completed_laps: int) -> void:
	var run := current_run()
	# Level Test et sauvegardes antérieures au suivi des victoires.
	if not run._bosses_enabled or run.debug_boss_lap > 0:
		return
	for number: int in BOSS_SCHEDULE:
		var definition := for_lap(number)
		if number <= completed_laps and definition not in _pending_bosses \
				and (run.boss == null or run.boss.get_script() != definition or run.phase == "boss_outro"):
			run.powers.defeat(definition.new().id)


func queue_boss(definition: Script) -> void:
	var run := current_run()
	if _pending_bosses.is_empty():
		_pending_boss_lap = run.lap
	_pending_bosses.append(definition)


func start_pending() -> void:
	var run := current_run()
	if run._world_driver != null or not _can_start_pending_boss():
		return
	var encounter: Script = _pending_bosses.pop_front()
	_pending_boss_lap = 0 if _pending_bosses.is_empty() else run.lap + 1
	begin(encounter)


func _can_start_pending_boss() -> bool:
	var run := current_run()
	return not _pending_bosses.is_empty() and run.lap >= _pending_boss_lap and run.boss == null \
		and run.phase == "driving" and run._alien_transport == null and run._stop_sign_remaining <= 0.0 \
		and (run._toll == null or run._toll.marker < run.lap + run.route._held_lap_markers.size()
			or (run._toll.paid and run.course_z() >= run._toll.z + Toll.FORK_TO))


func is_clear_night() -> bool:
	var run := current_run()
	var encounter := run.boss
	if encounter is Spider:
		return encounter != run.world_driver()._debug_lighting_boss
	# L’annonce de la borne précède le démarrage du boss.
	return _can_start_pending_boss() and _pending_bosses.front() == Spider


func boss_for_scenery() -> BossEncounter:
	var run := current_run()
	return run.boss if run.boss != null else run.defeated_boss


func is_active() -> bool:
	var run := current_run()
	return run.boss != null and run.boss.active


func record_infraction() -> void:
	var run := current_run()
	var driver = run.world_driver()
	if not driver._bosses_enabled or driver.debug_boss_lap > 0 or run.boss != null:
		return
	driver.encounters._infractions += 1
	# En coop le second bus peut déjà avoir franchi la borne pendant ce sous-pas.
	driver.encounters.schedule_michu(maxi(run.lap, driver.lap))


func schedule_michu(after_lap: int) -> void:
	var run := current_run()
	if _michu_lap > 0 or _infractions < MICHU_INFRACTIONS:
		return
	_infractions -= MICHU_INFRACTIONS
	_michu_lap = after_lap + 1
	while BOSS_SCHEDULE.has(_michu_lap):
		_michu_lap += 1
	run.spawns.clear_boss_approach()
	# Revalider les tronçons déjà préparés pour la prochaine destination.
	run.sequence += 1
	run.scoring.record("michu_announced")


func for_lap(number: int) -> Script:
	var run := current_run()
	if not run._bosses_enabled or run.debug_boss_lap > 0:
		return null
	if run.powers.legacy_boss_order and number in LEGACY_BOSS_SWAPS:
		return LEGACY_BOSS_SWAPS[number]
	return Michu if number == _michu_lap and number > 0 else BOSS_SCHEDULE.get(number)


func begin(definition: Script) -> void:
	var run := current_run()
	run.boss = definition.new()
	run.boss.begin(run)
	run.biome = run.boss.biome
	run.route._boss_lap_biomes[run.road_lap()] = run.boss.biome
	run.spawns.clear_objects()
	run.impacts.clear()
	run.traffic.clear()
	run.snowplow.clear()
	run.sequence += 1
	if run.boss.entrance_seconds > 0.0:
		enter_intro()
	run.scoring.record("boss_started")
	match run.boss.id:
		"alien":
			run.scoring.record("alien_boss_started")
		"mechanical_spider":
			run.scoring.record("spider_boss_started")
		"snowplow":
			run.scoring.record("snowplow_intro")
		"jackie_tuning":
			run.scoring.record("jackie_boss_started")
		Michu.ID:
			_michu_lap = 0
			run.scoring.record("michu_boss_started")
	if run.boss.entrance_seconds <= 0.0:
		finish_intro()


func enter_intro() -> void:
	var run := current_run()
	run.phase = "boss_intro"
	run.jumps.land_before(run.boss.entrance_seconds)
	run._phase_time = 0.0
	_boss_entry_lane = run.lane_x
	run.speed = minf(run.speed, 100.0)
	run._stop_speed = run.speed
	run.bonuses.cancel_propulsion()
	run.slip = 0.0
	run.steer = 0.0
	run.release_controls()


func advance_intro(dt: float) -> void:
	var run := current_run()
	var previous := run._phase_time
	run._phase_time = minf(previous + dt, run.boss.entrance_seconds)
	var elapsed := run._phase_time - previous
	run._advance_clock(elapsed)
	run.jumps.advance(elapsed)
	var progress := run._phase_time / run.boss.entrance_seconds
	var previous_speed := run.speed
	var approach_speed := maxf(BOSS_APPROACH_SPEED, run.boss.entrance_cruise_speed)
	var cruise := lerpf(run._stop_speed, minf(run._stop_speed, approach_speed), smoothstep(0.0, 0.16, progress))
	run.speed = cruise * (1.0 - smoothstep(0.76, 1.0, progress))
	run.rpm = roundi(850 + run.speed * 28)
	run.gear = mini(6, 1 + floori(run.speed / 21.0))
	var path := (previous_speed + run.speed) * 0.5 * elapsed / 3.6
	run.motion.roll_along_road(path, elapsed)
	run.lane_x = lerpf(_boss_entry_lane, 0.0, smoothstep(0.0, 0.75, progress))
	run.motion.update_wheel_contact()
	run.distance += path
	run.route.update_lap()
	run.scoring.update_score()
	if run._world_driver == null:
		run.boss.advance_entrance(run, previous, run._phase_time)
	if run._phase_time >= run.boss.entrance_seconds:
		finish_intro()


func finish_intro() -> void:
	var run := current_run()
	run.phase = "boss_dialogue"
	if run.boss.dialogue.is_empty():
		continue_boss_dialogue()


func continue_boss_dialogue() -> void:
	var run := current_run()
	if run.phase != "boss_dialogue":
		return
	run.cinematics.resume_driving()
	run._phase_time = 0.0
	run.release_controls()
	if run.boss is Surfer:
		prepare_surfer_spells()
	if run._world_driver == null:
		run.boss.begin_combat(run)
		run.spawns.fill()


func prepare_surfer_spells() -> void:
	var run := current_run()
	# En tête, un OVNI empêcherait tout renvoi sans talent de permutation.
	for queue in [run.spell_queue, run.spells._legacy_spells, run.airstyle_pending]:
		while "alien" in queue:
			queue.erase("alien")
			run.boss.reserved_aliens[run.player_index] += 1
	run.spells.refill()


func begin_outro() -> void:
	var run := current_run()
	enter_outro()
	run.boss.begin_outro(run)
	run.spawns.clear_objects()
	run.traffic.clear()
	if run.boss.id != "nyc_taxi":
		run.sequence += 1


func enter_outro() -> void:
	var run := current_run()
	run.end_run()
	run.phase = "boss_outro"
	run._stop_speed = minf(run._stop_speed, BOSS_OUTRO_SPEED)
	run.scoring.update_score()


func finish_outro(encounter: BossEncounter = null) -> void:
	var run := current_run()
	if encounter == null:
		encounter = run.boss
	run.finished = run.debug_boss_lap > 0
	run.defeated_boss = encounter if run.finished or encounter.scenery_end_z > run.road_z else null
	run.boss = null
	run.cinematics.resume_driving()
	run._phase_time = 0.0
	run.stop_progress = 0.0
	run.rpm = 850
	run.release_controls()
	if not run.finished:
		if encounter is Surfer:
			# La scène de victoire a vidé la file, y compris les ballons restants.
			for i in encounter.reserved_aliens[run.player_index]:
				if not run.store_spell("alien"):
					run.spells._legacy_spells.append("alien")
		run._oil_spills_unlocked = run._oil_spills_unlocked or encounter.id == "mechanical_spider"
		run.lap_progress = fmod(Road.progress_at(run.course_z()), 1.0)
		if run._world_driver == null:
			# Les infractions commises entre l’annonce et le combat restent acquises.
			schedule_michu(run.lap)
			run.spawns.resume_after_boss()
			run.spawns.fill()
	run.sequence += 1
	run.scoring.record("boss_outro_finished")
	if encounter is Surfer and not run.finished and run._world_driver == null and Surfer.BALL not in run.powers.inherited:
		run.scoring.record("boss_surfer_ball_unlocked")
	if encounter.id == "alien":
		run.scoring.record("alien_boss_finished")
