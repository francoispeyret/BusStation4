extends "res://arcade/run/rules.gd"
## Simulation de l'arcade BS3. L'appelant fournit les commandes et le temps écoulé.
## Les distances et les dimensions sont en mètres, speed est en km/h et lane_x en voies.

signal event_happened(kind: String, points: int)
signal radar_speeding(lane: float, absolute_z: float)

#region Contrôleurs et état de course
# Chaque contrôleur conserve ses propres compteurs. Seul Run ordonne les étapes.
var route := preload("res://arcade/run/route.gd").new(self)
var encounters := preload("res://arcade/run/encounters.gd").new(self)
var stops := preload("res://arcade/run/stops.gd").new(self)
var motion := preload("res://arcade/run/motion.gd").new(self)
var cinematics := preload("res://arcade/run/cinematics.gd").new(self)
var driving := preload("res://arcade/run/driving.gd").new(self)
var spawns := preload("res://arcade/run/spawns.gd").new(self)
var contacts := preload("res://arcade/run/contacts.gd").new(self)
var damage := preload("res://arcade/run/damage.gd").new(self)
var spells := preload("res://arcade/run/spells.gd").new(self)
var bonuses := preload("res://arcade/run/bonuses.gd").new(self)
var transport := preload("res://arcade/run/transport.gd").new(self)
var magnet := preload("res://arcade/run/magnet.gd").new(self)
var jumps := preload("res://arcade/run/jumps.gd").new(self)
var scoring := preload("res://arcade/run/scoring.gd").new(self)


# Position, commandes et état mécanique du bus.
var road_z := 0.0
var lane_x := 0.0
var depth_offset := 0.0
var world_heading := 0.0
var heading := 0.0
var steer := 0.0
var guidance_enabled := false
var dodging: bool:
	get: return motion._dodge_lanes != 0.0
var shoulder_contact := 0.0
var rear_wheels: Array[Dictionary] = [{"side": -1.0}, {"side": 1.0}]
var impacts: Array[Dictionary] = []
var tire_tracks := TireTracks.new()
var hit := 0.0
var speed := INITIAL_TARGET_SPEED
var target_speed := INITIAL_TARGET_SPEED
var gear := 4
var rpm := 2810

# Temps et progression individuelle.
var distance := 0.0
var time := 0.0
# Le benchmark dispose d'une horloge d'éclairage indépendante de ses effets.
var lighting_time_override := -1.0
var health := MAX_HEALTH
var score := 0
var combo_hundredths := BASE_COMBO_HUNDREDTHS

# Parcours commun. Le pilote de la route peut changer en coop.
var lap := 1
var lap_progress := 0.0
var difficulty_percent: int:
	get: return world_driver().route._difficulty_percent
var peak_difficulty: int:
	get: return world_driver().route._peak_difficulty
var speedrun_ms: int:
	get: return world_driver().scoring._speedrun_ms
var toll: Toll:
	get: return world_driver()._toll
var biome: String = BIOMES[0]
var period: String:
	get:
		if is_clear_night():
			return PERIODS.back()
		var cycle_time := fposmod(lighting_time(), LIGHT_CYCLE_SECONDS)
		return PERIODS[LIGHT_PERIOD_STARTS.bsearch(cycle_time, false) - 1]

# Combats et mode de test.
var boss: BossEncounter:
	get: return world_driver()._boss
	set(value): _boss = value
var defeated_boss: BossEncounter:
	get: return world_driver()._defeated_boss
	set(value): _defeated_boss = value
var michu_lap: int:
	get: return world_driver().encounters._michu_lap
var debug_boss_lap := 0
var debug_giant_id := ""

# Contenu de la route exprimé dans le repère du bus.
var objects: Array[Dictionary]:
	get: return _local_road_items(world_driver()._objects)
var _traffic := Traffic.new()
var traffic: Array[Dictionary]:
	get: return _local_road_items(world_driver()._traffic.vehicles)

