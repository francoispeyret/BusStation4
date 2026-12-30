extends "res://arcade/run/controller.gd"
## Tours physiques et logiques, paysages imposés et choix du péage.

var _scenery_seed := 0
var _scenery_state := 0
var _fixed_laps := 0
var _first_median_marker := 1
var _catalogue_size := BIOMES.size()
var _legacy_giants_until := 0
var _lap_biomes: Array[String] = ["hills"]
var _boss_lap_biomes: Dictionary[int, String] = {}
var _held_lap_markers := PackedInt32Array()
var _difficulty_percent := RoadDensity.START_PERCENT:
	set(value):
		_difficulty_percent = value
		_peak_difficulty = maxi(_peak_difficulty, value)
var _peak_difficulty := RoadDensity.START_PERCENT


func reset(completed_laps: int, start_offset: float) -> void:
	var run := current_run()
	_scenery_seed = (run.course_seed ^ 0x6d2b79f5) & 0xffffffff
	_scenery_state = _scenery_seed
	_fixed_laps = 0
	_first_median_marker = 1
	_catalogue_size = BIOMES.size()
	_legacy_giants_until = 0
	_lap_biomes = ["hills"]
	_boss_lap_biomes.clear()
	_held_lap_markers = PackedInt32Array()
	run.lap = completed_laps + 1
	run.lap_progress = start_offset / Road.LAP_METRES
	_peak_difficulty = RoadDensity.START_PERCENT
	set_lap_difficulty()
	run._toll = Toll.new(run.lap) if run.lap % Toll.LAP_INTERVAL == 0 else null
	run.biome = biome_for_lap(run.lap) if completed_laps > 0 else BIOMES[0]


func set_lap_difficulty() -> void:
	var run := current_run()
	_difficulty_percent = RoadDensity.START_PERCENT + RoadDensity.automatic_gain(run.lap)


func share_landscapes(previous: Run) -> void:
	_catalogue_size = previous.route._catalogue_size
	_lap_biomes = previous.route._lap_biomes
	_boss_lap_biomes = previous.route._boss_lap_biomes
	_held_lap_markers = previous.route._held_lap_markers


func take_progress(previous: Run) -> void:
	var run := current_run()
	_scenery_state = previous.route._scenery_state
	_fixed_laps = previous.route._fixed_laps
	_first_median_marker = previous.route._first_median_marker
	_catalogue_size = previous.route._catalogue_size
	_legacy_giants_until = previous.route._legacy_giants_until
	run.lap = previous.lap
	_difficulty_percent = previous.route._difficulty_percent
	_peak_difficulty = previous.route._peak_difficulty
	run._toll = previous._toll
	if run._toll != null:
		run._toll.rebase_time(run.time - previous.time)
	previous._toll = null


## Un tour de jeu peut couvrir plusieurs sections physiques pendant un boss.
func lap_for_road_marker(marker: int) -> int:
	var run := current_run()
	var driver = run.world_driver()
	var level: int = marker - driver.route._held_lap_markers.bsearch(marker, false)
	return mini(level, driver.lap) if driver.boss != null else level


## Le tracé se prévoit à partir des bornes logiques, y compris au-delà du bus.
func toll_z_at(absolute_z: float) -> float:
	var run := current_run()
	var driver = run.world_driver()
	if driver.scenic:
		return INF
	var marker := Road.lap_at_z(absolute_z)
	var gate := run.toll
	if gate != null and gate.marker == marker:
		return gate.z
	if driver.debug_boss_lap > 0 or (driver.boss != null and marker >= driver.lap + driver.route._held_lap_markers.size()):
		return INF
	var held: PackedInt32Array = driver.route._held_lap_markers
	var preceding := held.bsearch(marker)
	if (preceding < held.size() and held[preceding] == marker) or (marker - preceding) % Toll.LAP_INTERVAL != 0:
		return INF
	return Toll.gate_z(marker)


