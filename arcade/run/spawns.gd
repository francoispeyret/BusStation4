extends "res://arcade/run/controller.gd"
## Placement des motifs, obstacles et bonus. Les tirages de décor restent indépendants.

var _placement_rng := RandomNumberGenerator.new()
var _loot_rng := RandomNumberGenerator.new()
var _loot_ready_z: Dictionary[String, float] = {}
var _rocket_roll_lap := 0
var _recent_patterns := PackedInt32Array()
var _next_road_item_z := 0.0
var _object_id := 0


func reset(start_z: float, completed_laps: int) -> void:
	var run := current_run()
	_placement_rng.seed = run.course_seed ^ 0x7f4a7c15
	_loot_rng.seed = run.course_seed ^ 0x9e3779b9
	_loot_ready_z.clear()
	_rocket_roll_lap = 0
	_object_id = 0
	_recent_patterns.clear()
	_next_road_item_z = start_z + _placement_rng.randf_range(42.0, 65.0)
	run._oil_spills_unlocked = run._bosses_enabled and completed_laps >= SPIDER_BOSS_LAP
	run._objects.clear()
	run._traffic.reset(run.course_seed, start_z)


func share_generators(previous: Run) -> void:
	_placement_rng = previous.spawns._placement_rng
	_loot_rng = previous.spawns._loot_rng
	_loot_ready_z = previous.spawns._loot_ready_z
	_recent_patterns = previous.spawns._recent_patterns


func take_progress(previous: Run) -> void:
	var run := current_run()
	run._oil_spills_unlocked = previous._oil_spills_unlocked
	_next_road_item_z = previous.spawns._next_road_item_z
	_object_id = previous.spawns._object_id


func collected(kind: String, z: float) -> void:
	_loot_ready_z[kind] = z + _loot_cooldown(kind)


func reserve_next_lap(kind: String, marker: int) -> void:
	var next_pickup := Road.z_for_lap(marker + 1) + _loot_cooldown(kind)
	_loot_ready_z[kind] = maxf(_loot_ready_z.get(kind, -INF), next_pickup)


func resume_after_boss() -> void:
	var run := current_run()
	clear_objects()
	_next_road_item_z = run.road_z + _placement_rng.randf_range(42.0, 65.0)


## Michu ou une ancienne sauvegarde peuvent laisser des rangées déjà préparées.
func clear_boss_approach() -> void:
	var run := current_run()
	var limit := run.encounters.road_limit_z()
	if limit == INF:
		return
	# L’annonce de Michu peut survenir pendant le parcours des objets au contact.
	# Filtrer dans une nouvelle liste pour ne pas modifier celle en cours de lecture.
	var ahead := limit - run.road_z
	var before := func(item: Dictionary): return item.get("z") is float and item.z < ahead
	run._objects = run._objects.filter(func(item: Dictionary):
		return item.get("type") in HenSpell.EGGS or before.call(item))
	run._traffic.vehicles = run._traffic.vehicles.filter(before)
	run._traffic.pattern_queue = run._traffic.pattern_queue.filter(func(plan: Dictionary): return plan.z < limit)


func _object_appearance_roll(id: int) -> int:
	var run := current_run()
	return hash(Vector2i(run.course_seed ^ 0x7ae279cb, id))


func loot_lap(z: float) -> int:
	var run := current_run()
	return run.lap_for_road_marker(Road.lap_at_z(run.road_z + z))


func add_object(lane: float, z: float, type: String, properties: Dictionary = {}, allow_clearway := false) -> bool:
	var run := current_run()
	if type in EPIC_SPELLS:
		return false
	_object_id += 1
	# Les ballons tombés pendant le duel ne font pas partie du tirage de la route.
	if type == Surfer.BALL and not run.boss is Surfer and not run._road_loot_unlocked(type, loot_lap(z)):
		return false
	var absolute_z := run.road_z + z
	if type not in HenSpell.EGGS and not run.encounters.is_active() and (absolute_z >= run.encounters.road_limit_z()
			or run.toll_clearway_at(absolute_z) or (not allow_clearway and Road.is_stop_clearway(absolute_z))):
		return false
	var object := {"id": _object_id, "lane": lane, "z": z, "type": type, "passed": false}
	if is_pickup(type):
		object.pickup_type = _pickup_type(properties.get("egg_reward", type))
	object.merge(properties)
	if RoadHazards.DEFINITIONS.has(type):
		var spawn_biome := run.biome_for_lap(Road.lap_at_z(run.road_z + z))
		object.merge(RoadHazards.appearance(type, spawn_biome, _object_appearance_roll(_object_id)))
	var plow = run.bonuses.snowplow_at(absolute_z, lane)
	if plow != null and not object.has("flight"):
		plow.bonuses.record_snowplowed(object, "objects", run.road_z - plow.road_z)
	else:
		run._objects.append(object)
	return true