# Configuration des voies et des joueurs.
var lanes := LANES
var road_half_width := Road.ROAD_HALF_WIDTH
var drivable_half_width := Road.DRIVABLE_HALF_WIDTH
var stop_lane := Road.STOP_LANE
var player_index := 0
var player_count := 1
var coach_contact_size := 2.0 * Vector2(BUS_HALF_WIDTH, BUS_HALF_LENGTH)

# Identité de la partie et progression de carrière.
var finished := false
var endless := false
var finale_difficulty := 0
var sequence := 0
# Les transitions de boss changent la séquence mais conservent le même parcours.
var route_sequence := 0
# Identité du parcours coop, indépendante du bus qui porte la simulation.
var shared_route: RefCounted
var course_seed := 0
var career := false
var coop_talents := false
var quests := Career.new()
var powers := PowerUnlocks.new()
var talent_ranks := {}
var scenic := false

# Phases de conduite, cinématiques et arrêts au quai.
var phase := "driving"
var intro_progress := 1.0
var stop_progress := 0.0
var crash_progress := 0.0
var crash_side := 1.0
var crash_entry_height := 0.0
var braking := false
var passengers := Passengers.new()
var served_stop_lap := 0
var boarding_progress: float:
	get:
		if passengers.marker != road_lap():
			return 0.0
		return passengers.boarded / passengers.entering.size()

# Sauts, figures et récompenses AIRSTYLE.
var jump_height := 0.0
var jump_progress: float:
	get: return jumps._jump_progress
var jump_scale: float:
	get: return jumps._jump_scale
var can_spin: bool:
	get: return spin_axis == Vector3.ZERO and jumps.airtime_left() >= MIN_SPIN_SECONDS
var spin_axis := Vector3.ZERO
var spin_angle := 0.0
var spin_points := 0
var airstyle_count := 0
var airstyle_figures := 0
var airstyle_reward := ""
var airstyle_rarity := ""
var airstyle_pending: Array[String] = []

# Propulsion et protections.
var boost := 0.0
var rocket_remaining := 0.0
var rocket_grace := 0.0
var cinematic_protection := 0.0
var shield_active := false
var spring_ready := false
var super_shield_charges := 0
var super_spring_charges := 0
var active_bonus := ""
var bonus_remaining := 0.0

# Le toit ne contient que les charges disponibles. Chaque effet suit sa propre durée.
var spell_queue: Array[String] = []
var spell_completed := 0
var balloon_elapsed: float:
	get: return time - jumps._balloon_started if jumps._balloon_started >= 0.0 else -1.0
var attack_spells: Array[AttackSpell] = []
var attack_spell: AttackSpell:
	get: return null if attack_spells.is_empty() else attack_spells.back()
var epics: Dictionary[String, Dictionary] = {}
var epic: Dictionary:
	get: return {} if epics.is_empty() else epics.values().back()

# Effets des contacts et déplacements spéciaux.
var hypnosis_distance_remaining: float:
	get: return maxf(0.0, _hypnosis_end_distance - distance)
var bumper_health := 0.0
var last_damage_to_hearts := 0.0
var last_damage_to_bumper := 0.0
var snowplow: Dictionary = {}
var alien_ride: Dictionary:
	get:
		var ride := _current_ride()
		return ride.pose if ride != null else {}
var slip := 0.0
var flat := false

# État interne partagé par plusieurs contrôleurs.
var _road_items := true
var _bosses_enabled := true
var _oil_spills_unlocked := false
var _toll: Toll
var _alien_transport: AlienRide
var _phase_time := 0.0
var _stop_speed := 0.0
var _stop_rpm := 0
var _brake_held := false
var _advance_held := false
var _hypnosis_end_distance := 0.0
var _stop_sign_remaining := 0.0
var _stop_sign_entry_speed := 0.0
var _boss: BossEncounter
var _defeated_boss: BossEncounter
var _objects: Array[Dictionary] = []
var _lighting_time_offset := 0.0
var _debug_lighting_boss: BossEncounter
var _world_driver: WeakRef
var _teammate: WeakRef


#endregion