func toll_choice_available() -> bool:
	var run := current_run()
	var gate := run.toll
	return gate != null and not gate.sides.has(run.player_index) \
		and run.road_z >= gate.z + Toll.APPROACH and run.road_z < gate.z


func toll_clearway_at(absolute_z: float) -> bool:
	var relative_z := absolute_z - toll_z_at(absolute_z)
	return relative_z >= Toll.CLEAR_FROM and relative_z <= Toll.CLEAR_TO


func difficulty_at(absolute_z: float) -> int:
	var run := current_run()
	var driver = run.world_driver()
	if driver.endless:
		return run.difficulty_percent
	var level := lap_for_road_marker(Road.lap_at_z(absolute_z))
	var gain := maxi(0, RoadDensity.automatic_gain(level) - RoadDensity.automatic_gain(driver.lap))
	return mini(MAX_DIFFICULTY, run.difficulty_percent + gain)


func giant_distance() -> float:
	var run := current_run()
	if run.lap < Giants.FIRST_LAP or (run.lap - Giants.FIRST_LAP) % Giants.INTERVAL != 0:
		return INF
	var marker := run.road_lap()
	if giant_for_lap(marker).is_empty():
		return INF
	return Giants.center_metres(marker) - Road.metres_at_z(run.course_z())


func giant_for_lap(marker: int) -> Dictionary:
	var run := current_run()
	var driver = run.world_driver()
	if driver != run:
		return driver.giant_for_lap(marker)
	var level := lap_for_road_marker(marker)
	if _boss_lap_biomes.has(marker) or level == run.encounters._michu_lap:
		return {}
	return _giant_for_level(level)


func _giant_for_level(level: int) -> Dictionary:
	var run := current_run()
	# La promenade et les étapes imposées du benchmark ont leur propre itinéraire.
	if run.scenic or level <= _fixed_laps or run.debug_boss_lap > 0 or run.boss != null:
		return {}
	if level == Giants.FIRST_LAP and not run.debug_giant_id.is_empty():
		return Giants.find(run.debug_giant_id)
	if run.endless:
		level = Giants.FIRST_LAP + posmod(level - Giants.FIRST_LAP, Giants.INTERVAL * Giants.ALL.size())
	return Giants.for_level(level)


func biome_for_lap(number: int) -> String:
	var run := current_run()
	var driver = run.world_driver()
	if driver != run:
		return driver.biome_for_lap(number)
	if run.scenic:
		return BIOMES[posmod(maxi(0, number - 1), BIOMES.size())]
	if run.boss != null and number >= run.lap + _held_lap_markers.size():
		return run.boss.biome
	var level := lap_for_road_marker(number)
	if run.endless and level > ALIEN_BOSS_LAP:
		# Chaque tour se recalcule sans agrandir la sauvegarde ni toucher aux tirages du trafic.
		var guardian := _giant_for_level(level)
		if not guardian.is_empty():
			return guardian.biome
		return BIOMES[posmod(hash(Vector2i(_scenery_seed, level)), BIOMES.size())]
	# Les requêtes du rendu gardent le même parcours et ne consomment aucun tirage de trafic.
	while _lap_biomes.size() < number:
		_scenery_state = (_scenery_state * 1664525 + 1013904223) & 0xffffffff
		var pick := float(_scenery_state) / 4294967296.0 * _catalogue_size
		var index := floori(pick)
		if _lap_biomes.size() == 1 and index == 0:
			# Redistribuer un second « Collines » avec la fraction du même tirage.
			index = 1 + floori(pick * (_catalogue_size - 1))
		_lap_biomes.append(BIOMES[index])
	if _boss_lap_biomes.has(number):
		return _boss_lap_biomes[number]
	var encounter := run.encounters.planned_for_lap(level)
	if encounter != null:
		return encounter.BIOME
	# Conserver le tirage ordinaire pour ne pas décaler les paysages suivants.
	var giant := _giant_for_level(level)
	if not giant.is_empty():
		return giant.biome
	if run._bosses_enabled and level > _fixed_laps and TRANSITS.has(level):
		return TRANSITS[level]
	return _lap_biomes[maxi(1, number) - 1]


