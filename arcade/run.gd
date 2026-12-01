extends RefCounted
## Simulation de l'arcade BS3. L'appelant fournit les commandes et le temps écoulé.
## Les distances et les dimensions sont en mètres, speed est en km/h et lane_x en voies.

signal event_happened(kind: String, points: int)

const Road = preload("res://arcade/road.gd")
const Traffic = preload("res://arcade/traffic.gd")
const BossEncounter = preload("res://arcade/bosses/encounter.gd")
const AlienRide = preload("res://arcade/alien_ride.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const TAXI_BOSS_LAP := 10
const SNOWPLOW_BOSS_LAP := 20
const ALIEN_BOSS_LAP := 30
const SPIDER_BOSS_LAP := 40
const BOSS_SCHEDULE := {
	TAXI_BOSS_LAP: preload("res://arcade/bosses/taxi.gd"),
	SNOWPLOW_BOSS_LAP: preload("res://arcade/bosses/snowplow.gd"),
	ALIEN_BOSS_LAP: preload("res://arcade/bosses/alien.gd"),
	SPIDER_BOSS_LAP: Spider,
}
const BOSS_APPROACH_SPEED := 42.0
const BOSS_OUTRO_SPEED := 78.0
const CINEMATIC_PHASES := ["stopping", "crashing", "boss_intro", "boss_dialogue", "boss_outro"]
const LANE_WIDTH := Road.LANE_WIDTH
const MAX_HEALTH := 3.0
const BUS_HALF_WIDTH := 1.16
const BUS_HALF_LENGTH := 2.54
const WHEELBASE := 3.09
const REAR_AXLE_Z := -1.55
const TIRE_WIDTH := 0.29
const MAX_HEADING := 0.54
const BASE_COACH_LENGTH := 5.23 # Longueur de L’Alpin dans le catalogue.
const MAX_DEPTH_OFFSET := 2.5 * BASE_COACH_LENGTH
const PLACEMENT_SPEED := 8.0
const PLACEMENT_SIDE_LIMIT := Road.DRIVABLE_HALF_WIDTH - BUS_HALF_WIDTH - 0.16
const INTRO_SECONDS := 3.2
const LAUNCH_WAIT := 0.65
const INITIAL_TARGET_SPEED := 70.0
const MAX_TARGET_SPEED := 90.0
const TARGET_SPEED_RATE := 40.0
const BRAKE_SECONDS := 3.0
const OUTRO_SECONDS := 4.5
const CRASH_SECONDS := 3.0
const CRASH_TOUCHDOWN := 0.64
const STOP_REQUEST_FAR := 120.0
const STOP_REQUEST_NEAR := 20.0
const STOP_REJOIN_METRES := 22.0
const STOP_REJOIN_SECONDS := 3.2
const SPRING_JUMP_SCALE := 2.0
const SHOCK_JUMP_SCALE := 0.25
const BOOST_SPEED := 129.0
const ROCKET_SPEED := 300.0
const DEFAULT_RADAR_LIMIT := 65
const RADAR_LIMITS := [40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90]
const HYPNOSIS_METRES := 150.0
const STOP_SIGN_SECONDS := 2.0
const SHIELD_BREAK_SECONDS := 0.62
const SNOWPLOW_METRES := 150.0
const SNOWPLOW_SPEED_KMH := 180.0
const SNOWPLOW_SECONDS := SNOWPLOW_METRES / (SNOWPLOW_SPEED_KMH / 3.6)
const SNOWPLOW_FLIGHT_SECONDS := 1.55
const BASE_COMBO_HUNDREDTHS := 100
const PICKUP_COMBO_GAIN := 5
const SHOULDER_COMBO_METRES := 10.0
const SHOULDER_COMBO_PENALTY := 10
const LANES := [-1, 0, 1]
const HAZARDS := ["cone", "barrier", "oil", "pothole"]
const OIL_SPILL := "oil_spill"
const RARE_HAZARDS := ["hypnosis", "stop_sign"]
const RARE_HAZARD_ROLLS := 40
const ROAD_HAZARDS_PER_SHOULDER_HAZARD := 4
const SHOULDER_LANE := (Road.ROAD_HALF_WIDTH + Road.DRIVABLE_HALF_WIDTH) * 0.5 / LANE_WIDTH
const LOOT_WEIGHTS := {
	"boost": 24, "ticket": 20, "spring": 13, "shock_absorber": 12, "repair": 9,
	"bumper": 7, "shield": 5, "snowflake": 4, "ghost": 3, "rocket": 2, "alien": 1,
}
const LOOT_COOLDOWN_METRES := 160.0
const LOOT_COOLDOWN_OVERRIDES := {
	"bumper": 220.0, "shield": 220.0, "snowflake": 220.0, "ghost": 240.0,
	"rocket": 500.0, "alien": 650.0,
}
# La prise peut avoir lieu quelques mètres avant ou après la position de l’objet.
const LOOT_CONTACT_MARGIN := 6.0
const BONUS_METRES := {"shock_absorber": 300.0, "ghost": 200.0}
const BIOMES := ["hills", "village", "forest", "mesa", "desert", "beach", "bridge", "city", "snow"]
const PERIODS := ["Matin", "Journée", "Fin de journée", "Nuit"]
const PUDDLE_FOOTPRINT := [1.12, 0.97]
const IMPACT_DURATIONS := {
	"cone": 0.95, "barrier": 0.76, "oil": 0.68, "repair": 0.85, "boost": 0.5,
	"ticket": 0.50, "shield": 0.85, "spring": 0.62, "shock_absorber": 0.62,
	"snowflake": 0.60, "ghost": 0.60, "bumper": 0.68, OIL_SPILL: 0.68,
}
const FOOTPRINTS := {
	"cone": [0.46, 0.44], "barrier": [1.12, 0.35], "oil": PUDDLE_FOOTPRINT,
	"pothole": [1.12, 0.97], "boost": [0.57, 0.20], "repair": [0.56, 0.32],
	"rocket": [0.76, 0.55], "ticket": [0.85, 0.15], "shield": [0.76, 0.18],
	"spring": [0.58, 0.24], "shock_absorber": [0.58, 0.24], "snowflake": [0.64, 0.24],
	"ghost": [0.60, 0.24], "bumper": [0.76, 0.18],
	"rockfall": [1.15, 0.78], "alien": [0.64, 0.32],
	"hypnosis": [1.10, 0.17], "stop_sign": [0.96, 0.26], OIL_SPILL: PUDDLE_FOOTPRINT,
}
const CONTACT_HEIGHTS := {"rockfall": 1.12, "hypnosis": 2.42, "stop_sign": 2.86}

var road_z := 0.0
var lane_x := 0.0
var depth_offset := 0.0
var world_heading := 0.0
var heading := 0.0
var steer := 0.0
var shoulder_contact := 0.0
var rear_wheels: Array[Dictionary] = [{"side": -1.0}, {"side": 1.0}]
var impacts: Array[Dictionary] = []
var hit := 0.0
var speed := INITIAL_TARGET_SPEED
var target_speed := INITIAL_TARGET_SPEED
var gear := 4
var rpm := 2810
var distance := 0.0
var time := 0.0
var health := MAX_HEALTH
var score := 0
var combo_hundredths := BASE_COMBO_HUNDREDTHS
var lap := 1
var lap_progress := 0.0
var biome: String = BIOMES[0]
var period: String = PERIODS[0]:
	get:
		return PERIODS.back() if is_clear_night() else period
var boss: BossEncounter
var defeated_boss: BossEncounter
var debug_boss_lap := 0
var objects: Array[Dictionary] = []
var _traffic := Traffic.new()
var traffic: Array[Dictionary]:
	get: return _traffic.vehicles
var finished := false
var sequence := 0
var course_seed := 0
var phase := "driving"
var intro_progress := 1.0
var stop_progress := 0.0
var crash_progress := 0.0
var crash_side := 1.0
var crash_entry_height := 0.0
var braking := false
var served_stop_lap := 0
var boarding_progress := 0.0
var jump_height := 0.0
var jump_progress: float:
	get: return _jump_progress
var jump_scale: float:
	get: return _jump_scale
var can_spin: bool:
	get: return phase == "driving" and _jump_long and _spin_direction == 0.0
var spin_angle := 0.0
var boost := 0.0
var rocket_remaining := 0.0
var rocket_grace := 0.0
var shield_active := false
var spring_ready := false
var active_bonus := ""
var bonus_remaining := 0.0
var hypnosis_distance_remaining: float:
	get: return maxf(0.0, _hypnosis_end_distance - distance)
var bumper_health := 0.0
var snowplow: Dictionary = {}
var alien_ride: Dictionary:
	get: return _alien_transport.pose if _alien_transport != null else {}
var slip := 0.0
var flat := false

var _road_items := true
var _bosses_enabled := true
var _shield_pickups_unlocked := false
var _oil_spills_unlocked := false
var _random_state := 0
var _loot_rng := RandomNumberGenerator.new()
var _loot_ready_z: Dictionary[String, float] = {}
var _scenery_seed := 0
var _scenery_state := 0
var _lap_biomes: Array[String] = ["hills"]
var _boss_lap_biomes: Dictionary[int, String] = {}
var _pending_bosses: Array[Script] = []
var _pending_boss_lap := 0
var _alien_transport: AlienRide
var _phase_time := 0.0
var _stop_speed := 0.0
var _stop_rpm := 0
var _boss_entry_lane := 0.0
var _brake_held := false
var _advance_held := false
var _hypnosis_end_distance := 0.0
var _stop_sign_remaining := 0.0
var _stop_sign_entry_speed := 0.0
var _service_path := Curve2D.new()
var _service_from_z := 0.0
var _service_target_z := 0.0
var _service_target_lane := 0.0
var _service_duration := 0.0
var _arrival_rate := 0.0
var _wave := 0
var _road_hazards_since_shoulder := 0
var _next_wave := 0.0
var _next_ramp := 0.0
var _next_rocket := 0.0
var _object_id := 0
var _bonus := 0
var _shoulder_metres := 0.0
var _input := 0.0
var _slide_direction := 1.0
var _jump_progress := 0.0
var _jump_rate := 0.0
var _jump_peak := 0.0
var _jump_scale := 1.0
var _jump_long := false
var _spin_direction := 0.0
var _spin_elapsed := 0.0
var _spin_duration := 0.0


func _init(with_road_items := true, with_bosses := true) -> void:
	_road_items = with_road_items
	_bosses_enabled = with_bosses


static func road_x(z: float) -> float:
	return Road.road_x(z)


static func road_slope(z: float) -> float:
	return Road.road_slope(z)


static func radar_half_width(lane_count: int) -> float:
	return lane_count * LANE_WIDTH * 0.5


func radar_speed_ok(radar: Dictionary) -> bool:
	return roundi(speed) <= int(radar.get("speed_limit", DEFAULT_RADAR_LIMIT))


func course_z() -> float:
	return road_z if depth_offset == 0.0 else Road.z_at_distance(Road.metres_at_z(road_z) - depth_offset)


func start(seed_value: int, cinematic := false) -> void:
	sequence += 1
	course_seed = seed_value & 0xffffffff
	_random_state = course_seed
	_loot_rng.seed = course_seed ^ 0x9e3779b9
	_loot_ready_z.clear()
	_scenery_seed = (_random_state ^ 0x6d2b79f5) & 0xffffffff
	_scenery_state = _scenery_seed
	_lap_biomes = ["hills"]
	_boss_lap_biomes.clear()
	_pending_bosses.clear()
	_pending_boss_lap = 0
	_alien_transport = null
	boss = null
	defeated_boss = null
	debug_boss_lap = 0
	phase = "starting" if cinematic else "driving"
	intro_progress = 0.0 if cinematic else 1.0
	stop_progress = 0.0
	crash_progress = 0.0
	crash_side = 1.0
	crash_entry_height = 0.0
	_traffic.reset(course_seed)
	_phase_time = 0.0
	target_speed = INITIAL_TARGET_SPEED
	road_z = -target_speed * (INTRO_SECONDS - LAUNCH_WAIT) / 7.2 if cinematic else 0.0
	lane_x = 0.0
	depth_offset = 0.0
	world_heading = atan(road_slope(road_z))
	heading = 0.0
	steer = 0.0
	speed = 0.0 if cinematic else target_speed
	gear = 1 + floori(speed / 21.0)
	rpm = roundi(850 + speed * 28)
	braking = false
	_brake_held = false
	_advance_held = false
	_hypnosis_end_distance = 0.0
	_stop_sign_remaining = 0.0
	_stop_sign_entry_speed = 0.0
	served_stop_lap = 0
	boarding_progress = 0.0
	distance = 0.0
	time = 0.0
	health = MAX_HEALTH
	score = 0
	combo_hundredths = BASE_COMBO_HUNDREDTHS
	lap = 1
	lap_progress = 0.0
	biome = BIOMES[0]
	period = PERIODS[0]
	finished = false
	objects.clear()
	impacts.clear()
	hit = 0.0
	_reset_jump()
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	shield_active = false
	spring_ready = false
	_shield_pickups_unlocked = false
	_oil_spills_unlocked = false
	_clear_active_bonus()
	bumper_health = 0.0
	snowplow.clear()
	slip = 0.0
	flat = false
	_bonus = 0
	_shoulder_metres = 0.0
	_wave = 0
	_road_hazards_since_shoulder = 0
	_object_id = 0
	_input = 0.0
	_slide_direction = 1.0
	_next_wave = 55.0
	_next_ramp = 77.0 + _random() * 22.0
	_next_rocket = 450.0 + _random() * 300.0
	_update_wheel_contact()
	_fill_road()


func start_boss_debug(boss_lap: int, seed_value: int) -> bool:
	var encounter: Script = BOSS_SCHEDULE.get(boss_lap)
	if encounter == null:
		return false
	start(seed_value)
	debug_boss_lap = boss_lap
	lap = boss_lap
	road_z = Road.z_for_lap(lap)
	period = PERIODS[(lap - 1) % PERIODS.size()]
	world_heading = atan(road_slope(road_z))
	_update_wheel_contact()
	# Initialise les destinations précédentes avant de prolonger le biome du combat.
	biome_for_lap(lap)
	_begin_boss(encounter)
	return true


func biome_for_lap(number: int) -> String:
	if boss != null and number >= lap:
		return boss.biome
	# Les requêtes du rendu gardent le même parcours et ne consomment aucun tirage de trafic.
	while _lap_biomes.size() < number:
		_scenery_state = (_scenery_state * 1664525 + 1013904223) & 0xffffffff
		var pick := float(_scenery_state) / 4294967296.0 * BIOMES.size()
		var index := floori(pick)
		if _lap_biomes.size() == 1 and index == 0:
			# Redistribuer un second « Collines » avec la fraction du même tirage.
			index = 1 + floori(pick * (BIOMES.size() - 1))
		_lap_biomes.append(BIOMES[index])
	if _boss_lap_biomes.has(number):
		return _boss_lap_biomes[number]
	if not _pending_bosses.is_empty() and number == _pending_boss_lap:
		return _pending_bosses.front().BIOME
	var encounter := _boss_for_lap(number)
	if encounter != null:
		return encounter.BIOME
	return _lap_biomes[maxi(1, number) - 1]


func stop_side(number: int) -> int:
	return 1 if hash(Vector2i(course_seed, number)) & 1 else -1


func stop_passengers(number: int) -> int:
	return 1 + (hash(Vector2i(course_seed, number)) >> 1) % 3


func can_request_stop() -> bool:
	if phase != "driving" or lap <= served_stop_lap or _boss_active() or alien_transport_active() \
			or _stop_sign_remaining > 0.0:
		return false
	var ahead := Road.stop_z(lap) - road_z
	return ahead >= STOP_REQUEST_NEAR and ahead <= STOP_REQUEST_FAR


func set_route(ids: Array) -> void:
	# Le benchmark impose les destinations de ses étapes.
	for id in ids:
		if not id in BIOMES:
			push_error("Paysage inconnu : %s" % id)
			return
	_scenery_state = _scenery_seed
	_lap_biomes.assign(ids if not ids.is_empty() else ["hills"])
	_boss_lap_biomes.clear()
	_pending_bosses.clear()
	_pending_boss_lap = 0
	if boss != null:
		boss = null
		if phase in ["boss_intro", "boss_dialogue", "boss_outro"]:
			phase = "driving"
			stop_progress = 0.0
			release_controls()
		_resume_road_after_boss()
	defeated_boss = null
	biome = biome_for_lap(lap)
	sequence += 1


func release_controls() -> void:
	_input = 0.0
	braking = _stop_sign_remaining > 0.0 \
		or phase in ["stopping", "pulling_in", "boarding", "boss_intro", "boss_dialogue", "boss_outro"]


func end_run() -> void:
	if phase in ["stopping", "crashing", "boss_outro"] or finished:
		return
	phase = "stopping"
	_phase_time = 0.0
	_stop_speed = speed
	_stop_rpm = rpm
	_stop_sign_remaining = 0.0
	release_controls()
	steer = 0.0
	slip = 0.0
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	_clear_active_bonus()
	if _alien_transport != null:
		_alien_transport = null
		_reset_jump()
	if _boss_active():
		boss.stop_attacks()


func step(dt: float, steer_input: float, brake_pressed: bool, depth_input := 0.0, stop_requested := false) -> void:
	if finished or phase == "boss_dialogue" or dt <= 0.0 or not is_finite(dt):
		return
	var remaining := dt
	var steering := clampf(steer_input, -1.0, 1.0) if is_finite(steer_input) else 0.0
	var depth_command := clampf(depth_input, -1.0, 1.0) if is_finite(depth_input) else 0.0
	var advancing := depth_command > 0.0
	var requesting_stop := stop_requested or (brake_pressed and not _brake_held)
	if hypnosis_distance_remaining > 0.0:
		requesting_stop = advancing and not _advance_held
	if requesting_stop and can_request_stop():
		_begin_pull_in()
	_brake_held = brake_pressed
	_advance_held = advancing
	if phase == "starting":
		_set_input(steering)
		braking = brake_pressed
		var intro_step := minf(remaining, INTRO_SECONDS - _phase_time)
		_advance_intro(intro_step)
		remaining -= intro_step
	if phase not in CINEMATIC_PHASES:
		remaining = minf(remaining, 0.2)
	# Les contacts doivent être vérifiés au moins tous les mètres, y compris à 300 km/h.
	while remaining > 0.00001 and phase not in CINEMATIC_PHASES:
		var seconds_per_metre := 3.6 / maxf(speed, 1.0)
		var contact_interval := 3.6 / (maxf(speed, 1.0) + PLACEMENT_SPEED * 3.6)
		var interval := minf(remaining, minf(1.0 / 40.0, contact_interval))
		var previous_z := road_z
		var driving := phase == "driving"
		var in_alien_transport := alien_transport_active()
		if driving:
			if _stop_sign_remaining > 0.0:
				interval = minf(interval, _stop_sign_remaining)
			elif rocket_remaining > 0.0:
				interval = minf(interval, rocket_remaining * seconds_per_metre)
			var depth := 0.0
			if not in_alien_transport:
				var inverted := hypnosis_distance_remaining > 0.0
				_set_input(-steering if inverted else steering)
				braking = _stop_sign_remaining > 0.0 or (advancing if inverted else brake_pressed)
				depth = depth_command
				if inverted:
					depth = 1.0 if brake_pressed else -depth_command
			_advance(interval, depth)
		else:
			interval = minf(interval, _service_duration - _phase_time)
			_advance_service(interval)
		if boss == null or (boss.active and not traffic.is_empty()):
			var traffic_allowed := not in_alien_transport and not alien_transport_active()
			_traffic.advance(self, interval, road_z - previous_z, driving and traffic_allowed, boss == null and traffic_allowed)
		remaining -= interval
	if phase == "stopping":
		var previous_z := road_z
		var dt_stop := minf(remaining, OUTRO_SECONDS - _phase_time)
		_advance_stop(dt_stop)
		finished = _phase_time >= OUTRO_SECONDS
		_traffic.advance(self, dt_stop, road_z - previous_z, false)
	elif phase == "boss_intro":
		_advance_boss_intro(minf(remaining, 0.2))
	elif phase == "boss_outro":
		_advance_stop(minf(remaining, boss.outro_seconds - _phase_time))
		_update_lap()
		boss.advance_outro(self, _phase_time)
		if _phase_time >= boss.outro_seconds:
			_finish_boss_outro()
	elif phase == "crashing":
		var dt_crash := minf(remaining, CRASH_SECONDS - _phase_time)
		_advance_clock(dt_crash)
		_traffic.advance(self, dt_crash, 0.0, false)
		_phase_time += dt_crash
		crash_progress = minf(1.0, _phase_time / CRASH_SECONDS)
		finished = crash_progress >= 1.0


func _hit_traffic(kind: String, side: float) -> void:
	if kind == "bus":
		if _consume_shield():
			return
		_take_damage(1.0)
		if health > 0.0:
			hit = 0.65
			_event("bus_hit")
			return
		end_run()
		phase = "crashing"
		crash_side = side
		crash_entry_height = jump_height
		_reset_jump()
		speed = 0.0
		gear = 1
		rpm = 0
		_event("bus_crash")
		return
	if rocket_remaining <= 0.0 and rocket_grace <= 0.0:
		if _consume_shield():
			return
		_take_damage(0.5)
		hit = 0.65
		boost = 0.0
	_event("car_hit")
	if health == 0:
		end_run()


func _take_damage(hearts: float) -> void:
	var absorbed := minf(hearts, bumper_health)
	bumper_health -= absorbed
	health = maxf(0.0, health - (hearts - absorbed))
	combo_hundredths = BASE_COMBO_HUNDREDTHS
	_shoulder_metres = 0.0
	if absorbed > 0.0 and bumper_health == 0.0:
		_event("bumper_used")


func _advance_clock(dt: float) -> void:
	time += dt
	if defeated_boss != null and road_z >= defeated_boss.scenery_end_z:
		defeated_boss = null
	hit = maxf(0.0, hit - dt)
	if not snowplow.is_empty() and road_z > snowplow.end_z \
		and time >= snowplow.start + snowplow.duration + SNOWPLOW_FLIGHT_SECONDS:
		snowplow.clear()
	for i in range(impacts.size() - 1, -1, -1):
		if time >= impacts[i].start + impacts[i].duration:
			impacts.remove_at(i)


func _advance_intro(dt: float) -> void:
	_advance_clock(dt)
	_phase_time += dt
	intro_progress = minf(1.0, _phase_time / INTRO_SECONDS)
	var previous_speed := speed
	speed = target_speed * smoothstep(LAUNCH_WAIT, INTRO_SECONDS, _phase_time)
	gear = 1 + floori(speed / 21.0)
	rpm = roundi(850 + speed * 28)
	_roll_along_road((previous_speed + speed) * 0.5 * dt / 3.6, dt)
	if intro_progress == 1.0:
		phase = "driving"


func _advance_stop(dt: float) -> void:
	_advance_clock(dt)
	_phase_time += dt
	_advance_jump(dt)
	intro_progress = minf(1.0, intro_progress + dt / INTRO_SECONDS)
	var previous := stop_progress
	stop_progress = minf(1.0, _phase_time / BRAKE_SECONDS)
	if previous < 1.0:
		var rest := 1.0 - stop_progress
		speed = _stop_speed * rest * rest
		rpm = roundi(_stop_rpm * rest)
		gear = mini(6, 1 + floori(speed / 21.0))
		var path := _stop_speed * BRAKE_SECONDS / 10.8 * (pow(1.0 - previous, 3) - pow(rest, 3))
		_roll_along_road(path, dt)


func _begin_pull_in() -> void:
	phase = "pulling_in"
	release_controls()
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	slip = 0.0
	boarding_progress = 0.0
	_phase_time = 0.0
	_prepare_stop_path(Road.stop_z(lap), stop_side(lap) * Road.STOP_LANE)
	var ahead := _service_path.get_baked_length()
	var entry_speed := speed / 3.6
	_service_duration = clampf(ahead / clampf(entry_speed * 0.78, 10.0, 25.0) + 0.65, 1.65, 10.0)
	_arrival_rate = entry_speed * _service_duration / ahead


func _advance_service(dt: float) -> void:
	_advance_clock(dt)
	_advance_jump(dt)
	_phase_time = minf(_phase_time + dt, _service_duration)
	var t := _phase_time / _service_duration
	match phase:
		"pulling_in":
			# La courbe respecte la vitesse d'entrée et s'achève à vitesse nulle.
			var rest := 1.0 - t
			var progress := smoothstep(0.0, 1.0, t) + _arrival_rate * t * rest * rest
			var rate := 6.0 * t * rest + _arrival_rate * rest * (1.0 - 3.0 * t)
			if _arrival_rate > 2.0:
				# Même après une fusée demandée très tard, le bus avance toujours vers le quai.
				progress = 1.0 - pow(rest, _arrival_rate)
				rate = _arrival_rate * pow(rest, _arrival_rate - 1.0)
			_follow_stop_path(progress, rate, dt)
			if t >= 1.0:
				phase = "boarding"
				_phase_time = 0.0
				_service_duration = 0.45 + 0.9 * stop_passengers(lap)
				steer = 0.0
				health = MAX_HEALTH
				_event("stop_arrived")
		"boarding":
			boarding_progress = t
			if t >= 1.0:
				phase = "pulling_out"
				served_stop_lap = lap
				braking = false
				_prepare_stop_path(road_z + STOP_REJOIN_METRES, stop_side(lap))
				_phase_time = 0.0
				_service_duration = STOP_REJOIN_SECONDS
				_reward("stop_departed", 300)
		"pulling_out":
			_follow_stop_path(t * t, 2.0 * t, dt)
			if t >= 1.0:
				phase = "driving"
				steer = 0.0


## Courbe dans le plan (Z local, X monde). La vitesse suit sa longueur réelle,
## même si le bus arrive en travers depuis l'accotement opposé.
func _prepare_stop_path(target_z: float, target_lane: float) -> void:
	_service_from_z = road_z
	_service_target_z = target_z
	_service_target_lane = target_lane
	_service_path.clear_points()
	_service_path.bake_interval = 0.20
	var span := target_z - road_z
	var segments := ceili(span / 5.0)
	for i in range(segments + 1):
		var u := float(i) / segments
		var z := road_z + u * span
		var offset := lerpf(lane_x, target_lane, smoothstep(0.0, 1.0, u)) * LANE_WIDTH
		var tangent := road_slope(z) + (target_lane - lane_x) * LANE_WIDTH * 6.0 * u * (1.0 - u) / span
		if i == 0:
			tangent = tan(world_heading)
		var handle := Vector2(1.0, tangent) * (span / (3.0 * segments))
		_service_path.add_point(Vector2(u * span, road_x(z) + offset), -handle, handle)


func _follow_stop_path(progress: float, rate: float, dt: float) -> void:
	var previous_z := road_z
	var previous_x := road_x(road_z) + lane_x * LANE_WIDTH
	var length := _service_path.get_baked_length()
	var pose := _service_path.sample_baked_with_rotation(progress * length)
	road_z = _service_from_z + pose.origin.x
	lane_x = (pose.origin.y - road_x(road_z)) / LANE_WIDTH
	world_heading = pose.get_rotation()
	if progress >= 1.0:
		road_z = _service_target_z
		lane_x = _service_target_lane
		world_heading = atan(road_slope(road_z))
	heading = world_heading - atan(road_slope(road_z))
	steer = move_toward(steer, clampf(heading / MAX_HEADING, -1.0, 1.0), 6.0 * dt)
	speed = rate * length / _service_duration * 3.6
	gear = mini(6, 1 + floori(speed / 21.0))
	rpm = roundi(850.0 + speed * 80.0 / (1.0 + (gear - 1) * 0.64))
	var dx := road_x(road_z) + lane_x * LANE_WIDTH - previous_x
	var dz := road_z - previous_z
	var travelled_metres := sqrt(dx * dx + dz * dz)
	distance += travelled_metres
	_advance_bonus(travelled_metres)
	_update_wheel_contact()
	_update_course(dz)


func _roll_along_road(path: float, dt: float) -> void:
	if path <= 0.0:
		return
	var travel := path * cos(world_heading)
	var bus_x := road_x(road_z) + lane_x * LANE_WIDTH + path * sin(world_heading)
	road_z += travel
	var road_angle := atan(road_slope(road_z))
	heading *= exp(-2.0 * dt)
	world_heading = road_angle + heading
	_limit_to_roadside(bus_x, road_angle)
	_update_wheel_contact()
	for object in objects:
		object.z -= travel


func _advance(dt: float, depth_command: float) -> void:
	_advance_clock(dt)
	if alien_transport_active():
		_advance_alien_transport(dt)
		return
	boost = maxf(0.0, boost - dt)
	slip = maxf(0.0, slip - dt)
	rocket_grace = maxf(0.0, rocket_grace - dt)
	var slip_sway := _slide_direction * sin(slip * 8.3) * sin(PI * slip / 1.6)
	var lateral := _input
	if slip > 0.0:
		lateral = clampf(lateral * 0.55 + slip_sway * 0.55, -1.0, 1.0)
	elif flat:
		lateral *= 0.74
	var placement := Vector2(lateral, depth_command).limit_length() * (PLACEMENT_SPEED * dt)
	var previous_depth := depth_offset
	depth_offset = clampf(depth_offset + placement.y, 0.0, MAX_DEPTH_OFFSET)
	var depth_travel := depth_offset - previous_depth
	# Seul le temps d'appui contre la butée règle la consigne.
	if placement.y != 0.0:
		var held_at_limit := 1.0 - clampf(depth_travel / placement.y, 0.0, 1.0)
		target_speed = clampf(target_speed + depth_command * TARGET_SPEED_RATE * dt * held_at_limit,
			0.0, MAX_TARGET_SPEED)
	var forced_braking := _stop_sign_remaining > 0.0
	var powered := rocket_remaining > 0.0 and not forced_braking
	var previous_speed := speed
	_update_speed(dt, powered)
	gear = mini(6, 1 + floori(speed / 21.0))
	rpm = roundi(1500.0 + speed * 89.0 / (1.0 + (gear - 1) * 0.64))
	var path_speed := previous_speed if powered else speed
	if forced_braking:
		path_speed = (previous_speed + speed) * 0.5
	var path := path_speed * dt / 3.6
	var travel := _drive(path + depth_travel, placement.x, dt, slip_sway)
	distance += path
	_advance_bonus(path)
	if powered:
		rocket_remaining = maxf(0.0, rocket_remaining - path)
		if rocket_remaining < 1e-8:
			rocket_remaining = 0.0
			rocket_grace = 2.0
	_advance_jump(dt)
	_update_wheel_contact()
	_apply_shoulder_penalty(path)
	if _boss_active():
		boss.advance(self, dt)
		if not boss.active:
			_begin_boss_outro()
			return
	_update_course(travel)
	if forced_braking and _stop_sign_remaining == 0.0:
		_start_pending_boss()
	if _alien_transport != null and not alien_transport_active():
		_alien_transport.advance(self, dt)
		if _alien_transport.finished:
			_alien_transport = null
			_start_pending_boss()


func alien_transport_active() -> bool:
	return _alien_transport != null and _alien_transport.controls_bus()


func _advance_alien_transport(dt: float) -> void:
	var previous_z := road_z
	_alien_transport.advance(self, dt)
	gear = mini(6, 1 + floori(speed / 21.0))
	rpm = roundi(850.0 + speed * 28.0) if _alien_transport.pose.phase == "approach" else 850
	if not alien_transport_active():
		for index in range(objects.size() - 1, -1, -1):
			if absf(objects[index].z) < 8.0:
				objects.remove_at(index)
	_update_wheel_contact()
	_update_course(road_z - previous_z)


func _apply_shoulder_penalty(travelled_metres: float) -> void:
	if shoulder_contact <= 0.0:
		return
	_shoulder_metres += travelled_metres
	if _shoulder_metres >= SHOULDER_COMBO_METRES:
		var penalties := floori(_shoulder_metres / SHOULDER_COMBO_METRES)
		_shoulder_metres -= penalties * SHOULDER_COMBO_METRES
		_reduce_combo(penalties * SHOULDER_COMBO_PENALTY)


func _update_course(travel: float) -> void:
	_update_lap()
	_check_objects(travel)
	var ahead := 210.0
	if not snowplow.is_empty():
		ahead = maxf(ahead, snowplow.end_z - road_z)
	_fill_road(ahead)
	score = floori(distance) + _bonus


func _update_lap() -> void:
	var progress := Road.progress_at(course_z())
	lap_progress = fmod(progress, 1.0)
	var new_lap := 1 + floori(progress)
	if new_lap > lap:
		if boss != null:
			# Matérialise les tours supplémentaires pour reprendre le parcours prévu après le combat.
			for index in range(lap, new_lap):
				_lap_biomes.insert(index, boss.biome)
				_boss_lap_biomes[index + 1] = boss.biome
		lap = new_lap
		var encounter := _boss_for_lap(lap)
		if encounter != null:
			if _pending_bosses.is_empty():
				_pending_boss_lap = lap
			_pending_bosses.append(encounter)
		if not _pending_bosses.is_empty() and boss != null and _pending_boss_lap <= lap:
			_pending_boss_lap = lap + 1
		boarding_progress = 0.0
		biome = biome_for_lap(lap)
		period = PERIODS[(lap - 1) % PERIODS.size()]
		_reward("lap", 250, 10 if health == MAX_HEALTH else 0)
		_start_pending_boss()


func _start_pending_boss() -> void:
	if not _can_start_pending_boss():
		return
	var encounter: Script = _pending_bosses.pop_front()
	_pending_boss_lap = 0 if _pending_bosses.is_empty() else lap + 1
	_begin_boss(encounter)


func _can_start_pending_boss() -> bool:
	return not _pending_bosses.is_empty() and lap >= _pending_boss_lap and boss == null \
		and phase == "driving" and _alien_transport == null and _stop_sign_remaining <= 0.0


func is_clear_night() -> bool:
	# L’annonce de la borne précède le démarrage du boss.
	return boss is Spider or (_can_start_pending_boss() and _pending_bosses.front() == Spider)


func boss_for_scenery() -> BossEncounter:
	return boss if boss != null else defeated_boss


func _boss_active() -> bool:
	return boss != null and boss.active


func _boss_for_lap(number: int) -> Script:
	return BOSS_SCHEDULE.get(number) if _bosses_enabled and debug_boss_lap == 0 else null


func _begin_boss(definition: Script) -> void:
	boss = definition.new()
	boss.begin(self)
	biome = boss.biome
	_boss_lap_biomes[lap] = boss.biome
	objects.clear()
	impacts.clear()
	traffic.clear()
	snowplow.clear()
	sequence += 1
	if boss.entrance_seconds > 0.0:
		phase = "boss_intro"
		_phase_time = 0.0
		_boss_entry_lane = lane_x
		speed = minf(speed, 100.0)
		_stop_speed = speed
		boost = 0.0
		rocket_remaining = 0.0
		rocket_grace = 0.0
		slip = 0.0
		steer = 0.0
		release_controls()
	_event("boss_started")
	match boss.id:
		"alien":
			_event("alien_boss_started")
		"mechanical_spider":
			_event("spider_boss_started")
		"snowplow":
			_event("snowplow_intro")
	if boss.entrance_seconds <= 0.0:
		_finish_boss_intro()


func _advance_boss_intro(dt: float) -> void:
	var previous := _phase_time
	_phase_time = minf(previous + dt, boss.entrance_seconds)
	var elapsed := _phase_time - previous
	_advance_clock(elapsed)
	_advance_jump(elapsed)
	var progress := _phase_time / boss.entrance_seconds
	var previous_speed := speed
	var cruise := lerpf(_stop_speed, minf(_stop_speed, BOSS_APPROACH_SPEED), smoothstep(0.0, 0.16, progress))
	speed = cruise * (1.0 - smoothstep(0.76, 1.0, progress))
	rpm = roundi(850 + speed * 28)
	gear = mini(6, 1 + floori(speed / 21.0))
	var path := (previous_speed + speed) * 0.5 * elapsed / 3.6
	_roll_along_road(path, elapsed)
	lane_x = lerpf(_boss_entry_lane, 0.0, smoothstep(0.0, 0.75, progress))
	_update_wheel_contact()
	distance += path
	_update_lap()
	score = floori(distance) + _bonus
	boss.advance_entrance(self, previous, _phase_time)
	if _phase_time >= boss.entrance_seconds:
		_finish_boss_intro()


func _finish_boss_intro() -> void:
	phase = "boss_dialogue"
	if boss.dialogue.is_empty():
		continue_boss_dialogue()


func continue_boss_dialogue() -> void:
	if phase != "boss_dialogue":
		return
	phase = "driving"
	_phase_time = 0.0
	release_controls()
	boss.begin_combat(self)
	_fill_road()


func _begin_boss_outro() -> void:
	end_run()
	phase = "boss_outro"
	_stop_speed = minf(_stop_speed, BOSS_OUTRO_SPEED)
	boss.begin_outro(self)
	objects.clear()
	traffic.clear()
	score = floori(distance) + _bonus
	sequence += 1


func _finish_boss_outro() -> void:
	var encounter := boss
	finished = debug_boss_lap > 0
	defeated_boss = encounter if finished or encounter.scenery_end_z > road_z else null
	boss = null
	phase = "driving"
	_phase_time = 0.0
	stop_progress = 0.0
	rpm = 850
	release_controls()
	if not finished:
		_shield_pickups_unlocked = _shield_pickups_unlocked or encounter.unlocks_shield_pickups
		_oil_spills_unlocked = _oil_spills_unlocked or encounter.id == "mechanical_spider"
		_resume_road_after_boss()
		_fill_road()
	sequence += 1
	_event("boss_outro_finished")
	if encounter.id == "alien":
		_event("alien_boss_finished")


func _resume_road_after_boss() -> void:
	objects.clear()
	_next_wave = road_z + 45.0
	_next_ramp = road_z + 85.0
	_next_rocket = maxf(_next_rocket, road_z + 240.0)


func _hit_boss_projectile(damage := 0.25, event_kind := "boss_player_hit") -> void:
	if health <= 0.0 or rocket_remaining > 0.0 or rocket_grace > 0.0 or _consume_shield():
		return
	_take_damage(damage)
	hit = 0.65
	_event(event_kind)
	if health == 0.0:
		end_run()


func _update_speed(dt: float, powered: bool) -> void:
	if _stop_sign_remaining > 0.0:
		_stop_sign_remaining = maxf(0.0, _stop_sign_remaining - dt)
		if is_zero_approx(_stop_sign_remaining):
			_stop_sign_remaining = 0.0
		speed = minf(speed, _stop_sign_entry_speed * _stop_sign_remaining / STOP_SIGN_SECONDS)
	elif powered:
		speed = move_toward(speed, ROCKET_SPEED, 55.0 * dt)
	elif boost > 0.0:
		speed = move_toward(speed, maxf(speed, BOOST_SPEED), 36.0 * dt)
	else:
		var target := minf(34.0, target_speed) if braking else target_speed
		var rate := 62.0 + 1.5 * maxf(0.0, speed - 165.0) if speed > target else 13.0
		speed = move_toward(speed, target, rate * dt)


func _drive(forward_metres: float, lateral_metres: float, dt: float, slip_sway: float) -> float:
	var response := 9.0 if _input != 0.0 else 15.0
	steer += (_input - steer) * (1.0 - exp(-response * dt))
	if _input == 0.0 and absf(steer) < 0.0001:
		steer = 0.0
	var previous_z := road_z
	if forward_metres != 0.0:
		road_z = Road.z_at_distance(Road.metres_at_z(road_z) + forward_metres)
	var offset := lane_x * LANE_WIDTH
	lane_x = clampf(offset + lateral_metres, -PLACEMENT_SIDE_LIMIT, PLACEMENT_SIDE_LIMIT) / LANE_WIDTH
	var room := PLACEMENT_SIDE_LIMIT - offset * signf(_input)
	var turn := steer * smoothstep(0.0, 0.8, room)
	heading = clampf(atan2(turn * PLACEMENT_SPEED, maxf(PLACEMENT_SPEED, speed / 3.6))
		+ slip_sway * 0.35, -MAX_HEADING, MAX_HEADING)
	world_heading = atan(road_slope(road_z)) + heading
	return road_z - previous_z


func _limit_to_roadside(bus_x: float, road_angle: float) -> bool:
	var angle := world_heading - road_angle
	var half_span := BUS_HALF_WIDTH * absf(cos(angle)) + BUS_HALF_LENGTH * absf(sin(angle))
	var limit := Road.DRIVABLE_HALF_WIDTH - (half_span + 0.16) / cos(road_angle)
	var offset := bus_x - road_x(road_z)
	lane_x = clampf(offset, -limit, limit) / LANE_WIDTH
	return absf(offset) > limit


func _update_wheel_contact() -> void:
	shoulder_contact = 0.0
	var s := sin(world_heading)
	var c := cos(world_heading)
	var bus_x := road_x(road_z) + lane_x * LANE_WIDTH
	for wheel in rear_wheels:
		wheel.x = bus_x + wheel.side * BUS_HALF_WIDTH * c + REAR_AXLE_Z * s
		wheel.z = road_z - wheel.side * BUS_HALF_WIDTH * s + REAR_AXLE_Z * c
		wheel.contact = 0.0 if jump_height > 0.0 else _tire_contact(wheel.x, wheel.z)
		if jump_height == 0.0:
			shoulder_contact += wheel.contact + _tire_contact(wheel.x + WHEELBASE * s, wheel.z + WHEELBASE * c)
	shoulder_contact *= 0.25


static func _tire_contact(x: float, z: float) -> float:
	var beyond := absf(x - road_x(z)) - Road.ROAD_HALF_WIDTH
	return clampf(0.5 + beyond / TIRE_WIDTH, 0.0, 1.0)


# Même tirage 32 bits que tests/start-race.cjs, isolé des appels du rendu.
func _random() -> float:
	_random_state = (_random_state * 1664525 + 1013904223) & 0xffffffff
	return float(_random_state) / 4294967296.0


func _pick(items: Array) -> Variant:
	return items[floori(_random() * items.size())]


func _add_object(lane: float, z: float, type: String, properties: Dictionary = {}) -> bool:
	_object_id += 1
	if type == "shield" and _bosses_enabled and not _shield_pickups_unlocked and not _boss_active():
		return false
	if not _boss_active() and Road.is_stop_clearway(road_z + z):
		return false
	var object := {"id": _object_id, "lane": lane, "z": z, "type": type, "passed": false}
	object.merge(properties)
	if _snowplow_contains(road_z + z):
		_record_snowplowed(object, "objects")
	else:
		objects.append(object)
	return true


func _add_road_hazard(lane: float, z: float, type: String) -> void:
	if not _add_object(lane, z, type) or not _road_items:
		return
	_road_hazards_since_shoulder += 1
	if _road_hazards_since_shoulder == ROAD_HAZARDS_PER_SHOULDER_HAZARD:
		_road_hazards_since_shoulder = 0
		var side := 1.0 if hash(Vector2i(course_seed, _wave)) & 1 else -1.0
		_add_object(side * SHOULDER_LANE, z, type, {"shoulder": true})


func _fill_road(ahead := 210.0) -> void:
	if _boss_active():
		boss.fill_road(self)
		return
	while _next_wave - road_z < ahead:
		var z := _next_wave - road_z
		match _wave:
			0:
				_add_road_hazard(0, z, "cone")
				_add_object(-1, z, "boost")
			1:
				_add_road_hazard(-1, z, "oil")
				if _road_items:
					_add_object(0, z, "ticket")
			2:
				_add_road_hazard(1, z, "pothole")
				if _road_items:
					_add_road_loot(-1, z)
			_:
				_add_random_wave(z)
		var previous_wave := _next_wave
		_next_wave += maxf(38.0, 59.0 - _next_wave / 360.0) + _random() * 12.0
		if _next_ramp <= _next_wave - 12.0:
			var ramp_z := maxf(_next_ramp, previous_wave + 12.0)
			_add_object(_random() * 2.0 - 1.0, ramp_z - road_z, "ramp")
			_next_ramp = ramp_z + 115.0 + _random() * 60.0
		_wave += 1


func _add_random_wave(z: float) -> void:
	var safe: int = _pick(LANES)
	var others := LANES.duplicate()
	others.erase(safe)
	var lane: int = _pick(others)
	var hazard: String = _pick(HAZARDS)
	var item_wave := _wave % 9 if _road_items else -1
	var lane_count := 1
	# Le tirage des obstacles rares ne déplace pas la suite aléatoire des vagues.
	var rare_roll := hash(Vector2i(course_seed ^ 0x4c957f2d, _wave)) % RARE_HAZARD_ROLLS
	var rare_wave := item_wave >= 0 and item_wave != 7 and _next_wave >= 250.0
	if item_wave == 4:
		lane_count = 1 + floori(_random() * LANES.size())
		var center := float(lane)
		match lane_count:
			2:
				# Les deux voies couvertes sont contiguës, donc la voie libre est latérale.
				if safe == 0:
					safe = -lane
				center = -0.5 * safe
			3:
				center = 0.0
		_add_object(center, z, "radar", {"lane_count": lane_count, "speed_limit": _pick(RADAR_LIMITS)})
	elif rare_wave and rare_roll < RARE_HAZARDS.size():
		_add_object(lane, z, RARE_HAZARDS[rare_roll])
	elif rare_wave and rare_roll == RARE_HAZARDS.size() and _oil_spills_unlocked:
		_add_road_hazard(lane, z, OIL_SPILL)
	else:
		_add_road_hazard(lane, z, "rockfall" if item_wave == 7 else hazard)
	if lane_count == LANES.size():
		return
	if lane_count == 1 and _random() < minf(0.72, 0.18 + _next_wave / 5200.0):
		others.erase(lane)
		_add_road_hazard(others[0], z, _pick(HAZARDS))
	if _road_items:
		_add_road_loot(safe, z)
	# Le parcours de référence BS3 conserve ses apparitions programmées.
	elif _wave % 12 == 6:
		_add_object(safe, z, "repair")
	elif _wave % 3 == 0:
		_add_object(safe, z, "boost")
	elif _next_wave >= _next_rocket:
		_add_object(safe, z, "rocket")
		_next_rocket = _next_wave + 900.0 + _random() * 500.0


func _add_road_loot(lane: float, z: float) -> void:
	if Road.is_stop_clearway(road_z + z):
		return
	var kind := _roll_road_loot(z)
	if not kind.is_empty():
		_add_object(lane, z, kind)


func _roll_road_loot(z: float) -> String:
	var spawn_z := road_z + z
	var nearby := {}
	# Les objets préchargés réservent assez de place pour un éventuel ramassage.
	for object in objects:
		var kind: String = object.type
		if LOOT_WEIGHTS.has(kind) and not object.passed \
				and absf(z - float(object.z)) < _loot_cooldown(kind) + 2.0 * LOOT_CONTACT_MARGIN:
			nearby[kind] = true
	var eligible: Array[String] = []
	var total_weight := 0
	for kind: String in LOOT_WEIGHTS:
		if nearby.has(kind) or spawn_z - LOOT_CONTACT_MARGIN < _loot_ready_z.get(kind, -INF):
			continue
		if kind == "shield" and _bosses_enabled and not _shield_pickups_unlocked:
			continue
		eligible.append(kind)
		total_weight += int(LOOT_WEIGHTS[kind])
	if total_weight == 0:
		return ""
	var roll := _loot_rng.randi_range(1, total_weight)
	for kind in eligible:
		roll -= int(LOOT_WEIGHTS[kind])
		if roll <= 0:
			return kind
	return ""


static func _loot_cooldown(kind: String) -> float:
	return LOOT_COOLDOWN_OVERRIDES.get(kind, LOOT_COOLDOWN_METRES)


func _check_objects(travel: float) -> void:
	var dodges := 0
	# Un obstacle reste accessible tant que le bus peut revenir à sa hauteur.
	var depth_z := road_z - course_z()
	var bus_x := road_x(road_z) + lane_x * LANE_WIDTH
	for object in objects:
		object.z -= travel
		if not object.passed and object.z <= 4.5 and health > 0 and not alien_transport_active() \
				and not _snowplow_contains(road_z + object.z) \
				and _check_contact(object, bus_x, depth_z):
			dodges += 1
	var kept := 0
	for object in objects:
		if object.z + depth_z > -Road.REAR_VISIBILITY_METRES and not object.get("collected", false):
			if _snowplow_contains(road_z + object.z):
				_record_snowplowed(object, "objects")
			else:
				objects[kept] = object
				kept += 1
	objects.resize(kept)
	if dodges > 0:
		_reward("dodge", 10, 0, dodges)


func _check_contact(object: Dictionary, bus_x: float, depth_z: float) -> bool:
	var z: float = object.z
	var object_z := road_z + z
	var road_angle := atan(road_slope(object_z))
	var offset := road_x(object_z) + float(object.lane) * LANE_WIDTH - bus_x
	var dx := offset * cos(road_angle) - z * sin(road_angle)
	var dz := offset * sin(road_angle) + z * cos(road_angle)
	var type: String = object.type
	var ghost := active_bonus == "ghost"
	if type == "ramp":
		if dz <= 0.0:
			object.passed = true
			if not ghost and jump_height == 0.0 and dz >= -2.6 and absf(dx) <= 1.45 + 0.35:
				_take_off()
		return false
	if type == "radar":
		if dz <= 0.0:
			object.passed = true
			if not ghost and dz >= -2.6 and absf(dx) <= radar_half_width(int(object.get("lane_count", 1))):
				_encounter(object)
		return false
	if _boss_active() and boss.pickup_footprints.has(type):
		var footprint: Vector2 = boss.pickup_footprints[type]
		if jump_height == 0.0 and _touches(dx, dz, world_heading - road_angle, footprint.x, footprint.y):
			object.passed = true
			object.collected = true
			boss.collect(type, self)
		elif z + depth_z < -4.5:
			object.passed = true
		return false
	var dimensions: Array = FOOTPRINTS[type]
	var contact_height: float = CONTACT_HEIGHTS.get(type, 0.0)
	if jump_height <= contact_height and _touches(dx, dz, world_heading - road_angle, dimensions[0], dimensions[1]):
		if type == "alien" and _stop_sign_remaining > 0.0:
			return false
		object.passed = true
		if ghost:
			return false
		object.collected = type not in ["pothole", "rockfall"]
		if IMPACT_DURATIONS.has(type):
			var side := signf(float(object.lane))
			if side == 0.0:
				side = signf(dx)
			if side == 0.0:
				side = 1.0 if int(object.id) % 2 != 0 else -1.0
			impacts.append({"type": type, "x": road_x(object_z) + object.lane * LANE_WIDTH,
				"z": object_z, "yaw": road_angle, "side": side, "speed": speed / 3.6,
				"start": time, "duration": IMPACT_DURATIONS[type]})
		_encounter(object)
	elif z + depth_z < -4.5:
		object.passed = true
		return not ghost and not object.get("shoulder", false) \
			and (type in HAZARDS or type in RARE_HAZARDS or type == "rockfall" or type == OIL_SPILL)
	return false


# Test des rectangles orientés sur les deux axes du bus et les deux axes de l'objet.
static func _touches(dx: float, dz: float, angle: float, width: float, length: float) -> bool:
	var s := sin(angle)
	var c := cos(angle)
	var abs_s := absf(s)
	var abs_c := absf(c)
	return (
		absf(dx) <= width + BUS_HALF_WIDTH * abs_c + BUS_HALF_LENGTH * abs_s
		and absf(dz) <= length + BUS_HALF_WIDTH * abs_s + BUS_HALF_LENGTH * abs_c
		and absf(dx * c - dz * s) <= BUS_HALF_WIDTH + width * abs_c + length * abs_s
		and absf(dx * s + dz * c) <= BUS_HALF_LENGTH + width * abs_s + length * abs_c
	)


func _reward(kind: String, base_points: int, combo_gain := 0, count := 1) -> void:
	combo_hundredths += combo_gain
	@warning_ignore("integer_division")
	var points := (base_points * combo_hundredths + 50) / 100
	_event(kind, points * count)


func _reduce_combo(penalty: int) -> void:
	combo_hundredths = maxi(BASE_COMBO_HUNDREDTHS, combo_hundredths - penalty)


func _event(kind: String, points := 0) -> void:
	points = maxi(points, -floori(distance) - _bonus)
	_bonus += points
	score = floori(distance) + _bonus
	event_happened.emit(kind, points)


func _encounter(object: Dictionary) -> void:
	var type: String = object.type
	if type == "alien" and (_alien_transport != null or boss != null):
		return
	if _road_items and boss == null and LOOT_WEIGHTS.has(type):
		var cooldown_from := Road.z_for_lap(lap + 1) if type == "alien" else road_z
		_loot_ready_z[type] = cooldown_from + _loot_cooldown(type)
	match type:
		"hypnosis":
			_hypnosis_end_distance = distance + HYPNOSIS_METRES
		"stop_sign":
			_stop_sign_entry_speed = speed
			_stop_sign_remaining = STOP_SIGN_SECONDS
			braking = true
			boost = 0.0
			rocket_remaining = 0.0
			rocket_grace = 0.0
		"oil", OIL_SPILL:
			slip = 1.6
			_slide_direction = -1.0 if _random() < 0.5 else 1.0
			speed *= 0.8
		"barrier", "pothole", "rockfall":
			if type == "pothole" and active_bonus == "shock_absorber":
				return
			if rocket_remaining > 0.0 or rocket_grace > 0.0 or _consume_shield():
				return
			_take_damage(0.5 if type == "rockfall" else 0.25)
			if type == "pothole":
				flat = true
			else:
				hit = 0.65
		"boost":
			_clear_active_bonus()
			boost = 4.2
			_reward(type, 100, PICKUP_COMBO_GAIN)
			return
		"repair":
			health = minf(MAX_HEALTH, health + 1.0)
			flat = false
			slip = 0.0
			_reward(type, 70, PICKUP_COMBO_GAIN)
			return
		"ticket":
			_reward(type, 120, PICKUP_COMBO_GAIN)
			return
		"shield":
			_clear_active_bonus()
			shield_active = true
			_reward(type, 50, PICKUP_COMBO_GAIN)
			return
		"spring", "shock_absorber", "ghost", "snowflake":
			_activate_road_bonus(type)
			_reward(type, 50, PICKUP_COMBO_GAIN)
			return
		"bumper":
			bumper_health = 1.0
			_reward(type, 50, PICKUP_COMBO_GAIN)
			return
		"alien":
			_begin_alien_transport()
			_reward(type, 50, PICKUP_COMBO_GAIN)
			return
		"radar":
			if radar_speed_ok(object):
				_reward("radar_clear", 80, 25)
			else:
				_reduce_combo(150)
				_event("speeding", -100)
			return
		"rocket":
			_clear_active_bonus()
			rocket_remaining = 400.0
			rocket_grace = 0.0
			_reward(type, 0, PICKUP_COMBO_GAIN)
			return
	_event(type)
	if health == 0:
		end_run()


func _begin_alien_transport() -> void:
	_alien_transport = AlienRide.new()
	_alien_transport.begin(self)
	_clear_active_bonus()
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	slip = 0.0
	steer = 0.0
	release_controls()


func _activate_road_bonus(kind: String) -> void:
	if kind == "spring":
		spring_ready = true
		return
	_clear_active_bonus()
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	shield_active = false
	slip = 0.0
	if kind == "snowflake":
		snowplow = {"z": road_z, "end_z": road_z + SNOWPLOW_METRES, "start": time,
			"duration": SNOWPLOW_SECONDS, "objects": [], "traffic": []}
	else:
		active_bonus = kind
		bonus_remaining = BONUS_METRES[kind]


func _advance_bonus(travelled_metres: float) -> void:
	if active_bonus.is_empty():
		return
	bonus_remaining = maxf(0.0, bonus_remaining - travelled_metres)
	if is_zero_approx(bonus_remaining):
		_clear_active_bonus()


func _clear_active_bonus() -> void:
	active_bonus = ""
	bonus_remaining = 0.0


func _snowplow_contains(z: float) -> bool:
	return not snowplow.is_empty() and z >= snowplow.z and z <= snowplow.end_z


func _record_snowplowed(item: Dictionary, group: String) -> void:
	var record := item.duplicate()
	record.z += road_z
	record.cleared_at = time
	snowplow[group].append(record)


func _consume_shield() -> bool:
	if not shield_active:
		return false
	shield_active = false
	impacts.append({
		"type": "shield_used", "x": road_x(road_z) + lane_x * LANE_WIDTH, "z": road_z,
		"yaw": world_heading + spin_angle, "height": jump_height,
		"velocity": Vector2(sin(world_heading), cos(world_heading)) * (speed / 3.6),
		"start": time, "duration": SHIELD_BREAK_SECONDS,
	})
	_event("shield_used")
	return true


func _take_off() -> void:
	var has_spring := spring_ready
	spring_ready = false
	if has_spring:
		_jump_scale = SPRING_JUMP_SCALE
	elif active_bonus == "shock_absorber":
		_jump_scale = SHOCK_JUMP_SCALE
	_jump_long = _jump_scale != SHOCK_JUMP_SCALE and speed >= 72.0
	var momentum := clampf((speed - 30.0) / 115.0, 0.0, 1.0)
	_jump_rate = 1.0 / ((0.60 + 0.68 * momentum) * _jump_scale)
	_jump_peak = (1.75 + 2.9 * momentum) * _jump_scale
	jump_height = 0.45 * _jump_scale
	_update_wheel_contact()
	_reward("spring_jump" if has_spring else "jump", 200 if has_spring else 100, 10)


func _set_input(value: float) -> void:
	var previous_direction := signf(_input) if absf(_input) >= 0.12 else 0.0
	_input = value
	var direction := signf(value) if absf(value) >= 0.12 else 0.0
	if _jump_long and _spin_direction == 0.0 and direction != 0.0 and direction != previous_direction:
		_spin_direction = direction
		_spin_duration = clampf((1.0 - _jump_progress) / _jump_rate, 0.28 * _jump_scale, 0.50 * _jump_scale)
		_jump_rate = minf(_jump_rate, (1.0 - _jump_progress) / _spin_duration)
		_reward("spin", 50, 5)


func _advance_jump(dt: float) -> void:
	if jump_height == 0.0:
		return
	_jump_progress = minf(1.0, _jump_progress + dt * _jump_rate)
	jump_height = (0.45 * _jump_scale + 4.0 * _jump_peak * _jump_progress) * (1.0 - _jump_progress)
	if _spin_direction != 0.0:
		_spin_elapsed += dt
		var t := minf(1.0, _spin_elapsed / _spin_duration)
		spin_angle = _spin_direction * TAU * t * t * (3.0 - 2.0 * t)
	if _jump_progress == 1.0:
		_reset_jump()


func _reset_jump() -> void:
	jump_height = 0.0
	spin_angle = 0.0
	_jump_progress = 0.0
	_jump_rate = 0.0
	_jump_peak = 0.0
	_jump_scale = 1.0
	_jump_long = false
	_spin_direction = 0.0
	_spin_duration = 0.0
	_spin_elapsed = 0.0