#region Configuration, horloge et repères des deux bus
func _init(with_road_items := true, with_bosses := true, wide_road := false) -> void:
	_road_items = with_road_items
	_bosses_enabled = with_bosses
	if wide_road:
		motion._max_depth_offset = MAX_DEPTH_OFFSET
		lanes = COOP_LANES
		road_half_width += LANE_WIDTH
		drivable_half_width += LANE_WIDTH
		stop_lane += 1.0


func world_driver():
	if _world_driver != null:
		var driver = _world_driver.get_ref()
		if driver != null:
			return driver
	return self


func lighting_time() -> float:
	var driver = world_driver()
	if driver != self:
		return driver.lighting_time()
	if scenic:
		return Road.progress_at(course_z()) * LIGHT_CYCLE_SECONDS / BIOMES.size()
	return lighting_time_override if lighting_time_override >= 0.0 else time + _lighting_time_offset


func lighting_hour() -> float:
	var phase := CLEAR_NIGHT_PHASE if is_clear_night() else lighting_phase()
	return fposmod(12.0 + (phase - LIGHT_NOON_PHASE) * LIGHT_DAY_HOURS / LIGHT_PHASES, LIGHT_DAY_HOURS)


func set_lighting_hour(hour: float) -> void:
	var driver = world_driver()
	var seconds_from_noon := (clampf(hour, 0.0, LIGHT_DAY_HOURS) - 12.0) * LIGHT_CYCLE_SECONDS / LIGHT_DAY_HOURS
	var within_cycle := fposmod(LIGHT_NOON_SECONDS + seconds_from_noon, LIGHT_CYCLE_SECONDS)
	var clock: float = driver.lighting_cycle() * LIGHT_CYCLE_SECONDS + within_cycle
	driver.lighting_time_override = -1.0
	driver._lighting_time_offset = clock - driver.time
	driver._debug_lighting_boss = driver._boss if driver._boss is Spider else null


func lighting_phase() -> float:
	return fposmod(lighting_time(), LIGHT_CYCLE_SECONDS) * LIGHT_PHASES / LIGHT_CYCLE_SECONDS


func lighting_cycle() -> int:
	return floori(lighting_time() / LIGHT_CYCLE_SECONDS)


func teammate():
	return null if _teammate == null else _teammate.get_ref()


func shared_rocket_active() -> bool:
	if world_driver()._stop_sign_remaining > 0.0:
		return false
	var partner = teammate()
	return rocket_remaining > 0.0 or (partner != null and partner.phase == "driving"
		and partner.health > 0.0 and partner.rocket_remaining > 0.0)


func boss_relative_z(z: float) -> float:
	return z + (float(world_driver().road_z) - road_z)


func contact_drivers() -> Array:
	var partner = teammate()
	return [self] if partner == null or partner.health <= 0.0 or partner.finished else [self, partner]


func _local_road_items(items: Array[Dictionary]) -> Array[Dictionary]:
	if _world_driver == null:
		return items
	var delta := boss_relative_z(0.0)
	var local: Array[Dictionary] = []
	var rear_z := course_z() - Road.REAR_VISIBILITY_METRES
	for item in items:
		var z: float = item.z + delta
		if road_z + z < rear_z or z > 245.0 or item.get("collected", false):
			continue
		var copy := item.duplicate()
		copy.z = z
		local.append(copy)
	return local


func _share_road_generators(previous) -> void:
	spawns.share_generators(previous)
	route.share_landscapes(previous)


func _shift_road_items(delta: float) -> void:
	# Les objets et le trafic sont relatifs au pilote, les apparitions à venir sont absolues.
	for items in [_objects, _traffic.vehicles]:
		for item in items:
			item.z += delta