func set_route(ids: Array) -> void:
	var run := current_run()
	# Le benchmark impose les destinations de ses étapes.
	for id in ids:
		if not id in BIOMES:
			push_error("Paysage inconnu : %s" % id)
			return
	_scenery_state = _scenery_seed
	_fixed_laps = ids.size()
	_lap_biomes.assign(ids if not ids.is_empty() else ["hills"])
	_boss_lap_biomes.clear()
	run.encounters.reset_infractions()
	run.encounters.clear_pending()
	if run.boss != null:
		run.boss = null
		if run.phase in ["boss_intro", "boss_dialogue", "boss_outro"]:
			run.phase = "driving"
			run.stop_progress = 0.0
			run.release_controls()
		run.spawns.resume_after_boss()
	run.defeated_boss = null
	run.biome = biome_for_lap(run.road_lap())
	run._invalidate_route()


func update_lap() -> void:
	var run := current_run()
	var progress := Road.progress_at(run.course_z())
	var marker := 1 + floori(progress)
	if run.scenic:
		run.lap_progress = fmod(progress, 1.0)
		if marker != run.lap:
			run.lap = marker
			run.biome = biome_for_lap(marker)
		return
	var encounter := run.boss
	if encounter != null and run._world_driver == null:
		# Prolonge le biome et décale les prochaines bornes du parcours prévu.
		var first := run.lap + _held_lap_markers.size() + 1
		for crossed in range(first, marker + 1):
			_held_lap_markers.append(crossed)
			_lap_biomes.insert(crossed - 1, encounter.biome)
			_boss_lap_biomes[crossed] = encounter.biome
		return
	run.lap_progress = fmod(progress, 1.0) if encounter == null else run.world_driver().lap_progress
	var new_lap := lap_for_road_marker(marker)
	if new_lap > run.lap:
		if run._world_driver == null and not run.endless:
			_difficulty_percent += RoadDensity.automatic_gain(new_lap) - RoadDensity.automatic_gain(run.lap)
		run.lap = new_lap
		if run._world_driver == null:
			if run.lap % Toll.LAP_INTERVAL == 0:
				run._toll = Toll.new(marker)
			var definition := run.encounters.for_lap(run.lap)
			if definition != null:
				run.encounters.queue_boss(definition)
		run.biome = biome_for_lap(marker)
		run.scoring.reward("lap", 250, 10 if run.health == MAX_HEALTH else 0)
		run.encounters.start_pending()


func update_toll_passage() -> void:
	var run := current_run()
	if not run._toll.paid:
		var first = null
		for player in run.contact_drivers():
			if player.road_z < run._toll.z or not run._toll.sides.has(player.player_index):
				continue
			if first == null or player.road_z > first.road_z \
					or (player.road_z == first.road_z and player.player_index < first.player_index):
				first = player
		if first != null:
			run._toll.paid = true
			var side: int = run._toll.sides[first.player_index]
			_difficulty_percent = clampi(_difficulty_percent + side * Toll.CHOICE_STEP, RoadDensity.START_PERCENT, MAX_DIFFICULTY)
			first.scoring.record("toll_easy" if side < 0 else "toll_hard")
	if run._toll.paid and run.course_z() >= run._toll.z + Toll.FORK_TO:
		run.encounters.start_pending()


func toll_speed_limit() -> float:
	var run := current_run()
	var gate := run.toll
	if gate == null:
		return INF
	var relative_z := run.road_z - gate.z
	if relative_z < Toll.APPROACH or relative_z >= Toll.FORK_TO:
		return INF
	var slow := smoothstep(Toll.APPROACH, Toll.FORK_FROM, relative_z) \
		* (1.0 - smoothstep(Toll.FULL_TO, Toll.FORK_TO, relative_z))
	return lerpf(ROCKET_SPEED, Toll.LIMIT_KMH, slow)