func add_shoulder_hazard(side: float, z: float, type: String) -> void:
	var run := current_run()
	var shoulder_lane := (run.road_half_width + run.drivable_half_width) * 0.5 / LANE_WIDTH
	add_object(side * shoulder_lane, z, type, {"shoulder": true})


func _ramp_width(width_roll: int) -> int:
	var run := current_run()
	if width_roll < 5:
		return run.lanes.size()
	if width_roll < 15:
		return 3
	return 2 if width_roll < 35 else 1


func add_ramp(z: float, placement: float, width_roll: int) -> void:
	var run := current_run()
	var lane_count := _ramp_width(width_roll)
	if lane_count == 1:
		var last_lane: float = run.lanes.back()
		add_object(placement * (2.0 * last_lane) - last_lane, z, "ramp")
		return
	var first := float(run.lanes.front()) + floorf(placement * (run.lanes.size() - lane_count + 1))
	add_object(first + (lane_count - 1) * 0.5, z, "ramp", {"lane_count": lane_count})


func fill(ahead := 210.0) -> void:
	var run := current_run()
	if run._world_driver != null:
		return
	if run.boss != null:
		if run.boss.active:
			run.boss.fill_road(run)
		return
	_fill_road_items(ahead)


func _fill_road_items(ahead: float) -> void:
	var run := current_run()
	var horizon := minf(run.road_z + ahead, run.encounters.road_limit_z())
	while _next_road_item_z < horizon:
		var spawn_z := _next_road_item_z
		if spawn_z < run.road_z:
			# Reprise après un saut de position, sans remplir la route derrière le bus.
			_next_road_item_z = run.road_z + RoadPatterns.MIN_BREAK_METRES
			continue
		var marker := Road.lap_at_z(spawn_z)
		var gate_z := run.toll_z_at(spawn_z)
		if gate_z != INF and spawn_z > gate_z + Toll.CLEAR_TO \
				and (run.lap_for_road_marker(marker) > run.lap or (run._toll != null and run._toll.marker == marker and not run._toll.paid)):
			return # Le choix au péage fixe la difficulté de la prochaine séquence.
		var metres := Road.metres_at_z(spawn_z)
		var median := Median.start_metres(run, marker)
		if metres >= median - RoadPatterns.MIN_BREAK_METRES and metres < median + Median.LENGTH:
			_fill_median(median)
			_next_road_item_z = Road.z_at_distance(median + Median.LENGTH + RoadPatterns.MIN_BREAK_METRES)
			continue
		var percent := run.difficulty_at(spawn_z)
		var gap := RoadDensity.gaps(percent).x
		var opening := marker == 1 and spawn_z < 80.0 and _recent_patterns.is_empty()
		var cones := 0 if opening else RoadPatterns.cone_rows(_placement_rng, percent)
		var start := metres + (RoadPatterns.CONE_OFFSET if cones >= 1 else 0.0)
		var before_gate := gate_z != INF and spawn_z <= gate_z + Toll.CLEAR_TO
		var limit := gate_z + Toll.CLEAR_FROM if before_gate else Road.stop_z(marker) - Road.STOP_CLEAR_BEFORE
		var limit_metres := Road.metres_at_z(limit)
		var before_median := metres < median and median < limit_metres
		if before_median:
			# Laisser l'élan du dernier véhicule et le choix de la branche hors du motif.
			limit_metres = median - RoadPatterns.MIN_BREAK_METRES
		var index: int
		var layout: PackedStringArray
		var offsets: PackedFloat64Array
		var end: float
		# Essayer des séquences plus courtes avant le quai, le péage ou la bifurcation.
		for attempt in 6:
			index = RoadPatterns.pick(_placement_rng, percent, _recent_patterns, opening)
			layout = RoadPatterns.rows(index, run.lanes.size() == 5, _placement_rng.randi() % 2 == 1)
			offsets = RoadPatterns.offsets(layout, gap)
			end = start + offsets[-1] + (RoadPatterns.CONE_OFFSET if cones == 2 else 0.0)
			if "^" in layout[-1]:
				end = start + offsets[-1] + RoadPatterns.JUMP_TARGET_METRES
			if end < limit_metres:
				break
		if end >= limit_metres:
			if before_gate:
				_next_road_item_z = gate_z + Toll.CLEAR_TO + 8.0
			else:
				_fill_approach(start, limit_metres, marker, percent, cones)
				_next_road_item_z = Road.z_at_distance(median) if before_median else Road.z_for_lap(marker + 1) + 38.0
			continue
		if opening:
			# D’abord les cônes et les cartons. Pas de circulation pendant cette mise en jambes.
			run._traffic._next_spawn = Road.z_at_distance(end)
		_recent_patterns.append(index)
		if _recent_patterns.size() > RoadPatterns.HISTORY:
			_recent_patterns.remove_at(0)
		place_pattern(layout, offsets, start, marker, cones, RoadPatterns.CATALOG[index].rank == 1)
		var pause := maxf(RoadPatterns.MIN_BREAK_METRES, gap * 2.15) + _placement_rng.randf_range(0.0, 3.0)
		_next_road_item_z = Road.z_at_distance(end + pause)