func _take_shared_road(previous) -> void:
	driving.reset_contact()
	_lighting_time_offset = previous.lighting_time() - time
	_debug_lighting_boss = previous._debug_lighting_boss
	# Les objets restent dans le même monde lorsque le bus qui fixe son origine change.
	var delta: float = previous.road_z - road_z
	if previous._alien_transport != null and not previous.alien_transport_active():
		_alien_transport = previous._alien_transport
		_alien_transport.rebase_departure(-delta)
		previous._alien_transport = null
	_objects = previous._objects
	for item in _objects:
		if item.has("flight"):
			item.flight.start += time - previous.time
	_traffic = previous._traffic
	_shift_road_items(delta)
	var empty_objects: Array[Dictionary] = []
	previous._objects = empty_objects
	previous._traffic = Traffic.new()
	# Garder aussi la réserve du partenaire déterministe pour les sauvegardes.
	previous._traffic.reset(course_seed)
	contacts._random_state = previous.contacts._random_state
	_share_road_generators(previous)
	route.take_progress(previous)
	scoring.inherit_records(previous)
	encounters.take_schedule(previous)
	spawns.take_progress(previous)
	_boss = previous._boss
	_defeated_boss = previous._defeated_boss
	if _boss != null:
		_boss.rebase(delta)
	if _defeated_boss != null:
		_defeated_boss.rebase(delta)
	previous._boss = null
	previous._defeated_boss = null
	_world_driver = null
	previous._world_driver = weakref(self)
	_invalidate_route(previous.shared_route)
	previous._invalidate_route()


func _invalidate_route(inherited_route: RefCounted = null) -> void:
	sequence += 1
	route_sequence = sequence
	if player_count > 1:
		shared_route = inherited_route if inherited_route != null else RefCounted.new()


func course_z() -> float:
	return road_z if depth_offset == 0.0 else Road.z_at_distance(Road.metres_at_z(road_z) - depth_offset)


## Les sections de décor et les quais suivent les bornes physiques, espacées d'un kilomètre.
func road_lap() -> int:
	return Road.lap_at_z(course_z())


func _road_z_at_course(reference_z: float) -> float:
	return reference_z if depth_offset == 0.0 else Road.z_at_distance(Road.metres_at_z(reference_z) + depth_offset)


#endregion

#region Départ, redémarrage et fin de partie
func start(seed_value: int, cinematic := false, start_lane := 0.0, lighting_start := LIGHT_NOON_SECONDS,
		ranks: Variant = null, completed_quests := {}, unlocked_powers: Array[String] = []) -> void:
	_reset_start(seed_value, cinematic, start_lane, lighting_start, 0)
	powers.inherited.assign(unlocked_powers)
	# Les deux bus profitent des talents, seule la carrière solo suit les objectifs.
	if ranks is Dictionary and Talents.valid_ranks(ranks):
		talent_ranks.assign(ranks)
		coop_talents = player_count == 2
		career = player_count == 1
		if career:
			quests.begin(completed_quests, score)
	if _bosses_enabled:
		give_stage_power(1)
	spawns.fill()


## En rejouant, le pilote peut essayer les trois ULTRA sans attendre un
## tirage AIRSTYLE. Les nouveaux acquis deviennent utilisables après la finale.
func give_stage_power(level: int) -> void:
	var giant := Giants.for_level(level)
	if giant.is_empty():
		return
	var kind := "ultra_" + str(giant.id)
	if kind not in powers.inherited:
		if level == 1:
			kind = "alien" if "alien" in powers.inherited else ""
		elif level == TAXI_BOSS_LAP + 1:
			kind = "rocket"
		elif level == SNOWPLOW_BOSS_LAP + 1 and "snowplow" in powers.victories:
			kind = "snowflake"
		else:
			return
	if not kind.is_empty() and store_spell(kind) and level > 1:
		scoring.record(kind)


## Les péages de la route infinie ne changent jamais les gains de la finale.
func earned_powers() -> Array[String]:
	return powers.earned(finale_difficulty)


func can_continue_endless() -> bool:
	var partner = teammate()
	return _world_driver == null and finished and not endless and health > 0.0 \
		and (partner == null or partner.finished) and debug_boss_lap == 0 \
		and lap == ALIEN_BOSS_LAP and defeated_boss != null and defeated_boss.id == "alien" \
		and finale_difficulty in FINALE_DIFFICULTIES and Career.BOSSES.all(powers.victories.has)