func guide_through_toll(dt: float) -> void:
	var run := current_run()
	var gate := run.toll
	if gate == null:
		return
	var relative_z := run.road_z - gate.z
	if relative_z < Toll.CHOICE_AT or relative_z >= Toll.FORK_TO:
		return
	var side: int = gate.sides.get(run.player_index, 0)
	if side == 0:
		side = 1 if run.lane_x > 0.16 or (run.lane_x >= -0.16 and run.motion._input > 0.1) else -1
		gate.sides[run.player_index] = side
	if relative_z >= Toll.OPEN_AT and gate.raise_barrier(side, run.world_driver().time):
		run.scoring.record("toll_barrier")
	var split := Toll.fork(relative_z)
	var inner_clearance := Toll.INNER_EDGE + BUS_HALF_WIDTH + 0.22
	var inner := inner_clearance * split
	var outer := run.road_half_width + Toll.WIDENING * split - BUS_HALF_WIDTH - 0.18
	var offset := side * run.lane_x * LANE_WIDTH
	var inside := clampf(offset, inner, outer)
	if inside != offset:
		run.motion._lane_motion += side * inside / LANE_WIDTH - run.lane_x
		run.lane_x = side * inside / LANE_WIDTH
		var ahead_split := Toll.fork(relative_z + 1.0)
		var edge_slope := (ahead_split - split) * (inner_clearance if offset < inner else Toll.WIDENING)
		var tangent := atan(road_slope(run.road_z) + side * edge_slope)
		run.world_heading = lerp_angle(run.world_heading, tangent, 1.0 - exp(-10.0 * dt))
		run.heading = run.world_heading - atan(road_slope(run.road_z))


func valid_catalogue() -> bool:
	if _catalogue_size != BIOMES.size():
		return false
	if _legacy_giants_until < 0 or _lap_biomes.is_empty():
		return false
	var available := BIOMES.slice(0, _catalogue_size)
	for id in _lap_biomes:
		if id not in available:
			return false
	for id in _boss_lap_biomes.values():
		if id not in available:
			return false
	return current_run().biome in available


func valid_difficulty() -> bool:
	if _difficulty_percent < RoadDensity.START_PERCENT or _difficulty_percent > _peak_difficulty \
			or _peak_difficulty > MAX_DIFFICULTY or _difficulty_percent % RoadDensity.LAP_STEP != 0 \
			or _peak_difficulty % RoadDensity.LAP_STEP != 0:
		return false
	var run := current_run()
	# En coop seul le pilote conserve le péage et la difficulté commune.
	if run._world_driver != null:
		return true
	if run.endless:
		# Après l’Alien seuls les péages franchis peuvent changer le niveau.
		var gates := floori(run.lap / float(Toll.LAP_INTERVAL)) - floori(ALIEN_BOSS_LAP / float(Toll.LAP_INTERVAL))
		if gates > 0:
			if run._toll == null or lap_for_road_marker(run._toll.marker) != run.lap - run.lap % Toll.LAP_INTERVAL:
				return false
			if not run._toll.paid:
				if run.lap % Toll.LAP_INTERVAL != 0:
					return false
				gates -= 1
		var rise := _peak_difficulty - run.finale_difficulty
		var drop := _peak_difficulty - _difficulty_percent
		return run.finale_difficulty in FINALE_DIFFICULTIES and rise >= 0 and rise + drop <= gates * Toll.CHOICE_STEP
	var base := RoadDensity.START_PERCENT + RoadDensity.automatic_gain(run.lap)
	if run._toll == null or not run._toll.paid:
		return _difficulty_percent == base and _peak_difficulty == base
	if run.lap < Toll.LAP_INTERVAL or absi(_difficulty_percent - base) != Toll.CHOICE_STEP:
		return false
	if run.player_count == 1 and run._toll.sides.get(run.player_index) != signi(_difficulty_percent - base):
		return false
	var before_gate := RoadDensity.START_PERCENT + RoadDensity.automatic_gain(Toll.LAP_INTERVAL)
	return _peak_difficulty == maxi(before_gate, _difficulty_percent)