# Quand un motif entier ne tient plus, compléter le tronçon avant le quai ou le terre-plein.
func _fill_approach(metres: float, limit: float, marker: int, percent: int, cones: int) -> void:
	var run := current_run()
	# Les grands barrages laissent parfois plus de 200 m sans motif. Réserver la
	# prise d’élan, l’obstacle à franchir et toute la pause qui suit la réception.
	if percent >= 100:
		var jump := RoadPatterns.SHORT_JUMP
		var rows: PackedStringArray = (jump.coop if run.lanes.size() == 5 else jump.solo).split(" ")
		var offsets := RoadPatterns.offsets(rows, RoadDensity.gaps(percent).x)
		var resume := metres + offsets[-1] + RoadPatterns.JUMP_TARGET_METRES + RoadPatterns.MIN_BREAK_METRES
		if resume < limit:
			if _placement_rng.randi() % 2:
				RoadPatterns.mirror_rows(rows)
			place_pattern(rows, offsets, metres, marker, cones)
			metres = resume
	while metres < limit - RoadHazards.CONTACT_RANGE:
		var row := "-".repeat(run.lanes.size())
		row[_placement_rng.randi_range(0, run.lanes.size() - 1)] = "X"
		add_pattern_row(row, Road.z_at_distance(metres) - run.road_z, marker)
		metres += _placement_rng.randf_range(RoadPatterns.MIN_TURN_METRES, 38.0)


func _fill_median(start: float) -> void:
	var run := current_run()
	var solo := run.lanes == LANES
	# En solo, tirer le côté et la voie ensemble pour conserver la suite du parcours.
	var layout := _placement_rng.randi()
	var first_side := -1.0 if layout % 2 == 0 else 1.0
	var lane_roll := layout >> 1 if solo else _placement_rng.randi()
	var bonus_lane := 2.0 if lane_roll % 2 == 0 else 1.0
	# Les deux rangées alternent bonus et obstacle, hors des raccords.
	# La voie du bonus reste libre sur toute la longueur de chaque branche.
	var inset := Median.TRANSITION + RoadHazards.CONTACT_RANGE
	for i in 2:
		var offset := inset if i == 0 else Median.LENGTH - inset
		var z := Road.z_at_distance(start + offset) - run.road_z
		if z < 0.0:
			continue
		var side := first_side if i == 0 else -first_side
		var factor := Median.shape(offset)
		_add_path_loot(Median.lane(side * bonus_lane, factor), z)
		# Les cônes et cartons du solo restent franchissables sans perdre de cœur.
		var hazard: String
		if solo:
			hazard = RoadHazards.DELIVERY_BOX if run._road_items and _placement_rng.randi() % 2 == 0 else "cone"
		else:
			hazard = "barrier" if _placement_rng.randi() % 2 == 0 else "pothole"
		add_object(Median.lane(-side * (3.0 - bonus_lane), factor), z, hazard, {"narrow": true})