func continue_endless() -> bool:
	if not can_continue_endless():
		return false
	# Les deux bus partagent le même tirage et les mêmes acquis, même en LAN.
	for kind in earned_powers():
		if kind not in powers.inherited:
			powers.inherited.append(kind)
	_resume_endless()
	var partner = teammate()
	if partner != null:
		partner._resume_endless()
	spawns.resume_after_boss()
	spawns.fill()
	return true


func _resume_endless() -> void:
	var driver = world_driver()
	if health <= 0.0:
		# Le partenaire éliminé revient de l’autre côté du bus encore en jeu.
		depth_offset = driver.depth_offset
		road_z = driver.road_z
		lane_x = -1.0 if driver.lane_x > 0.0 else 1.0
		world_heading = atan(road_slope(road_z))
		heading = 0.0
		steer = 0.0
		tire_tracks.reset()
		reset_coach()
	else:
		# Comme après le taxi, les protections encore présentes restent à bord.
		finished = false
		flat = false
	endless = true
	defeated_boss = null
	lap = driver.lap
	biome = driver.biome
	lap_progress = fmod(Road.progress_at(course_z()), 1.0)
	_phase_time = 0.0
	stop_progress = 0.0
	crash_progress = 0.0
	crash_entry_height = 0.0
	health = MAX_HEALTH
	speed = 0.0
	target_speed = maxf(driver.target_speed, INITIAL_TARGET_SPEED)
	gear = 1
	rpm = 850
	driving.reset_contact()
	motion.update_wheel_contact()
	cinematics.resume_driving()
	release_controls()
	give_stage_power(1)
	sequence += 1


func start_scenic(seed_value: int) -> void:
	_reset_start(seed_value, false, lanes.back(), 0.0, 0)
	scenic = true
	target_speed = SCENIC_CRUISE_SPEED
	speed = target_speed
	motion.update_drive_engine()


func start_level_test(completed_laps: int, seed_value: int) -> void:
	_reset_start(seed_value, false, 0.0, LIGHT_NOON_SECONDS, clampi(completed_laps, 0, MAX_LEVEL_TEST_LAPS))
	restore_past_bosses(lap - 1)
	var encounter := encounters.for_lap(lap)
	if encounter != null:
		encounters.queue_boss(encounter)
		encounters.start_pending()
	if boss == null:
		spawns.fill()


func _reset_start(seed_value: int, cinematic: bool, start_lane: float, lighting_start: float,
	completed_laps: int, start_offset := 0.0) -> void:
	_invalidate_route()
	course_seed = seed_value & 0xffffffff
	career = false
	coop_talents = false
	quests = Career.new()
	powers = PowerUnlocks.new()
	endless = false
	finale_difficulty = 0
	talent_ranks = {}
	scenic = false
	boss = null
	defeated_boss = null
	debug_boss_lap = 0
	debug_giant_id = ""
	phase = "starting" if cinematic else "driving"
	intro_progress = 0.0 if cinematic else 1.0
	stop_progress = 0.0
	crash_progress = 0.0
	crash_side = 1.0
	crash_entry_height = 0.0
	_phase_time = 0.0
	time = 0.0
	distance = 0.0
	lighting_time_override = -1.0
	_lighting_time_offset = lighting_start
	_debug_lighting_boss = null

	# Les objets se placent par rapport au départ réel, même pendant l’élan initial.
	var start_z := Road.z_at_distance(completed_laps * Road.LAP_METRES + start_offset)
	road_z = start_z - INITIAL_TARGET_SPEED * (INTRO_SECONDS - LAUNCH_WAIT) / 7.2 if cinematic else start_z
	passengers = Passengers.new()
	served_stop_lap = 0
	health = MAX_HEALTH
	last_damage_to_hearts = 0.0
	last_damage_to_bumper = 0.0
	contacts._random_state = course_seed
	driving.reset_contact()
	encounters.reset_infractions()
	reset_coach()
	route.reset(completed_laps, start_offset)
	spawns.reset(start_z, completed_laps)
	scoring.reset(cinematic)
	jumps.reset_for_start()
	motion.reset(start_lane, cinematic)