func place_pattern(layout: PackedStringArray, offsets: PackedFloat64Array, start: float, marker: int,
		cones: int, gentle := false) -> void:
	var run := current_run()
	var jump_lane := -1
	for i in layout.size():
		var metres := start + offsets[i]
		var row := RoadPatterns.vary(layout[i], _placement_rng, gentle) if run._road_items else layout[i]
		if jump_lane >= 0:
			# Libérer la réception et éviter les bonus impossibles à ramasser en vol.
			row = row.replace("+", "-").replace("S", "-")
			row[jump_lane] = "-"
			jump_lane = -1
		if "^" in row:
			var previous := layout[i - 1] if i > 0 else (".-.-." if run.lanes.size() == 5 else ".-.")
			jump_lane = RoadPatterns.jump_lane(row, previous, _placement_rng)
		var z := Road.z_at_distance(metres) - run.road_z
		add_pattern_row(row, z, marker, cones, gentle, jump_lane)
		if jump_lane >= 0:
			var target_z := Road.z_at_distance(metres + RoadPatterns.JUMP_TARGET_METRES) - run.road_z
			var obstacle := "oil" if gentle else ("barrier" if _placement_rng.randi() % 2 else "pothole")
			add_object(run.lanes[jump_lane], target_z, obstacle)
		if cones >= 1 and run._road_items:
			# Les passages extérieurs restent praticables, mais sortir de la route coûte plus cher.
			var edge := "barrier" if cones == 1 else "rockfall"
			if row[0] in RoadPatterns.PATH:
				add_shoulder_hazard(-1.0, z, edge)
			if row[-1] in RoadPatterns.PATH:
				add_shoulder_hazard(1.0, z, edge)


func _add_pattern_cones(obstacles: PackedStringArray, metres: float) -> void:
	var run := current_run()
	var z := Road.z_at_distance(metres) - run.road_z
	for i in run.lanes.size():
		if not obstacles[i + 1].is_empty():
			add_object(run.lanes[i], z, "cone")


# Résoudre les cases variables avant de compter les voies réellement praticables.
func _pattern_obstacles(row: String, z: float, marker: int, gentle: bool) -> PackedStringArray:
	var run := current_run()
	var obstacles := PackedStringArray()
	obstacles.resize(row.length() + 2)
	var animal := -1
	for i in row.length():
		var cell := row[i]
		if cell in RoadPatterns.SHOULDER:
			if run._road_items:
				obstacles[0 if i == 0 else -1] = RoadPatterns.SHOULDER[cell]
		elif cell in RoadPatterns.FIXED:
			var kind: String = RoadPatterns.FIXED[cell]
			if not run._road_items and kind not in HAZARDS:
				kind = "cone" if cell == "c" else "pothole"
			obstacles[i + 1] = kind
		elif cell in "XFA":
			var kind := pattern_hazard(z, marker, cell)
			if RoadHazards.DEFINITIONS.get(kind, {}).get("bumper", false):
				if animal >= 0:
					continue
				animal = i + 1
			obstacles[i + 1] = kind
	if animal >= 0:
		RoadPatterns.flank_bumper(obstacles, row, animal, _placement_rng, gentle)
	return obstacles


func add_pattern_row(row: String, z: float, marker: int, cones := 0, gentle := false, jump_lane := -1) -> void:
	var run := current_run()
	var obstacles := _pattern_obstacles(row, z, marker, gentle)
	var blockade := RoadPatterns.path(row).is_empty()
	if blockade:
		var edge := "broken_bus" if row == "B".repeat(row.length()) else "rockfall"
		obstacles[0] = edge
		obstacles[-1] = edge
		run._traffic.block_road(run.road_z, z)
	var free := run.lanes.size()
	for i in row.length():
		if row[i] in "Vv" or RoadHazards.blocks_lane(obstacles[i + 1]):
			free -= 1
	var narrow := free <= (2 if run.lanes.size() == 5 else 1)
	var metres := Road.metres_at_z(run.road_z + z) if cones > 0 else 0.0
	if cones >= 1:
		_add_pattern_cones(obstacles, metres - RoadPatterns.CONE_OFFSET)
	for i in row.length():
		var lane: float = run.lanes[i]
		var cell := row[i]
		var kind := obstacles[i + 1]
		if not kind.is_empty():
			# Les grands arbres de profil demandent une case de réserve côté intérieur.
			var wide := (i == 0 and row[1] == ".") or (i == row.length() - 1 and row[-2] == ".")
			_add_pattern_hazard(lane, z, kind, wide, narrow, blockade)
		elif cell in "Vv":
			if run._road_items:
				run._traffic.plan_pattern_vehicle(lane, run.road_z + z, -1 if cell == "V" else 1)
		elif cell in RoadPatterns.SUPPLIES and run._road_items:
			# Ces sorts font partie du défi, hors tirage et recharge du butin ordinaire.
			var supply: String = RoadPatterns.SUPPLIES[cell]
			var properties := {"supply": true, "narrow": true}
			if row.find(cell) == i:
				properties.warning = "blockade_" + supply
			add_object(lane, z, supply, properties)
		elif cell == "+":
			_add_path_loot(lane, z)
		elif cell == "S" and run._road_items:
			# Effet immédiat, sans prendre la place du sort de barrage sur le toit.
			add_loot(lane, z, ["spring", "super_spring"])
		elif cell in "^=" or (cell == "R" and run._road_items):
			_add_pattern_gate(jump_lane if jump_lane >= 0 else i, z, cell)
	if not obstacles[0].is_empty():
		add_shoulder_hazard(-1.0, z, obstacles[0])
	if not obstacles[-1].is_empty():
		add_shoulder_hazard(1.0, z, obstacles[-1])
	if cones == 2:
		_add_pattern_cones(obstacles, metres + RoadPatterns.CONE_OFFSET)


# La voie indiquée reste incluse lorsque le tremplin ou le radar s’élargit.
func _add_pattern_gate(index: int, z: float, cell: String) -> void:
	var run := current_run()
	var ramp := cell == "^" or not run._road_items
	var width := 1
	if run._road_items and cell != "R":
		width = _ramp_width(_placement_rng.randi_range(0, 99)) if ramp else _placement_rng.randi_range(1, run.lanes.size())
	var first := _placement_rng.randi_range(maxi(0, index - width + 1), mini(index, run.lanes.size() - width))
	var properties := {"lane_count": width}
	if not ramp:
		properties.speed_limit = RADAR_LIMITS[_placement_rng.randi_range(0, RADAR_LIMITS.size() - 1)]
	add_object(run.lanes[first] + (width - 1) * 0.5, z, "ramp" if ramp else "radar", properties)


func _add_pattern_hazard(lane: float, z: float, kind: String, wide: bool, narrow: bool, blockade: bool) -> void:
	var run := current_run()
	if not wide and kind in RoadHazards.TREES:
		var yaw := RoadHazards.orientation(kind, _object_appearance_roll(_object_id + 1))
		var spacing := LANE_WIDTH * cos(atan(road_slope(run.road_z + z)))
		if RoadHazards.lateral_half_span(kind, yaw) + BUS_HALF_WIDTH + 0.16 >= spacing:
			# Conserver la voie adjacente et ne pas décaler les tirages suivants.
			kind = "branch"
	var properties := {"narrow": narrow or (wide and kind in RoadHazards.TREES)}
	if blockade and lane == 0.0:
		properties.blockade = true # Un seul repère pour les véhicules à venir.
	add_object(lane, z, kind, properties)