## État commun au départ et au retour au quai. Le retour conserve le score,
## les tirages, les talents et la progression du joueur éliminé.
func reset_coach() -> void:
	finished = false
	hit = 0.0
	impacts.clear()
	flat = false
	slip = 0.0
	_hypnosis_end_distance = 0.0
	_stop_sign_remaining = 0.0
	_stop_sign_entry_speed = 0.0
	_alien_transport = null
	_brake_held = false
	_advance_held = false
	contacts._passed_objects.clear()
	encounters.clear_pending()
	bonuses.reset()
	spells.clear()
	jumps.reset()


func start_boss_debug(boss_lap: int, seed_value: int) -> bool:
	var encounter: Script = debug_bosses().get(boss_lap)
	if encounter == null:
		return false
	start(seed_value)
	debug_boss_lap = boss_lap
	lap = boss_lap
	route.set_lap_difficulty()
	road_z = Road.z_for_lap(lap)
	world_heading = atan(road_slope(road_z))
	motion.update_wheel_contact()
	# Initialise les destinations précédentes avant de prolonger le biome du combat.
	biome_for_lap(lap)
	encounters.begin(encounter)
	return true


func start_giant_debug(id: String, seed_value: int) -> bool:
	var giant := Giants.find(id)
	if giant.is_empty():
		return false
	# Même approche que dans la course, avec le trafic et les objets initialisés à cette position.
	_reset_start(seed_value, false, 0.0, LIGHT_NOON_SECONDS, Giants.FIRST_LAP - 1, 275.0)
	debug_giant_id = id
	biome = giant.biome
	set_lighting_hour(giant.get("preview_hour", 12.0))
	spawns.fill()
	return true


func accepts_controls() -> bool:
	# L’OVNI pilote le bus, mais laisse les commandes de pouvoirs disponibles.
	return phase == "driving" or (phase == "crashing" and crash_progress < CRASH_TOUCHDOWN)


func release_controls() -> void:
	motion._input = 0.0
	if phase != "driving" or alien_transport_active():
		motion.end_dodge()
	braking = _stop_sign_remaining > 0.0 \
		or phase in ["stopping", "pulling_in", "boarding", "boss_intro", "boss_dialogue", "boss_outro"]


func can_end_run() -> bool:
	return phase not in ["stopping", "crashing", "boss_outro"] and not finished


func end_run() -> void:
	if not can_end_run():
		return
	phase = "stopping"
	_phase_time = 0.0
	_stop_speed = speed
	_stop_rpm = rpm
	_stop_sign_remaining = 0.0
	release_controls()
	steer = 0.0
	slip = 0.0
	bonuses.cancel_propulsion()
	bonuses.clear_active()
	spells.clear()
	jumps.land_before(BRAKE_SECONDS)
	if _alien_transport != null:
		_alien_transport = null
		jumps.reset()
	var partner = teammate()
	if encounters.is_active() and (partner == null or partner.health <= 0.0 or partner.finished):
		boss.stop_attacks()


#endregion

#region Pas de simulation
# Lire les appuis par pilote avant la mise en commun du frein et de l'arrêt.
func _read_driver_input(steering: float, depth: float, brake: bool, stop: bool) -> bool:
	jumps.read_spin_input(steering, depth)
	var trick := can_spin or spin_axis != Vector3.ZERO
	var request := (stop and not trick) or (brake and not _brake_held)
	if hypnosis_distance_remaining > 0.0:
		request = depth > 0.0 and not _advance_held and not trick
	_brake_held = brake
	_advance_held = depth > 0.0
	return request


func step(dt: float, steer_input: float, brake_pressed: bool, depth_input := 0.0, stop_requested := false) -> void:
	if finished or phase == "boss_dialogue" or dt <= 0.0 or not is_finite(dt):
		return
	if scenic:
		cinematics.cruise(minf(dt, 0.2))
		return
	var remaining := dt
	var steering := clampf(steer_input, -1.0, 1.0) if is_finite(steer_input) else 0.0
	var depth_command := clampf(depth_input, -1.0, 1.0) if is_finite(depth_input) else 0.0
	var shared_commands := teammate() != null
	var requesting_stop := stop_requested if shared_commands else \
		_read_driver_input(steering, depth_command, brake_pressed, stop_requested)
	if requesting_stop and can_request_stop():
		stops.begin_pull_in()
	if phase == "starting":
		motion.set_input(steering)
		braking = brake_pressed
		var intro_step := minf(remaining, INTRO_SECONDS - _phase_time)
		cinematics.launch(intro_step)
		remaining -= intro_step
	if phase not in CINEMATIC_PHASES:
		remaining = minf(remaining, 0.2)
	while remaining > 0.00001 and phase not in CINEMATIC_PHASES:
		var interval := _contact_interval(remaining)
		_advance_interval(interval, steering, depth_command, brake_pressed, shared_commands)
		remaining -= interval
	if phase in CINEMATIC_PHASES:
		cinematics.advance(remaining)


# Vérifier les contacts au moins tous les mètres, même à 300 km/h.
func _contact_interval(remaining: float) -> float:
	var speed_kmh := maxf(speed, 1.0)
	var per_metre := 3.6 / (speed_kmh + PLACEMENT_SPEED * 3.6)
	var interval := minf(remaining, minf(1.0 / 40.0, per_metre))
	if phase != "driving":
		return minf(interval, stops.remaining_time())
	if _stop_sign_remaining > 0.0:
		return minf(interval, _stop_sign_remaining)
	if rocket_remaining > 0.0:
		return minf(interval, rocket_remaining * (3.6 / speed_kmh))
	return interval


func _advance_interval(dt: float, steering: float, depth: float, brake: bool, shared: bool) -> void:
	var previous_z := road_z
	var was_driving := phase == "driving"
	var in_ride := alien_transport_active()
	transport.defer_warps()
	if was_driving:
		if not in_ride:
			var inverted := hypnosis_distance_remaining > 0.0
			motion.set_input(-steering if inverted else steering)
			braking = _stop_sign_remaining > 0.0 or (depth > 0.0 if inverted and not shared else brake)
			if inverted and not shared:
				depth = 1.0 if brake else -depth
		if _world_driver == null:
			spells.advance_attacks(dt)
		driving.advance(dt, 0.0 if in_ride else depth)
		if career:
			if not in_ride and quests.seen_giants.size() < Giants.ALL.size() and absf(giant_distance()) <= 48.0:
				quests.see_giant(giant_for_lap(road_lap()).id)
			if not quests.reached.has("giant"):
				_watch_giant_stop(dt, in_ride)
	else:
		stops.advance(dt)
	if _world_driver == null and (boss == null or (boss.active and not traffic.is_empty())):
		var allowed := not in_ride and not alien_transport_active()
		_traffic.advance(self, dt, road_z - previous_z, was_driving and allowed, boss == null and allowed)
	transport.finish_warps()


func _watch_giant_stop(dt: float, in_ride: bool) -> void:
	# Ni un STOP imposé, ni une transition du jeu ne comptent comme arrêt volontaire.
	if phase == "driving" and not in_ride and not alien_transport_active() \
			and _stop_sign_remaining == 0.0 and health > 0.0 and speed == 0.0 and target_speed == 0.0:
		quests.watch_stop(dt, giant_distance())
	else:
		quests.stopped = 0.0