func pattern_hazard(z: float, marker: int, cell: String) -> String:
	var run := current_run()
	if run._road_items:
		if cell != "X":
			return RoadHazards.themed(run.biome_for_lap(marker), _placement_rng.randi(), cell == "A")
		var roll := _placement_rng.randi_range(0, RARE_HAZARD_ROLLS - 1)
		if run.road_z + z >= 250.0:
			# Seules les cases X, plus rares que les obstacles fixes, portent ces effets.
			if roll < 2 * RARE_HAZARDS.size():
				var kind: String = RARE_HAZARDS[roll % RARE_HAZARDS.size()]
				if run._road_loot_unlocked(kind, run.lap_for_road_marker(marker)):
					return kind
			if roll == 2 * RARE_HAZARDS.size() and run._oil_spills_unlocked:
				return OIL_SPILL
		if roll >= RARE_HAZARD_ROLLS - 5:
			return "rockfall"
		if roll >= 8:
			return RoadHazards.pick(run.biome_for_lap(marker), _placement_rng.randi())
	return HAZARDS[_placement_rng.randi_range(0, HAZARDS.size() - 1)]


func _add_path_loot(lane: float, z: float) -> void:
	if current_run()._road_items:
		add_loot(lane, z)
	else:
		add_loot(lane, z, BASIC_LOOT)


func add_loot(lane: float, z: float, allowed_loot: Array[String] = []) -> void:
	var run := current_run()
	if not run.encounters.is_active() and Road.is_stop_clearway(run.road_z + z):
		return
	var kind := roll_loot(z, allowed_loot)
	if not kind.is_empty():
		add_object(lane, z, kind)


func roll_loot(z: float, allowed_loot: Array[String] = []) -> String:
	var run := current_run()
	var spawn_z := run.road_z + z
	var level := loot_lap(z)
	var nearby := {}
	# Les objets préchargés réservent assez de place pour un éventuel ramassage.
	for object in run.objects:
		var kind: String = object.type
		if LOOT_WEIGHTS.has(kind) and not object.passed \
				and absf(z - float(object.z)) < _loot_cooldown(kind) + 2.0 * LOOT_CONTACT_MARGIN:
			nearby[kind] = true
	var eligible: Array[String] = []
	var total_weight := 0
	for kind: String in LOOT_WEIGHTS:
		if not allowed_loot.is_empty() and kind not in allowed_loot:
			continue
		if nearby.has(kind) or spawn_z - LOOT_CONTACT_MARGIN < _loot_ready_z.get(kind, -INF):
			continue
		if not run._road_loot_unlocked(kind, level):
			continue
		eligible.append(kind)
		total_weight += int(LOOT_WEIGHTS[kind])
	if total_weight == 0:
		return ""
	var roll := _loot_rng.randi_range(1, total_weight)
	# Une chance supplémentaire sur vingt au premier emplacement admissible
	# du tour. Son tirage indépendant conserve les suites aléatoires de la route.
	if run.talent_ranks.get("rocket", 0) and "rocket" in eligible:
		if level > _rocket_roll_lap:
			_rocket_roll_lap = level
			if hash(Vector2i(run.course_seed, level)) % 20 == 0:
				return "rocket"
	for kind in eligible:
		roll -= int(LOOT_WEIGHTS[kind])
		if roll <= 0:
			return kind
	return ""


func clear_objects() -> void:
	var run := current_run()
	# Les transitions de boss contournent la purge habituelle derrière les bus.
	run._traffic.pattern_queue.clear()
	run.objects.clear()
	run.contacts._passed_objects.clear()
	var partner = run.teammate()
	if partner != null:
		partner.contacts._passed_objects.clear()


func valid() -> bool:
	var run := current_run()
	for item in run._objects:
		if item.get("type") in HenSpell.EGGS:
			if not HenSpell.valid(run, item):
				return false
		elif item.has("flight") or item.has("egg_reward"):
			return false
	if _rocket_roll_lap < 0 or _recent_patterns.size() > RoadPatterns.HISTORY:
		return false
	for index in _recent_patterns:
		if index < 0 or index >= RoadPatterns.CATALOG.size():
			return false
	for plan in run._traffic.pattern_queue:
		if not plan.get("z") is float or not is_finite(plan.z) or not plan.get("lane") is float \
				or absf(plan.lane) != run.lanes.back() or not plan.get("direction") is int or plan.direction not in [-1, 1]:
			return false
	return true