func _advance_clock(dt: float) -> void:
	time += dt
	if phase != "driving":
		attack_spells.clear()
	if defeated_boss != null and road_z >= defeated_boss.scenery_end_z:
		defeated_boss = null
	hit = maxf(0.0, hit - dt)
	if not snowplow.is_empty() and road_z > snowplow.end_z \
		and time >= snowplow.start + snowplow.duration + SNOWPLOW_FLIGHT_SECONDS:
		snowplow.clear()
	for i in range(impacts.size() - 1, -1, -1):
		if time + 1e-8 >= impacts[i].start + impacts[i].duration:
			impacts.remove_at(i)
	# Seul le conducteur de la route commune possède les objets, y compris au freinage final.
	for object in _objects:
		if object.has("impact"):
			Traffic.animate_impact(object, dt)
		elif object.has("flight") and time + 1e-8 >= object.flight.start + object.flight.duration:
			HenSpell.land(self, object)


func _update_course(travel: float) -> void:
	route.update_lap()
	if scenic:
		return
	if _world_driver == null and _toll != null:
		route.update_toll_passage()
	contacts.check_objects(travel)
	var ahead := 210.0
	if not snowplow.is_empty():
		ahead = maxf(ahead, snowplow.end_z - road_z)
	var partner = teammate()
	if partner != null and not partner.finished and partner.health > 0.0:
		ahead += maxf(0.0, partner.road_z - road_z)
		if not partner.snowplow.is_empty():
			ahead = maxf(ahead, partner.snowplow.end_z - road_z)
	spawns.fill(ahead)
	scoring.update_score()


func _road_loot_unlocked(kind: String, level := lap) -> bool:
	return not _bosses_enabled or powers.available(kind, level)


#endregion

#region Commandes et lectures publiques
# Interface utilisée par la scène, le rendu et les parties en réseau.
# Les décisions de jeu restent dans les contrôleurs concernés.
func radar_speed_ok(radar: Dictionary) -> bool:
	return contacts.radar_speed_ok(radar)


func lap_for_road_marker(marker: int) -> int:
	return route.lap_for_road_marker(marker)


func toll_z_at(absolute_z: float) -> float:
	return route.toll_z_at(absolute_z)


func toll_choice_available() -> bool:
	return route.toll_choice_available()


func toll_clearway_at(absolute_z: float) -> bool:
	return route.toll_clearway_at(absolute_z)


func difficulty_at(absolute_z: float) -> int:
	return route.difficulty_at(absolute_z)


func restore_past_bosses(completed_laps: int) -> void:
	encounters.restore_past_bosses(completed_laps)


func giant_distance() -> float:
	return route.giant_distance()


func giant_for_lap(marker: int) -> Dictionary:
	return route.giant_for_lap(marker)


func biome_for_lap(number: int) -> String:
	return route.biome_for_lap(number)


func stop_side(number: int) -> int:
	return stops.stop_side(number)


func stop_passengers(number: int) -> int:
	return stops.stop_passengers(number)


func can_request_stop() -> bool:
	return stops.can_request_stop()


func set_route(ids: Array) -> void:
	route.set_route(ids)


func request_dodge(direction: int) -> void:
	motion.request_dodge(direction)


func spell_capacity() -> int:
	return spells.spell_capacity()


func swap_spell() -> bool:
	return spells.swap_spell()


func request_power(brake_pressed: bool) -> bool:
	return spells.request_power(brake_pressed)


func can_double_jump() -> bool:
	return spells.can_double_jump()


func can_rabbit_jump() -> bool:
	return spells.can_rabbit_jump()


func release_spell(index := 0) -> bool:
	return spells.release_spell(index)


func alien_transport_active() -> bool:
	var ride := _current_ride()
	return ride != null and ride.controls_bus()


func _current_ride() -> AlienRide:
	if _world_driver != null and transport.can_join():
		return world_driver()._alien_transport
	return _alien_transport


func is_clear_night() -> bool:
	return encounters.is_clear_night()


func boss_for_scenery() -> BossEncounter:
	return encounters.boss_for_scenery()


func continue_boss_dialogue() -> void:
	encounters.continue_boss_dialogue()


func has_passed_object(object: Dictionary) -> bool:
	return object.passed if _teammate == null else contacts._passed_objects.has(object.id)


func store_spell(kind: String) -> bool:
	return spells.store_spell(kind)
#endregion
