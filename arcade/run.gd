extends RefCounted
## Simulation de l'arcade BS3. L'appelant fournit les commandes et le temps écoulé.
## Les distances et les dimensions sont en mètres, speed est en km/h et lane_x en voies.

signal event_happened(kind: String, points: int)
signal radar_speeding(lane: float, absolute_z: float)

const Road = preload("res://arcade/road.gd")
const Career := preload("res://arcade/career.gd")
const PowerUnlocks := preload("res://arcade/power_unlocks.gd")
const Talents := preload("res://arcade/talents.gd")
const Giants := preload("res://arcade/giants.gd")
const Passengers := preload("res://arcade/passengers.gd")
const Traffic = preload("res://arcade/traffic.gd")
const RoadPatterns := preload("res://arcade/road_patterns.gd")
const RoadDensity := preload("res://arcade/road_density.gd")
const Toll := preload("res://arcade/toll.gd")
const RoadHazards := preload("res://arcade/road_hazards.gd")
const AttackSpell := preload("res://arcade/attack_spell.gd")
const EpicSpell := preload("res://arcade/epic_spell.gd")
const TireTracks := preload("res://arcade/tire_tracks.gd")
const BossEncounter = preload("res://arcade/bosses/encounter.gd")
const AlienRide = preload("res://arcade/alien_ride.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const Jackie := preload("res://arcade/bosses/jackie.gd")
const Surfer := preload("res://arcade/bosses/surfer.gd")
const Gwen := preload("res://arcade/bosses/gwen.gd")
const Michu := preload("res://arcade/bosses/michu.gd")
const CoopContact := preload("res://arcade/coop_contact.gd")
const BOSS_INTERVAL := 10
const TAXI_BOSS_LAP := BOSS_INTERVAL
const SNOWPLOW_BOSS_LAP := 2 * BOSS_INTERVAL
const ALIEN_BOSS_LAP := 3 * BOSS_INTERVAL
const SPIDER_BOSS_LAP := 4 * BOSS_INTERVAL
const JACKIE_BOSS_LAP := 5 * BOSS_INTERVAL
const SURFER_BOSS_LAP := 6 * BOSS_INTERVAL
const GWEN_BOSS_LAP := 7 * BOSS_INTERVAL
const BOSS_SCHEDULE := {
	TAXI_BOSS_LAP: preload("res://arcade/bosses/taxi.gd"),
	SNOWPLOW_BOSS_LAP: preload("res://arcade/bosses/snowplow.gd"),
	ALIEN_BOSS_LAP: preload("res://arcade/bosses/alien.gd"),
	SPIDER_BOSS_LAP: Spider,
	JACKIE_BOSS_LAP: Jackie,
	SURFER_BOSS_LAP: Surfer,
	GWEN_BOSS_LAP: Gwen,
}
const MICHU_INFRACTIONS := 20
const MICHU_DEBUG_LAP := 2
const MAX_LEVEL_TEST_LAPS := 999
const BOSS_APPROACH_SPEED := 42.0
const BOSS_OUTRO_SPEED := 78.0
const CINEMATIC_PHASES := ["stopping", "crashing", "boss_intro", "boss_dialogue", "boss_outro", "respawning"]
const LANE_WIDTH := Road.LANE_WIDTH
const MAX_HEALTH := 3.0
const BUS_HALF_WIDTH := 1.16
const BUS_HALF_LENGTH := 2.54
const WHEELBASE := 3.09
const REAR_AXLE_Z := -1.55
const TIRE_WIDTH := 0.29
const MAX_HEADING := 0.54
const DODGE_SECONDS := 0.30
const DODGE_YAW := 0.24
const DODGE_WINDOW := 5.0
const SLIP_SECONDS := 1.6
const BASE_COACH_LENGTH := 5.23 # Longueur de L’Alpin dans le catalogue.
const MAX_DEPTH_OFFSET := 2.5 * BASE_COACH_LENGTH
const SOLO_DEPTH_OFFSET := 0.08
const PLACEMENT_SPEED := 8.0
const INTRO_SECONDS := 3.2
const LAUNCH_WAIT := 0.65
const INITIAL_TARGET_SPEED := 70.0
const MAX_TARGET_SPEED := 90.0
const TARGET_SPEED_RATE := 40.0
const SHOULDER_SPEED_FACTOR := 0.70
const BRAKE_SECONDS := 3.0
const OUTRO_SECONDS := 4.5
const CRASH_SECONDS := 3.0
const CRASH_TOUCHDOWN := 0.64
const STOP_REQUEST_FAR := 120.0
const STOP_REQUEST_NEAR := 20.0
const STOP_REJOIN_METRES := 22.0
const STOP_REJOIN_SECONDS := 3.2
const SCENIC_CRUISE_SPEED := 52.0
const SCENIC_STOP_APPROACH := 75.0
const SPRING_JUMP_SCALE := 2.25
const SPRING_JUMP_SECONDS := 2.45
const SPRING_JUMP_HEIGHT := 7.5
const DOUBLE_JUMP_HEIGHT := 9.0
const MAX_JUMP_METRES := 120.0
const SHOCK_JUMP_SCALE := 0.25
const SPIN_SECONDS := 0.46
const MIN_SPIN_SECONDS := 0.34
const SPIN_BUFFER_SECONDS := 0.14
const SPIN_THRESHOLD := 0.25
const BOOST_SPEED := 129.0
const ROCKET_SPEED := 300.0
const RADAR_HEIGHT := 5.395
const DEFAULT_RADAR_LIMIT := 65
const RADAR_LIMITS := [40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90]
const HYPNOSIS_METRES := 150.0
const WARP_METRES := 100.0
const STOP_SIGN_SECONDS := 2.0
const SHIELD_BREAK_SECONDS := 0.62
const SNOWPLOW_METRES := 80.0
const SNOWPLOW_HALF_LANES := 1.0
const SNOWPLOW_SPEED_KMH := 180.0
const SNOWPLOW_SECONDS := SNOWPLOW_METRES / (SNOWPLOW_SPEED_KMH / 3.6)
const SNOWPLOW_FLIGHT_SECONDS := 1.55
const MAX_SPELL_CAPACITY := Talents.BASE_SPELL_CAPACITY + Talents.LIMITS.capacity
const ULTRA_SPELLS := [AttackSpell.ULTRA_EAGLE] + EpicSpell.ULTRAS
const EPIC_SPELLS := ULTRA_SPELLS + [EpicSpell.GIGA]
const SPELLS := ["snowflake", "alien", "balloon", "jump", "double_jump", "magnet", "super_magnet", "rocket"] \
	+ AttackSpell.KINDS + EpicSpell.KINDS
# Pouvoirs marqués « Oui » dans la colonne AIRSTYLE. Le tirage des figures
# est indépendant des poids et des délais d’apparition sur la route.
const AIRSTYLE_REWARDS := {
	"C": ["spring", "shield", "bumper", AttackSpell.EAGLE, AttackSpell.BIKE, Surfer.BALL, "jump", "balloon"],
	"U": ["warp", "super_spring", "double_jump", AttackSpell.SAW, "magnet", AttackSpell.SUPER_BIKE, AttackSpell.SUPER_EAGLE],
	"R": ["super_shield", "snowflake", "alien", "super_magnet", AttackSpell.SUPER_SAW, "rocket", AttackSpell.MEGA_EAGLE],
	"EPIC": EPIC_SPELLS,
}
const MAGNET_RADIUS := 2.5 * LANE_WIDTH
const MAGNET_SECONDS := 3.0
const SPELL_FINISH_SECONDS := 0.12
const BALLOON_SECONDS := 4.0
const BALLOON_TRANSITION_SECONDS := 0.52
const BALLOON_HEIGHT := RADAR_HEIGHT + 1.10
const BALLOON_BURST_AT := BALLOON_SECONDS - 0.60
const BALLOON_TOUCHDOWN := BALLOON_SECONDS - 0.20
const BASE_COMBO_HUNDREDTHS := 100
const PICKUP_COMBO_GAIN := 5
const SHOULDER_COMBO_METRES := 10.0
const SHOULDER_COMBO_PENALTY := 10
const LANES := [-1, 0, 1]
const COOP_LANES := [-2, -1, 0, 1, 2]
const HAZARDS := ["cone", "barrier", "oil", "pothole"]
const OIL_SPILL := "oil_spill"
const RARE_HAZARDS := ["hypnosis", "stop_sign"]
const RARE_HAZARD_ROLLS := 40
const BASIC_LOOT: Array[String] = ["boost", "repair", "rocket"]
# Les ULTRA et le GIGA sont exclusivement attribués à l’atterrissage.
const LOOT_WEIGHTS := {
	"boost": 24, "ticket": 20, "spring": 13, "shock_absorber": 12, "repair": 9,
	"bumper": 7, "shield": 5, "snowflake": 1, "ghost": 3, "balloon": 5, "rocket": 2, "alien": 1,
	AttackSpell.SAW: 3, AttackSpell.EAGLE: 5, Surfer.BALL: 5,
	"warp": 3, "super_spring": 3, "super_shield": 1,
	"jump": 5, "double_jump": 3, "magnet": 3, "super_magnet": 1,
	AttackSpell.BIKE: 5, AttackSpell.SUPER_BIKE: 3, AttackSpell.SUPER_EAGLE: 3,
	AttackSpell.MEGA_EAGLE: 1, AttackSpell.SUPER_SAW: 1,
}
const LOOT_COOLDOWN_METRES := 160.0
const LOOT_COOLDOWN_OVERRIDES := {
	"bumper": 220.0, "shield": 220.0, "snowflake": 220.0, "ghost": 240.0,
	"balloon": 260.0, "rocket": 500.0, "alien": 650.0,
	AttackSpell.SAW: 300.0, AttackSpell.EAGLE: 300.0, Surfer.BALL: 300.0,
	"warp": 300.0, "super_spring": 420.0, "super_shield": 550.0,
	"double_jump": 300.0, "magnet": 300.0, "super_magnet": 500.0,
	AttackSpell.BIKE: 220.0, AttackSpell.SUPER_BIKE: 300.0, AttackSpell.SUPER_EAGLE: 350.0,
	AttackSpell.MEGA_EAGLE: 520.0, AttackSpell.SUPER_SAW: 500.0,
}
# La prise peut avoir lieu quelques mètres avant ou après la position de l’objet.
const LOOT_CONTACT_MARGIN := 6.0
const BONUS_METRES := {"shock_absorber": 300.0, "ghost": 200.0}
const BIOMES := ["hills", "village", "forest", "mesa", "desert", "beach", "bridge", "city", "snow"]
const PERIODS := ["Matin", "Journée", "Fin de journée", "Nuit"]
const LIGHT_CYCLE_SECONDS := 280.0
const LIGHT_PHASES := 4.0
const LIGHT_PERIOD_STARTS := [0.0, 56.0, 175.0, 210.0]
const LIGHT_NOON_PHASE := 1.27
const LIGHT_NOON_SECONDS := LIGHT_CYCLE_SECONDS * LIGHT_NOON_PHASE / LIGHT_PHASES
const CLEAR_NIGHT_PHASE := 3.42
const LIGHT_DAY_HOURS := 24.0
const PUDDLE_FOOTPRINT := [1.12, 0.97]
const IMPACT_DURATIONS := {
	"cone": 0.95, "barrier": 0.76, "oil": 0.68, OIL_SPILL: 0.68,
	"hypnosis": 0.75, "stop_sign": 0.80, "repair": 0.85, "boost": 0.50,
	"ticket": 0.50, "shield": 0.85, "spring": 0.62, "shock_absorber": 0.62, "bumper": 0.68,
}
const FOOTPRINTS := {
	"cone": [0.46, 0.44], "barrier": [1.12, 0.35], "oil": PUDDLE_FOOTPRINT,
	"pothole": [1.12, 0.97], "boost": [0.57, 0.20], "repair": [0.56, 0.32],
	"rocket": [0.76, 0.55], "ticket": [0.85, 0.15], "shield": [0.76, 0.18],
	"spring": [0.58, 0.24], "shock_absorber": [0.58, 0.24], "snowflake": [0.64, 0.24],
	"ghost": [0.60, 0.24], "bumper": [0.76, 0.18],
	"rockfall": [1.15, 0.78], "alien": [0.64, 0.32], "balloon": [0.65, 0.40],
	"hypnosis": [1.10, 0.17], "stop_sign": [0.96, 0.26], OIL_SPILL: PUDDLE_FOOTPRINT,
	Jackie.HOTDOG: [0.92, 0.40],
	Surfer.BALL: [Surfer.BALL_RADIUS, Surfer.BALL_RADIUS],
	AttackSpell.SAW: [0.82, 0.35], AttackSpell.EAGLE: [0.78, 0.70],
	"warp": [0.74, 0.32], "super_spring": [0.65, 0.32], "super_shield": [0.78, 0.24],
	"jump": [0.68, 0.32], "double_jump": [0.68, 0.32], "magnet": [0.73, 0.35], "super_magnet": [0.73, 0.35],
	AttackSpell.BIKE: [0.82, 0.35], AttackSpell.SUPER_BIKE: [0.82, 0.35], AttackSpell.SUPER_SAW: [0.82, 0.35],
	AttackSpell.SUPER_EAGLE: [0.78, 0.70], AttackSpell.MEGA_EAGLE: [0.78, 0.70],
}
const CONTACT_HEIGHTS := {"rockfall": 1.12, "hypnosis": 2.42, "stop_sign": 2.86}

var road_z := 0.0
var lane_x := 0.0
var depth_offset := 0.0
var world_heading := 0.0
var heading := 0.0
var steer := 0.0
var guidance_enabled := false
var dodging: bool:
	get: return _dodge_lanes != 0.0
var shoulder_contact := 0.0
var rear_wheels: Array[Dictionary] = [{"side": -1.0}, {"side": 1.0}]
var impacts: Array[Dictionary] = []
var tire_tracks := TireTracks.new()
var hit := 0.0
var speed := INITIAL_TARGET_SPEED
var target_speed := INITIAL_TARGET_SPEED
var gear := 4
var rpm := 2810
var distance := 0.0
var time := 0.0
# Le benchmark dispose d'une horloge d'éclairage indépendante de ses effets.
var lighting_time_override := -1.0
var health := MAX_HEALTH
var score := 0
var combo_hundredths := BASE_COMBO_HUNDREDTHS
var lap := 1
var lap_progress := 0.0
var difficulty_percent: int:
	get: return world_driver()._difficulty_percent
var peak_difficulty: int:
	get: return world_driver()._peak_difficulty
var speedrun_ms: int:
	get: return world_driver()._speedrun_ms
var toll: Toll:
	get: return world_driver()._toll
var biome: String = BIOMES[0]
var period: String:
	get:
		if is_clear_night():
			return PERIODS.back()
		var cycle_time := fposmod(lighting_time(), LIGHT_CYCLE_SECONDS)
		return PERIODS[LIGHT_PERIOD_STARTS.bsearch(cycle_time, false) - 1]
var boss: BossEncounter:
	get: return world_driver()._boss
	set(value): _boss = value
var defeated_boss: BossEncounter:
	get: return world_driver()._defeated_boss
	set(value): _defeated_boss = value
var michu_lap: int:
	get: return world_driver()._michu_lap
var debug_boss_lap := 0
var debug_giant_id := ""
var objects: Array[Dictionary]:
	get: return _local_road_items(world_driver()._objects)
var _traffic := Traffic.new()
var traffic: Array[Dictionary]:
	get: return _local_road_items(world_driver()._traffic.vehicles)
var lanes := LANES
var road_half_width := Road.ROAD_HALF_WIDTH
var drivable_half_width := Road.DRIVABLE_HALF_WIDTH
var stop_lane := Road.STOP_LANE
var player_index := 0
var player_count := 1
var coach_contact_size := 2.0 * Vector2(BUS_HALF_WIDTH, BUS_HALF_LENGTH)
var finished := false
var sequence := 0
# Les transitions de boss changent la séquence mais conservent le même parcours.
var route_sequence := 0
# Identité du parcours coop, indépendante du bus qui porte la simulation.
var shared_route: RefCounted
var course_seed := 0
var career := false
var quests := Career.new()
var powers := PowerUnlocks.new()
var talent_ranks := {}
var scenic := false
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
var jump_height := 0.0
var jump_progress: float:
	get: return _jump_progress
var jump_scale: float:
	get: return _jump_scale
var can_spin: bool:
	get: return spin_axis == Vector3.ZERO and _airtime_left() >= MIN_SPIN_SECONDS
var spin_axis := Vector3.ZERO
var spin_angle := 0.0
var spin_points := 0
var airstyle_count := 0
var airstyle_figures := 0
var airstyle_reward := ""
var airstyle_rarity := ""
var airstyle_pending: Array[String] = []
var _airstyle_draws := 0
var boost := 0.0
var rocket_remaining := 0.0
var rocket_grace := 0.0
var shield_active := false
var spring_ready := false
var super_shield_charges := 0
var super_spring_charges := 0
var active_bonus := ""
var bonus_remaining := 0.0
var spell_queue: Array[String] = []
# Seules les sauvegardes de l’ancienne file à six places peuvent avoir un surplus.
var _legacy_spells: Array[String] = []
var active_spell := ""
var balloon_elapsed: float:
	get: return time - _spell_started if active_spell == "balloon" and _spell_finished_at < 0.0 else -1.0
var attack_spell: AttackSpell
var epic: Dictionary = {}
var spell_completed := 0
var spell_progress: float:
	get:
		match active_spell:
			"snowflake":
				return 1.0 if snowplow.is_empty() else clampf((time - _spell_started) / snowplow.duration, 0.0, 1.0)
			"alien":
				var transport: AlienRide = world_driver()._alien_transport
				return 1.0 if transport == null else transport.spell_progress()
			"balloon":
				return clampf((time - _spell_started) / BALLOON_SECONDS, 0.0, 1.0)
			"jump", "double_jump":
				return 1.0 if jump_height <= 0.0 else jump_progress
			_ when active_spell in EpicSpell.KINDS:
				return 1.0 if epic.is_empty() else epic.age / epic.duration
			_ when active_spell in AttackSpell.KINDS:
				if active_spell == Surfer.BALL and boss is Surfer:
					return clampf((time - _spell_started) / Surfer.RETURN_SECONDS, 0.0, 1.0)
				return 1.0 if attack_spell == null else attack_spell.progress
		return 0.0
var hypnosis_distance_remaining: float:
	get: return maxf(0.0, _hypnosis_end_distance - distance)
var bumper_health := 0.0
var last_damage_to_hearts := 0.0
var last_damage_to_bumper := 0.0
var snowplow: Dictionary = {}
var alien_ride: Dictionary:
	get:
		var transport := _current_alien_transport()
		return transport.pose if transport != null else {}
var slip := 0.0
var flat := false

var _road_items := true
var _bosses_enabled := true
var _oil_spills_unlocked := false
var _random_state := 0
var _placement_rng := RandomNumberGenerator.new()
var _loot_rng := RandomNumberGenerator.new()
var _loot_ready_z: Dictionary[String, float] = {}
var _rocket_roll_lap := 0
var _scenery_seed := 0
var _scenery_state := 0
var _fixed_laps := 0
var _lap_biomes: Array[String] = ["hills"]
var _boss_lap_biomes: Dictionary[int, String] = {}
var _held_lap_markers := PackedInt32Array()
var _pending_bosses: Array[Script] = []
var _pending_boss_lap := 0
var _infractions := 0
var _michu_lap := 0
var _difficulty_percent := RoadDensity.START_PERCENT:
	set(value):
		_difficulty_percent = value
		_peak_difficulty = maxi(_peak_difficulty, value)
var _peak_difficulty := RoadDensity.START_PERCENT
var _boss_wins := PackedStringArray()
var _speedrun_start := 0.0
var _speedrun_ms := 0
var _toll: Toll
var _alien_transport: AlienRide
var _spell_started := 0.0
var _spell_finished_at := -1.0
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
var _recent_patterns := PackedInt32Array()
var _next_road_item_z := 0.0
var _object_id := 0
var _bonus := 0
var _shoulder_metres := 0.0
var _input := 0.0
var _lane_motion := 0.0
var _dodge_lanes := 0.0
var _dodge_forced := false
var _dodge_progress := 0.0
var _dodge_entry_heading := 0.0
var _recent_dodges := PackedFloat64Array()
var _slip_scale := 1.0
var _slide_direction := 1.0
var _jump_progress := 0.0
var _jump_start_height := 0.0
var _jump_rate := 0.0
var _jump_peak := 0.0
var _jump_scale := 1.0
var _held_axes := Vector2.ZERO
var _queued_spin := Vector3.ZERO
var _spin_elapsed := 0.0
var _spin_duration := 0.0
var _boss: BossEncounter
var _defeated_boss: BossEncounter
var _objects: Array[Dictionary] = []
var _passed_objects: Dictionary[int, bool] = {}
var _lighting_time_offset := 0.0
var _debug_lighting_boss: BossEncounter
var _max_depth_offset := SOLO_DEPTH_OFFSET
var _world_driver: WeakRef
var _teammate: WeakRef
var _partner_steering := 0.0
var _partner_depth := 0.0
var _partner_motion_time := 0.0
var _coach_contact := CoopContact.new()
var _defer_warps := false
var _pending_warps := 0


func _init(with_road_items := true, with_bosses := true, wide_road := false) -> void:
	_road_items = with_road_items
	_bosses_enabled = with_bosses
	if wide_road:
		_max_depth_offset = MAX_DEPTH_OFFSET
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
	_placement_rng = previous._placement_rng
	_loot_rng = previous._loot_rng
	_loot_ready_z = previous._loot_ready_z
	_lap_biomes = previous._lap_biomes
	_boss_lap_biomes = previous._boss_lap_biomes
	_held_lap_markers = previous._held_lap_markers
	_recent_patterns = previous._recent_patterns


func _shift_road_items(delta: float) -> void:
	# Les objets et le trafic sont relatifs au pilote, les apparitions à venir sont absolues.
	for items in [_objects, _traffic.vehicles]:
		for item in items:
			item.z += delta


func _take_shared_road(previous) -> void:
	_coach_contact.reset()
	_lighting_time_offset = previous.lighting_time() - time
	_debug_lighting_boss = previous._debug_lighting_boss
	# Les objets restent dans le même monde lorsque le bus qui fixe son origine change.
	var delta: float = previous.road_z - road_z
	if previous._alien_transport != null and not previous.alien_transport_active():
		_alien_transport = previous._alien_transport
		_alien_transport.rebase_departure(-delta)
		previous._alien_transport = null
	_objects = previous._objects
	_traffic = previous._traffic
	_shift_road_items(delta)
	var empty_objects: Array[Dictionary] = []
	previous._objects = empty_objects
	previous._traffic = Traffic.new()
	# Garder aussi la réserve du partenaire déterministe pour les sauvegardes.
	previous._traffic.reset(course_seed)
	_random_state = previous._random_state
	_share_road_generators(previous)
	_scenery_state = previous._scenery_state
	_fixed_laps = previous._fixed_laps
	lap = previous.lap
	_difficulty_percent = previous._difficulty_percent
	_peak_difficulty = previous._peak_difficulty
	_boss_wins = previous._boss_wins.duplicate()
	_speedrun_ms = previous._speedrun_ms
	_toll = previous._toll
	# Les horloges des deux bus peuvent diverger pendant un arrêt ou un retour.
	_speedrun_start = previous._speedrun_start + (time - previous.time)
	if _toll != null:
		_toll.rebase_time(time - previous.time)
	previous._toll = null
	_pending_bosses.assign(previous._pending_bosses)
	_pending_boss_lap = previous._pending_boss_lap
	_infractions = previous._infractions
	_michu_lap = previous._michu_lap
	previous._pending_bosses.clear()
	previous._pending_boss_lap = 0
	_oil_spills_unlocked = previous._oil_spills_unlocked
	_next_road_item_z = previous._next_road_item_z
	_object_id = previous._object_id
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


static func road_x(z: float) -> float:
	return Road.road_x(z)


static func road_slope(z: float) -> float:
	return Road.road_slope(z)


static func radar_half_width(lane_count: int) -> float:
	return lane_count * LANE_WIDTH * 0.5


static func ramp_half_width(lane_count: int) -> float:
	return lane_count * LANE_WIDTH * 0.5 if lane_count > 1 else 1.8


func _radar_margin(radar: Dictionary) -> int:
	return int(radar.get("speed_limit", DEFAULT_RADAR_LIMIT)) - roundi(speed)


func radar_speed_ok(radar: Dictionary) -> bool:
	var margin := _radar_margin(radar)
	return margin > 0 if boss is Michu else margin >= 0


func course_z() -> float:
	return road_z if depth_offset == 0.0 else Road.z_at_distance(Road.metres_at_z(road_z) - depth_offset)


## Les sections de décor et les quais suivent les bornes physiques, espacées d'un kilomètre.
func road_lap() -> int:
	return Road.lap_at_z(course_z())


## Un tour de jeu peut couvrir plusieurs sections physiques pendant un boss.
func lap_for_road_marker(marker: int) -> int:
	var driver = world_driver()
	var level: int = marker - driver._held_lap_markers.bsearch(marker, false)
	return mini(level, driver.lap) if driver.boss != null else level


## Le tracé se prévoit à partir des bornes logiques, y compris au-delà du bus.
func toll_z_at(absolute_z: float) -> float:
	var driver = world_driver()
	if driver.scenic:
		return INF
	var marker := Road.lap_at_z(absolute_z)
	var gate := toll
	if gate != null and gate.marker == marker:
		return gate.z
	if driver.debug_boss_lap > 0 or (driver.boss != null and marker >= driver.lap + driver._held_lap_markers.size()):
		return INF
	var held: PackedInt32Array = driver._held_lap_markers
	var preceding := held.bsearch(marker)
	if (preceding < held.size() and held[preceding] == marker) or (marker - preceding) % Toll.LAP_INTERVAL != 0:
		return INF
	return Toll.gate_z(marker)


func toll_choice_available() -> bool:
	var gate := toll
	return gate != null and not gate.sides.has(player_index) \
		and road_z >= gate.z + Toll.APPROACH and road_z < gate.z


func toll_clearway_at(absolute_z: float) -> bool:
	var relative_z := absolute_z - toll_z_at(absolute_z)
	return relative_z >= Toll.CLEAR_FROM and relative_z <= Toll.CLEAR_TO


func difficulty_at(absolute_z: float) -> int:
	var driver = world_driver()
	var level := lap_for_road_marker(Road.lap_at_z(absolute_z))
	return difficulty_percent + maxi(0, RoadDensity.automatic_gain(level) - RoadDensity.automatic_gain(driver.lap))


func _road_z_at_course(reference_z: float) -> float:
	return reference_z if depth_offset == 0.0 else Road.z_at_distance(Road.metres_at_z(reference_z) + depth_offset)


func start(seed_value: int, cinematic := false, start_lane := 0.0, lighting_start := LIGHT_NOON_SECONDS,
		ranks: Variant = null, completed_quests := {}, unlocked_powers: Array[String] = []) -> void:
	_reset_start(seed_value, cinematic, start_lane, lighting_start, 0)
	powers.inherited.assign(unlocked_powers)
	# Seul le départ d’une carrière solo fournit les rangs, même à zéro.
	if player_count == 1 and ranks is Dictionary and Talents.valid_ranks(ranks):
		career = true
		talent_ranks.assign(ranks)
		quests.begin(completed_quests, score)
	_fill_road()


func start_scenic(seed_value: int) -> void:
	_reset_start(seed_value, false, lanes.back(), 0.0, 0)
	scenic = true
	target_speed = SCENIC_CRUISE_SPEED
	speed = target_speed
	_update_drive_engine()


func start_level_test(completed_laps: int, seed_value: int) -> void:
	_reset_start(seed_value, false, 0.0, LIGHT_NOON_SECONDS, clampi(completed_laps, 0, MAX_LEVEL_TEST_LAPS))
	restore_past_bosses(lap - 1)
	var encounter := _boss_for_lap(lap)
	if encounter != null:
		_queue_lap_boss(encounter)
		_start_pending_boss()
	if boss == null:
		_fill_road()


func restore_past_bosses(completed_laps: int) -> void:
	# Level Test et sauvegardes antérieures au suivi des victoires.
	if not _bosses_enabled or debug_boss_lap > 0:
		return
	for number: int in BOSS_SCHEDULE:
		var definition: Script = BOSS_SCHEDULE[number]
		if number <= completed_laps and definition not in _pending_bosses \
				and (boss == null or boss.get_script() != definition or phase == "boss_outro"):
			powers.defeat(definition.new().id)


func _reset_start(seed_value: int, cinematic: bool, start_lane: float, lighting_start: float,
	completed_laps: int, start_offset := 0.0) -> void:
	_invalidate_route()
	course_seed = seed_value & 0xffffffff
	career = false
	quests = Career.new()
	powers = PowerUnlocks.new()
	talent_ranks = {}
	_rocket_roll_lap = 0
	_recent_dodges.clear()
	_slip_scale = 1.0
	scenic = false
	_random_state = course_seed
	_placement_rng.seed = course_seed ^ 0x7f4a7c15
	_loot_rng.seed = course_seed ^ 0x9e3779b9
	_loot_ready_z.clear()
	_scenery_seed = (_random_state ^ 0x6d2b79f5) & 0xffffffff
	_scenery_state = _scenery_seed
	_fixed_laps = 0
	_lap_biomes = ["hills"]
	_boss_lap_biomes.clear()
	_held_lap_markers = PackedInt32Array()
	_pending_bosses.clear()
	_pending_boss_lap = 0
	_infractions = 0
	_michu_lap = 0
	_alien_transport = null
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
	target_speed = INITIAL_TARGET_SPEED
	lap = completed_laps + 1
	_peak_difficulty = RoadDensity.START_PERCENT
	_difficulty_percent = RoadDensity.START_PERCENT + RoadDensity.automatic_gain(lap)
	_boss_wins.clear()
	# Le chrono part à la prise de contrôle, avec ou sans cinématique de départ.
	_speedrun_start = INTRO_SECONDS if cinematic else 0.0
	_speedrun_ms = 0
	_toll = Toll.new(lap) if lap % Toll.LAP_INTERVAL == 0 else null
	var start_z := Road.z_at_distance(completed_laps * Road.LAP_METRES + start_offset)
	road_z = start_z - target_speed * (INTRO_SECONDS - LAUNCH_WAIT) / 7.2 if cinematic else start_z
	_traffic.reset(course_seed, start_z)
	lane_x = start_lane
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
	passengers = Passengers.new()
	served_stop_lap = 0
	distance = 0.0
	time = 0.0
	lighting_time_override = -1.0
	_lighting_time_offset = lighting_start
	_debug_lighting_boss = null
	health = MAX_HEALTH
	score = 0
	combo_hundredths = BASE_COMBO_HUNDREDTHS
	lap_progress = start_offset / Road.LAP_METRES
	biome = biome_for_lap(lap) if completed_laps > 0 else BIOMES[0]
	finished = false
	_objects.clear()
	_passed_objects.clear()
	_coach_contact.reset()
	impacts.clear()
	tire_tracks.reset()
	hit = 0.0
	_reset_jump()
	airstyle_figures = 0
	airstyle_reward = ""
	airstyle_rarity = ""
	_airstyle_draws = 0
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	shield_active = false
	spring_ready = false
	super_shield_charges = 0
	super_spring_charges = 0
	_oil_spills_unlocked = _bosses_enabled and completed_laps >= SPIDER_BOSS_LAP
	_clear_active_bonus()
	_clear_spells()
	bumper_health = 0.0
	last_damage_to_hearts = 0.0
	last_damage_to_bumper = 0.0
	snowplow.clear()
	slip = 0.0
	flat = false
	_bonus = 0
	_shoulder_metres = 0.0
	_object_id = 0
	_input = 0.0
	_held_axes = Vector2.ZERO
	_lane_motion = 0.0
	_dodge_lanes = 0.0
	_dodge_forced = false
	_slide_direction = 1.0
	_recent_patterns.clear()
	_next_road_item_z = start_z + _placement_rng.randf_range(42.0, 65.0)
	_update_wheel_contact()


static func debug_bosses() -> Dictionary:
	# La borne d’essai de Michu ne réserve aucun tour en course.
	var catalog := BOSS_SCHEDULE.duplicate()
	catalog[MICHU_DEBUG_LAP] = Michu
	return catalog


func start_boss_debug(boss_lap: int, seed_value: int) -> bool:
	var encounter: Script = debug_bosses().get(boss_lap)
	if encounter == null:
		return false
	start(seed_value)
	debug_boss_lap = boss_lap
	lap = boss_lap
	_difficulty_percent = RoadDensity.START_PERCENT + RoadDensity.automatic_gain(lap)
	road_z = Road.z_for_lap(lap)
	world_heading = atan(road_slope(road_z))
	_update_wheel_contact()
	# Initialise les destinations précédentes avant de prolonger le biome du combat.
	biome_for_lap(lap)
	_begin_boss(encounter)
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
	_fill_road()
	return true


func giant_distance() -> float:
	if lap < Giants.FIRST_LAP or (lap - Giants.FIRST_LAP) % Giants.INTERVAL != 0:
		return INF
	var marker := road_lap()
	if giant_for_lap(marker).is_empty():
		return INF
	return Giants.center_metres(marker) - Road.metres_at_z(course_z())


func giant_for_lap(marker: int) -> Dictionary:
	var driver = world_driver()
	if driver != self:
		return driver.giant_for_lap(marker)
	var level := lap_for_road_marker(marker)
	if _boss_lap_biomes.has(marker) or level == _michu_lap:
		return {}
	return _giant_for_level(level)


func _giant_for_level(level: int) -> Dictionary:
	# La promenade et les étapes imposées du benchmark ont leur propre itinéraire.
	if scenic or level <= _fixed_laps or debug_boss_lap > 0 or boss != null:
		return {}
	if level == Giants.FIRST_LAP and not debug_giant_id.is_empty():
		return Giants.find(debug_giant_id)
	return Giants.for_level(level)


func biome_for_lap(number: int) -> String:
	var driver = world_driver()
	if driver != self:
		return driver.biome_for_lap(number)
	if scenic:
		return BIOMES[posmod(maxi(0, number - 1), BIOMES.size())]
	if boss != null and number >= lap + _held_lap_markers.size():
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
	var level := lap_for_road_marker(number)
	if not _pending_bosses.is_empty() and level == _pending_boss_lap:
		return _pending_bosses.front().BIOME
	var encounter := _boss_for_lap(level)
	if encounter != null:
		return encounter.BIOME
	# Conserver le tirage ordinaire pour ne pas décaler les paysages suivants.
	var giant := _giant_for_level(level)
	return giant.biome if not giant.is_empty() else _lap_biomes[maxi(1, number) - 1]


func stop_side(number: int) -> int:
	if scenic:
		return 1
	return 1 if hash(Vector2i(course_seed, number)) & 1 else -1


func stop_passengers(number: int) -> int:
	return 1 + (hash(Vector2i(course_seed, number)) >> 1) % Passengers.GROUP_MAX


func can_request_stop() -> bool:
	if phase != "driving" or boss != null or alien_transport_active() \
			or _stop_sign_remaining > 0.0:
		return false
	var marker := road_lap()
	if marker <= served_stop_lap:
		return false
	var approach_z := road_z if _teammate == null else course_z()
	var ahead := Road.stop_z(marker) - approach_z
	return ahead >= STOP_REQUEST_NEAR and ahead <= STOP_REQUEST_FAR


func set_route(ids: Array) -> void:
	# Le benchmark impose les destinations de ses étapes.
	for id in ids:
		if not id in BIOMES:
			push_error("Paysage inconnu : %s" % id)
			return
	_scenery_state = _scenery_seed
	_fixed_laps = ids.size()
	_lap_biomes.assign(ids if not ids.is_empty() else ["hills"])
	_boss_lap_biomes.clear()
	_pending_bosses.clear()
	_pending_boss_lap = 0
	_infractions = 0
	_michu_lap = 0
	if boss != null:
		boss = null
		if phase in ["boss_intro", "boss_dialogue", "boss_outro"]:
			phase = "driving"
			stop_progress = 0.0
			release_controls()
		_resume_road_after_boss()
	defeated_boss = null
	biome = biome_for_lap(road_lap())
	_invalidate_route()


func accepts_controls() -> bool:
	return (phase == "driving" and not alien_transport_active()) \
		or (phase == "crashing" and crash_progress < CRASH_TOUCHDOWN)


func release_controls() -> void:
	_input = 0.0
	if phase != "driving" or alien_transport_active():
		_end_dodge()
	braking = _stop_sign_remaining > 0.0 \
		or phase in ["stopping", "pulling_in", "boarding", "boss_intro", "boss_dialogue", "boss_outro"]


func request_dodge(direction: int) -> void:
	if direction == 0:
		return
	var side := signi(-direction if hypnosis_distance_remaining > 0.0 and phase == "driving" else direction)
	if jump_height > 0.0 or phase == "crashing":
		_request_spin(Vector3.DOWN * side)
		return
	if (dodging or phase != "driving" or scenic or finished or health <= 0.0
			or speed <= 0.0 or slip > 0.0 or balloon_elapsed >= 0.0
			or alien_transport_active() or _stop_sign_remaining > 0.0):
		return
	var room := float(lanes.back()) - side * lane_x
	if room <= 0.0 or is_zero_approx(room):
		return
	var width := 1.0
	if career:
		while not _recent_dodges.is_empty() and time + 1e-8 >= _recent_dodges[0] + DODGE_WINDOW:
			_recent_dodges.remove_at(0)
		var rank := int(talent_ranks.get("dodge", 0))
		width = Talents.dodge_width(rank, _recent_dodges.size())
		# Au plancher, seules les dernières esquives retardent la récupération.
		_recent_dodges.append(time)
		if _recent_dodges.size() > rank:
			_recent_dodges.remove_at(0)
	_begin_dodge(side * minf(width, room))


func _begin_dodge(lanes_to_cross: float, forced := false) -> void:
	_dodge_lanes = lanes_to_cross
	_dodge_forced = forced
	_dodge_progress = 0.0
	_dodge_entry_heading = heading


func _end_dodge() -> void:
	if not dodging:
		return
	_dodge_lanes = 0.0
	_dodge_forced = false
	steer = 0.0
	heading = 0.0
	world_heading = atan(road_slope(road_z))


func spell_capacity() -> int:
	if not career:
		return MAX_SPELL_CAPACITY
	return Talents.BASE_SPELL_CAPACITY + int(talent_ranks.get("capacity", 0))


func _can_choose_spell() -> bool:
	return phase == "driving" and not finished and health > 0.0 and active_spell.is_empty() \
		and not alien_transport_active()


func swap_spell() -> bool:
	if not _can_choose_spell() or spell_queue.size() < 2 or not talent_ranks.get("swap", 0):
		return false
	spell_queue.append(spell_queue.pop_front())
	return true


func request_power(brake_pressed: bool) -> bool:
	# Utiliser les deux entrées du même pilote, avant le partage du frein en coop.
	if not brake_pressed or can_double_jump() or can_rabbit_jump():
		return release_spell()
	if not accepts_controls() or phase != "driving" or health <= 0.0 or finished:
		return false
	var effect := ""
	if hypnosis_distance_remaining > 0.0:
		_hypnosis_end_distance = distance
		effect = "hypnosis"
	elif active_bonus == "shock_absorber":
		_clear_active_bonus()
		effect = "shock_absorber"
	elif spring_ready and super_spring_charges == 0:
		spring_ready = false
		effect = "spring"
	elif shield_active and super_shield_charges == 0:
		shield_active = false
		effect = "shield"
	else:
		return release_spell()
	_event("cancel_" + effect)
	return true


func can_double_jump() -> bool:
	return active_spell == "double_jump" and phase == "driving" and not finished and health > 0.0 \
		and jump_height > 0.0 and not alien_transport_active()


func can_rabbit_jump() -> bool:
	return active_spell == "ultra_rabbit" and not epic.is_empty() and phase == "driving" \
		and health > 0.0 and not finished and not alien_transport_active()


func release_spell(index := 0) -> bool:
	if index == 0 and can_rabbit_jump():
		_take_off("double_jump_again" if jump_height > 0.0 else "spell_jump")
		return true
	if index == 0 and can_double_jump():
		# La deuxième impulsion repart de l’altitude courante, même en pleine figure.
		spell_queue[0] = "jump"
		active_spell = "jump"
		_take_off("double_jump_again")
		return true
	if not _can_choose_spell() or index < 0 or index >= spell_queue.size() \
			or (index > 0 and not talent_ranks.get("direct", 0)):
		return false
	var kind := spell_queue[index]
	match kind:
		"jump", "double_jump":
			if jump_height > 0.0:
				return false
		"magnet", "super_magnet":
			# Libérer la place du lanceur avant la distribution, même avec un seul socle.
			_consume_spell(index)
			_event("spell_" + kind)
			_attract_items(kind)
			return true
		"rocket":
			if world_driver()._stop_sign_remaining > 0.0:
				return false
			_consume_spell(index)
			_ignite_rocket()
			_event("spell_rocket")
			return true
		"snowflake":
			_activate_road_bonus(kind)
		"alien":
			var partner = teammate()
			var gate := toll_z_at(course_z())
			if (world_driver()._alien_transport != null or boss != null or _stop_sign_remaining > 0.0
					or (gate != INF and course_z() <= gate + Toll.FORK_TO)
					or (partner != null and partner.balloon_elapsed >= 0.0)):
				return false
			_begin_alien_transport()
			var next_pickup := Road.z_for_lap(road_lap() + 1) + _loot_cooldown(kind)
			var cooldowns: Dictionary[String, float] = world_driver()._loot_ready_z
			cooldowns[kind] = maxf(cooldowns.get(kind, -INF), next_pickup)
		"balloon":
			if jump_height > 0.0:
				return false
			_end_dodge()
		_ when kind in EpicSpell.KINDS:
			epic = EpicSpell.begin(self, kind)
		_ when kind in AttackSpell.KINDS:
			if kind == Surfer.BALL and boss is Surfer:
				if not boss.active:
					return false
				boss.return_ball(self)
			# Les sorts déjà stockés, notamment ceux du combat de Gwen, restent utilisables.
			elif kind != Surfer.BALL or "surfer" in powers.victories or _road_loot_unlocked(kind):
				attack_spell = AttackSpell.new(kind, self)
			else:
				return false
		_:
			return false
	# Le sort actif reste en tête de file jusqu’à son expiration.
	# Ne toucher à l’ordre des autres qu’une fois le lancement accepté.
	if index > 0:
		spell_queue.remove_at(index)
		spell_queue.push_front(kind)
	active_spell = kind
	_spell_started = time
	_spell_finished_at = -1.0
	if kind in ["jump", "double_jump"]:
		_take_off("spell_" + kind)
	else:
		_event("spell_" + kind)
		if kind == "ultra_rabbit":
			_take_off("double_jump_again" if jump_height > 0.0 else "spell_jump")
	return true


func _consume_spell(index: int) -> void:
	spell_queue.remove_at(index)
	_refill_spells()
	spell_completed += 1


func _refill_spells() -> void:
	while spell_queue.size() < spell_capacity():
		if not _legacy_spells.is_empty():
			spell_queue.append(_legacy_spells.pop_front())
		elif not airstyle_pending.is_empty():
			spell_queue.append(airstyle_pending.pop_front())
		else:
			break


func _advance_spell() -> void:
	if attack_spell != null and (phase != "driving" or alien_transport_active()):
		attack_spell = null
	if active_spell.is_empty() or (_spell_finished_at < 0.0 and spell_progress < 1.0):
		return
	if active_spell == "double_jump":
		# Sans relance aérienne, la seconde charge reste utilisable au sol.
		spell_queue[0] = "jump"
		active_spell = ""
		return
	if _spell_finished_at < 0.0:
		_spell_finished_at = time
		epic.clear()
		if active_spell == "balloon":
			_reset_jump()
	elif time - _spell_finished_at >= SPELL_FINISH_SECONDS:
		_consume_spell(0)
		active_spell = ""


func _clear_spells() -> void:
	if balloon_elapsed >= 0.0:
		_reset_jump()
	for i in range(impacts.size() - 1, -1, -1):
		if impacts[i].has("magnet_next"):
			impacts.remove_at(i)
	spell_queue.clear()
	_legacy_spells.clear()
	airstyle_pending.clear()
	epic.clear()
	attack_spell = null
	active_spell = ""
	spell_completed = 0
	_spell_finished_at = -1.0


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
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	_clear_active_bonus()
	_clear_spells()
	_land_before(BRAKE_SECONDS)
	if _alien_transport != null:
		_alien_transport = null
		_reset_jump()
	var partner = teammate()
	if _boss_active() and (partner == null or partner.health <= 0.0 or partner.finished):
		boss.stop_attacks()


# Lire les appuis par pilote avant la mise en commun du frein et de l'arrêt.
func _read_driver_input(steering: float, depth: float, brake: bool, stop: bool) -> bool:
	_read_spin_input(steering, depth)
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
		_step_scenic(minf(dt, 0.2))
		return
	var remaining := dt
	var steering := clampf(steer_input, -1.0, 1.0) if is_finite(steer_input) else 0.0
	var depth_command := clampf(depth_input, -1.0, 1.0) if is_finite(depth_input) else 0.0
	var advancing := depth_command > 0.0
	var shared_commands := teammate() != null
	var requesting_stop := stop_requested if shared_commands else \
		_read_driver_input(steering, depth_command, brake_pressed, stop_requested)
	if requesting_stop and can_request_stop():
		_begin_pull_in()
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
		_defer_warps = true
		if driving:
			if _stop_sign_remaining > 0.0:
				interval = minf(interval, _stop_sign_remaining)
			elif rocket_remaining > 0.0:
				interval = minf(interval, rocket_remaining * seconds_per_metre)
			var depth := 0.0
			if not in_alien_transport:
				var inverted := hypnosis_distance_remaining > 0.0
				_set_input(-steering if inverted else steering)
				braking = _stop_sign_remaining > 0.0 or (advancing if inverted and not shared_commands else brake_pressed)
				depth = depth_command
				if inverted and not shared_commands:
					depth = 1.0 if brake_pressed else -depth_command
				if _world_driver == null:
					_advance_attack_spells(interval)
			_advance(interval, depth)
			if career and not quests.reached.has("giant"):
				# Ni un STOP imposé, ni une transition du jeu ne comptent comme arrêt volontaire.
				if phase == "driving" and not in_alien_transport and not alien_transport_active() \
						and _stop_sign_remaining == 0.0 and health > 0.0 and speed == 0.0 and target_speed == 0.0:
					quests.watch_stop(interval, giant_distance())
				else:
					quests.stopped = 0.0
		else:
			interval = minf(interval, _service_duration - _phase_time)
			_advance_service(interval)
		if _world_driver == null and (boss == null or (boss.active and not traffic.is_empty())):
			var traffic_allowed := not in_alien_transport and not alien_transport_active()
			_traffic.advance(self, interval, road_z - previous_z, driving and traffic_allowed, boss == null and traffic_allowed)
		_finish_warps()
		remaining -= interval
	if phase == "stopping":
		var previous_z := road_z
		var dt_stop := minf(remaining, OUTRO_SECONDS - _phase_time)
		_advance_stop(dt_stop)
		finished = _phase_time >= OUTRO_SECONDS
		if _world_driver == null:
			_traffic.advance(self, dt_stop, road_z - previous_z, false)
	elif phase == "boss_intro":
		_advance_boss_intro(minf(remaining, 0.2))
	elif phase == "boss_outro":
		_advance_stop(minf(remaining, boss.outro_seconds - _phase_time))
		_update_lap()
		if _world_driver == null:
			boss.advance_outro(self, _phase_time)
		if _phase_time >= boss.outro_seconds:
			_finish_boss_outro()
	elif phase == "crashing":
		var dt_crash := minf(remaining, CRASH_SECONDS - _phase_time)
		_advance_clock(dt_crash)
		if _world_driver == null:
			_traffic.advance(self, dt_crash, 0.0, false)
		_phase_time += dt_crash
		crash_progress = minf(1.0, _phase_time / CRASH_SECONDS)
		_advance_spin(dt_crash)
		finished = crash_progress >= 1.0


func _step_scenic(remaining: float) -> void:
	while remaining > 0.00001:
		var interval := minf(remaining, 1.0 / 40.0)
		var previous_z := road_z
		if can_request_stop() and Road.stop_z(road_lap()) - road_z <= SCENIC_STOP_APPROACH:
			_begin_pull_in()
		if phase == "driving":
			_advance_clock(interval)
			_update_speed(interval, false, false, false)
			_update_drive_engine()
			var path := speed * interval / 3.6
			_drive(path, 0.0, interval, INF, true)
			distance += path
			_update_wheel_contact(true)
			_update_lap()
		else:
			interval = minf(interval, _service_duration - _phase_time)
			_advance_service(interval)
		_traffic.advance_scenic(self, interval, road_z - previous_z)
		remaining -= interval


func _hit_traffic(kind: String, side: float, breakdown: Dictionary = {}) -> void:
	var heavy := kind in Traffic.HEAVY_VEHICLES
	# Seuls les poids lourds en circulation traversent la protection de la fusée.
	if (rocket_remaining > 0.0 or rocket_grace > 0.0) and (not breakdown.is_empty() or not heavy):
		if breakdown.is_empty():
			_event("car_hit")
		return
	if _consume_shield():
		return
	_take_damage(breakdown.get("damage", 1.0 if heavy else 0.5))
	if heavy and health == 0.0:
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
	hit = 0.65
	if not breakdown.is_empty():
		_event("road_hazard_hit")
	elif heavy:
		_event("truck_hit" if kind == "garbage_truck" else "bus_hit")
	else:
		boost = 0.0
		_event("car_hit")
	if health == 0:
		end_run()


func _bump_from(obstacle_lane: float, obstacle_id: int) -> void:
	var direction := -signf(_lane_motion) if absf(_lane_motion) > 0.0001 else signf(lane_x - obstacle_lane)
	if direction == 0.0:
		direction = 1.0 if obstacle_id % 2 != 0 else -1.0
	var road_angle := atan(road_slope(road_z))
	var limit := road_half_width - (BUS_HALF_WIDTH + 0.16) / cos(road_angle)
	for side: float in [direction, -direction]:
		var destination := lane_x + side
		if absf(destination) * LANE_WIDTH > limit or _teammate_blocks_bump(destination):
			continue
		# Le rebond impose une voie sans consommer la récupération du pilote.
		_begin_dodge(side, true)
		_event("bumper_contact")
		return
	_end_dodge()
	hit = maxf(hit, 0.40)
	_event("bumper_contact")


func _teammate_blocks_bump(destination: float) -> bool:
	var partner = teammate()
	if partner == null or partner.health <= 0.0 or partner.finished or partner.active_bonus == "ghost" \
			or absf(jump_height - partner.jump_height) >= 1.10:
		return false
	var extent: Vector2 = 0.5 * (coach_contact_size + partner.coach_contact_size)
	return absf(destination - partner.lane_x) * LANE_WIDTH < extent.x \
		and absf(Road.metres_at_z(road_z) - Road.metres_at_z(partner.road_z)) < extent.y


func _take_damage(hearts: float) -> void:
	last_damage_to_bumper = minf(hearts, bumper_health)
	last_damage_to_hearts = minf(health, hearts - last_damage_to_bumper)
	bumper_health -= last_damage_to_bumper
	health -= last_damage_to_hearts
	if last_damage_to_hearts > 0.0:
		combo_hundredths = BASE_COMBO_HUNDREDTHS
		_shoulder_metres = 0.0
	if last_damage_to_bumper > 0.0 and bumper_health == 0.0:
		_event("bumper_used")


func _advance_clock(dt: float) -> void:
	time += dt
	_advance_spell()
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


func _advance_attack_spells(dt: float) -> void:
	# Les cibles sont encore dans le repère du sous-pas précédent.
	for player in contact_drivers():
		if player.phase != "driving":
			continue
		for effect: Dictionary in player.impacts:
			if effect.has("magnet_next"):
				player._sweep_magnet(effect)
		if not player.epic.is_empty():
			EpicSpell.advance(self, player, dt)
		var shot: AttackSpell = player.attack_spell
		if shot != null:
			shot.advance(self, player, dt)
			if shot.finished:
				player.attack_spell = null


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
	_cancel_shared_propulsion()
	slip = 0.0
	var partner = teammate()
	if partner != null:
		partner._end_dodge()
		partner.slip = 0.0
	_phase_time = 0.0
	var marker := road_lap()
	_prepare_stop_path(Road.stop_z(marker), stop_side(marker) * stop_lane)
	var ahead := _service_path.get_baked_length()
	var entry_speed := speed / 3.6
	_service_duration = clampf(ahead / clampf(entry_speed * 0.78, 10.0, 25.0) + 0.65, 1.65, 10.0)
	# Les portes s’ouvrent une fois les deux bus au sol. Le ballon garde ses quatre secondes.
	for player in contact_drivers():
		if player.balloon_elapsed >= 0.0:
			_service_duration = maxf(_service_duration, BALLOON_SECONDS - player.balloon_elapsed + 0.1)
	for player in contact_drivers():
		player._land_before(_service_duration)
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
				var marker := road_lap()
				_service_duration = passengers.arrive(course_seed, marker, stop_passengers(marker))
				steer = 0.0
				_reward_stop_arrival()
		"boarding":
			passengers.advance(t)
			if t >= 1.0:
				phase = "pulling_out"
				served_stop_lap = road_lap()
				braking = false
				var merge_lane := stop_side(served_stop_lap) * (stop_lane - Road.STOP_LANE + 1.0)
				_prepare_stop_path(road_z + STOP_REJOIN_METRES, merge_lane)
				_phase_time = 0.0
				_service_duration = STOP_REJOIN_SECONDS
				_reward_stop_departure()
		"pulling_out":
			_follow_stop_path(t * t, 2.0 * t, dt)
			if t >= 1.0:
				phase = "driving"
				steer = 0.0


func _reward_stop_arrival() -> void:
	health = MAX_HEALTH
	if scenic:
		event_happened.emit("stop_arrived", 0)
		return
	_event("stop_arrived")


func _reward_stop_departure() -> void:
	if scenic:
		event_happened.emit("stop_departed", 0)
		return
	_reward("stop_departed", 300)


func _follow_team_stop(driver, dt: float) -> void:
	if driver.phase == "boarding" and phase != "boarding":
		_reward_stop_arrival()
	if driver.served_stop_lap > served_stop_lap:
		served_stop_lap = driver.served_stop_lap
		_reward_stop_departure()
	phase = driver.phase
	braking = driver.braking
	var side := stop_side(driver.road_lap())
	var lane_at_stop: float = driver.lane_x - side * 0.85
	lane_x = lerpf(lane_x, lane_at_stop, 1.0 - exp(-3.0 * dt))
	var metres := maxf(0.0, Road.metres_at_z(driver.course_z()) - Road.metres_at_z(course_z()))
	depth_offset = driver.depth_offset
	distance += metres
	_advance_bonus(metres)
	_update_score()


func _begin_stop_respawn(driver, approach_distance: float, duration: float) -> void:
	var side: float = driver.stop_side(driver.road_lap())
	road_z = driver.road_z - approach_distance
	lane_x = driver.lane_x - side * 1.8
	world_heading = atan(road_slope(road_z))
	heading = 0.0
	steer = 0.0
	time = driver.time
	lap = driver.lap
	lap_progress = driver.lap_progress
	biome = driver.biome
	depth_offset = driver.depth_offset
	target_speed = driver.target_speed
	intro_progress = 1.0
	stop_progress = 0.0
	crash_progress = 0.0
	crash_entry_height = 0.0
	hit = 0.0
	impacts.clear()
	flat = false
	slip = 0.0
	snowplow.clear()
	boost = 0.0
	rocket_remaining = 0.0
	rocket_grace = 0.0
	shield_active = false
	spring_ready = false
	super_shield_charges = 0
	super_spring_charges = 0
	bumper_health = 0.0
	_hypnosis_end_distance = 0.0
	_stop_sign_remaining = 0.0
	_stop_sign_entry_speed = 0.0
	_alien_transport = null
	_pending_bosses.clear()
	_pending_boss_lap = 0
	_passed_objects.clear()
	_brake_held = false
	_advance_held = false
	_clear_active_bonus()
	_clear_spells()
	_reset_jump()
	finished = false
	phase = "respawning"
	release_controls()
	_service_duration = duration
	_prepare_stop_path(driver.road_z, driver.lane_x - side)
	_event("coach_respawning")


func _advance_stop_respawn(driver, dt: float) -> void:
	var t := clampf(driver._phase_time / _service_duration, 0.0, 1.0)
	time = driver.time
	_follow_stop_path(smoothstep(0.0, 1.0, t), 6.0 * t * (1.0 - t), dt, false)
	if t < 1.0:
		return
	health = MAX_HEALTH
	served_stop_lap = driver.road_lap()
	phase = "boarding"
	release_controls()
	_event("coach_revived")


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


func _follow_stop_path(progress: float, rate: float, dt: float, count_trip := true) -> void:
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
	if not count_trip:
		_update_wheel_contact()
		return
	var dx := road_x(road_z) + lane_x * LANE_WIDTH - previous_x
	var dz := road_z - previous_z
	var travelled_metres := sqrt(dx * dx + dz * dz)
	distance += travelled_metres
	_advance_bonus(travelled_metres)
	_update_wheel_contact(true)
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
	_update_wheel_contact(true)
	for object in _objects:
		object.z -= travel


func _advance(dt: float, depth_command: float, motion_driver = null, shared_path := 0.0,
	shared_placement := Vector2.ZERO, align_with_road := false) -> void:
	_advance_clock(dt)
	if motion_driver == null and alien_transport_active():
		_advance_alien_transport(dt)
		return
	boost = maxf(0.0, boost - dt)
	slip = maxf(0.0, slip - dt)
	rocket_grace = maxf(0.0, rocket_grace - dt)
	var command := Vector2.ZERO
	var placement := shared_placement
	var previous_depth := depth_offset
	var forced_braking := _stop_sign_remaining > 0.0
	var powered := rocket_remaining > 0.0 and not forced_braking
	var partner = teammate() if motion_driver == null else null
	var partner_drives: bool = partner != null and partner.health > 0.0 and partner.phase == "driving"
	var partner_placement := Vector2.ZERO
	var partner_command := Vector2.ZERO
	var contact := {}
	if motion_driver == null:
		command = Vector2(_input, depth_command).limit_length()
		placement.y = command.y * PLACEMENT_SPEED * dt
		# La consigne vient uniquement de la part de commande exercée en butée.
		var intended_depth := clampf(previous_depth + placement.y, 0.0, _max_depth_offset) - previous_depth
		var adjustment := _depth_adjustment(depth_command, placement.y, intended_depth)
		if partner_drives:
			var steering := clampf(_partner_steering, -1.0, 1.0) if is_finite(_partner_steering) else 0.0
			partner._set_input(-steering if partner.hypnosis_distance_remaining > 0.0 else steering)
			partner_command = Vector2(partner._input, _partner_depth).limit_length()
			partner_placement.y = partner_command.y * PLACEMENT_SPEED * dt
			var partner_depth_delta: float = clampf(partner.depth_offset + partner_placement.y, 0.0,
				partner._max_depth_offset) - partner.depth_offset
			var other := _depth_adjustment(_partner_depth, partner_placement.y, partner_depth_delta)
			adjustment = clampf(adjustment + other, minf(0.0, minf(adjustment, other)),
				maxf(0.0, maxf(adjustment, other)))
		var maximum := MAX_TARGET_SPEED + 5.0 * int(talent_ranks.get("speed", 0))
		target_speed = clampf(target_speed + adjustment * TARGET_SPEED_RATE * dt, 0.0, maximum)
	var shoulder_limited: bool = shoulder_contact > 0.0 or (partner_drives
		and not partner.alien_transport_active() and partner.shoulder_contact > 0.0)
	var shared_power: bool = powered or (partner_drives and partner.rocket_remaining > 0.0 and not forced_braking)
	var shared_boost: bool = partner_drives and partner.boost > dt
	var previous_speed := speed
	_update_speed(dt, shared_power, shared_boost, shoulder_limited)
	var toll_speed_limit := _toll_speed_limit()
	speed = minf(speed, toll_speed_limit)
	if motion_driver != null:
		speed = motion_driver.speed
		target_speed = motion_driver.target_speed
	_update_drive_engine()
	var path_speed := previous_speed if shared_power else speed
	if forced_braking:
		path_speed = (previous_speed + speed) * 0.5
	var path := minf(path_speed, toll_speed_limit) * dt / 3.6 if motion_driver == null else shared_path
	if motion_driver == null:
		placement.x = _steering_motion(path, dt, command.x, slip, speed)
		if partner_drives and not partner.alien_transport_active():
			partner_placement.x = partner._steering_motion(path, dt, partner_command.x,
				maxf(0.0, partner.slip - dt), speed)
			if absf(jump_height - partner.jump_height) < 1.10:
				contact = _coach_contact.resolve(self, partner, placement, partner_placement, command, partner_command, dt)
			else:
				_coach_contact.reset()
		elif partner != null:
			_coach_contact.reset()
		if not contact.is_empty():
			placement = contact.first
			partner_placement = contact.second
			align_with_road = true
	depth_offset = clampf(previous_depth + placement.y, 0.0, _max_depth_offset)
	var depth_travel := depth_offset - previous_depth
	var reference_z: float = INF if motion_driver == null else motion_driver.course_z()
	var travel := _drive(path + depth_travel, placement.x, dt, reference_z, align_with_road)
	_guide_through_toll(dt)
	distance += path
	_advance_bonus(path)
	if powered:
		rocket_remaining = maxf(0.0, rocket_remaining - path)
		if rocket_remaining < 1e-8:
			rocket_remaining = 0.0
			rocket_grace = 2.0
	_advance_jump(dt)
	_update_wheel_contact(true)
	_apply_shoulder_penalty(path)
	if partner_drives:
		# Appliquer le déplacement commun avant les contacts des deux bus.
		for object in _objects:
			object.z -= travel
		travel = 0.0
		partner.braking = braking
		partner._advance(dt, _partner_depth, self, path, partner_placement, align_with_road)
		_partner_motion_time += dt
		if not contact.is_empty() and contact.spark:
			_record_coop_bump(contact, partner)
	if _world_driver == null and boss != null:
		if boss.active and boss is Jackie:
			boss.advance_controls(self, dt, command, partner_command)
		if boss.active:
			boss.advance(self, dt)
		if not boss.active:
			if phase == "driving":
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


func _coach_contact_limit() -> Vector2:
	return Vector2(drivable_half_width - BUS_HALF_WIDTH - 0.16, _max_depth_offset)


func _record_coop_bump(contact: Dictionary, partner) -> void:
	var point: Vector2 = contact.point
	var z := Road.z_at_distance(Road.metres_at_z(course_z()) + point.y)
	impacts.append({
		"type": "coop_bump", "x": road_x(z) + point.x, "z": z, "yaw": atan(road_slope(z)),
		"height": 0.5 * (jump_height + partner.jump_height), "strength": contact.strength,
		"start": time, "duration": CoopContact.BUMP_SECONDS,
	})
	if not contact.sound.is_empty():
		_event(contact.sound)


static func _depth_adjustment(command: float, requested: float, travelled: float) -> float:
	return 0.0 if requested == 0.0 else command * (1.0 - clampf(travelled / requested, 0.0, 1.0))


func alien_transport_active() -> bool:
	var transport := _current_alien_transport()
	return transport != null and transport.controls_bus()


func _current_alien_transport() -> AlienRide:
	if _world_driver != null and _can_join_alien_transport():
		return world_driver()._alien_transport
	return _alien_transport


func _can_join_alien_transport() -> bool:
	return phase == "driving" and not finished and health > 0.0


func _advance_alien_transport(dt: float) -> void:
	var previous_z := road_z
	_alien_transport.advance(self, dt)
	gear = mini(6, 1 + floori(speed / 21.0))
	rpm = roundi(850.0 + speed * 28.0) if _alien_transport.pose.phase == "approach" else 850
	var partner = teammate()
	if partner != null and partner._can_join_alien_transport():
		partner.road_z = partner._road_z_at_course(course_z())
		if _alien_transport.pose.phase != "approach":
			partner.jump_height = jump_height
		var travel := Road.metres_at_z(road_z) - Road.metres_at_z(previous_z)
		EpicSpell.rebase(epic, travel)
		EpicSpell.rebase(partner.epic, travel)
	if not alien_transport_active():
		_clear_landing_zone()
		if partner != null and partner._can_join_alien_transport():
			partner._clear_landing_zone()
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
	if scenic:
		return
	if _world_driver == null and _toll != null:
		_update_toll_passage()
	_check_objects(travel)
	var ahead := 210.0
	if not snowplow.is_empty():
		ahead = maxf(ahead, snowplow.end_z - road_z)
	var partner = teammate()
	if partner != null and not partner.finished and partner.health > 0.0:
		ahead += maxf(0.0, partner.road_z - road_z)
		if not partner.snowplow.is_empty():
			ahead = maxf(ahead, partner.snowplow.end_z - road_z)
	_fill_road(ahead)
	_update_score()


func _update_lap() -> void:
	var progress := Road.progress_at(course_z())
	var marker := 1 + floori(progress)
	if scenic:
		lap_progress = fmod(progress, 1.0)
		if marker != lap:
			lap = marker
			biome = biome_for_lap(marker)
		return
	var encounter := boss
	if encounter != null and _world_driver == null:
		# Prolonge le biome et décale les prochaines bornes du parcours prévu.
		var first := lap + _held_lap_markers.size() + 1
		for crossed in range(first, marker + 1):
			_held_lap_markers.append(crossed)
			_lap_biomes.insert(crossed - 1, encounter.biome)
			_boss_lap_biomes[crossed] = encounter.biome
		return
	lap_progress = fmod(progress, 1.0) if encounter == null else world_driver().lap_progress
	var new_lap := lap_for_road_marker(marker)
	if new_lap > lap:
		var gained := RoadDensity.automatic_gain(new_lap) - RoadDensity.automatic_gain(lap)
		lap = new_lap
		if _world_driver == null:
			_difficulty_percent += gained
			if lap % Toll.LAP_INTERVAL == 0:
				_toll = Toll.new(marker)
			var definition := _boss_for_lap(lap)
			if definition != null:
				_queue_lap_boss(definition)
		biome = biome_for_lap(marker)
		_reward("lap", 250, 10 if health == MAX_HEALTH else 0)
		_start_pending_boss()


func _queue_lap_boss(definition: Script) -> void:
	if _pending_bosses.is_empty():
		_pending_boss_lap = lap
	_pending_bosses.append(definition)


func _update_toll_passage() -> void:
	if not _toll.paid:
		var first = null
		for player in contact_drivers():
			if player.road_z < _toll.z or not _toll.sides.has(player.player_index):
				continue
			if first == null or player.road_z > first.road_z \
					or (player.road_z == first.road_z and player.player_index < first.player_index):
				first = player
		if first != null:
			_toll.paid = true
			var side: int = _toll.sides[first.player_index]
			_difficulty_percent = maxi(RoadDensity.START_PERCENT, _difficulty_percent + side * Toll.CHOICE_STEP)
			first._event("toll_easy" if side < 0 else "toll_hard")
	if _toll.paid and course_z() >= _toll.z + Toll.FORK_TO:
		_start_pending_boss()


func _start_pending_boss() -> void:
	if _world_driver != null or not _can_start_pending_boss():
		return
	var encounter: Script = _pending_bosses.pop_front()
	_pending_boss_lap = 0 if _pending_bosses.is_empty() else lap + 1
	_begin_boss(encounter)


func _can_start_pending_boss() -> bool:
	return not _pending_bosses.is_empty() and lap >= _pending_boss_lap and boss == null \
		and phase == "driving" and _alien_transport == null and _stop_sign_remaining <= 0.0 \
		and (_toll == null or _toll.marker < lap + _held_lap_markers.size()
			or (_toll.paid and course_z() >= _toll.z + Toll.FORK_TO))


func is_clear_night() -> bool:
	var encounter := boss
	if encounter is Spider:
		return encounter != world_driver()._debug_lighting_boss
	# L’annonce de la borne précède le démarrage du boss.
	return _can_start_pending_boss() and _pending_bosses.front() == Spider


func boss_for_scenery() -> BossEncounter:
	return boss if boss != null else defeated_boss


func _boss_active() -> bool:
	return boss != null and boss.active


func _record_infraction() -> void:
	var driver = world_driver()
	if not driver._bosses_enabled or driver.debug_boss_lap > 0 or boss != null:
		return
	driver._infractions += 1
	# En coop le second bus peut déjà avoir franchi la borne pendant ce sous-pas.
	driver._schedule_michu(maxi(lap, driver.lap))


func _schedule_michu(after_lap: int) -> void:
	if _michu_lap > 0 or _infractions < MICHU_INFRACTIONS:
		return
	_infractions -= MICHU_INFRACTIONS
	_michu_lap = after_lap + 1
	while BOSS_SCHEDULE.has(_michu_lap):
		_michu_lap += 1
	# Revalider les tronçons déjà préparés pour la prochaine destination.
	sequence += 1
	_event("michu_announced")


func _boss_for_lap(number: int) -> Script:
	if not _bosses_enabled or debug_boss_lap > 0:
		return null
	return Michu if number == _michu_lap and number > 0 else BOSS_SCHEDULE.get(number)


func _begin_boss(definition: Script) -> void:
	boss = definition.new()
	boss.begin(self)
	biome = boss.biome
	_boss_lap_biomes[road_lap()] = boss.biome
	_clear_road_objects()
	impacts.clear()
	traffic.clear()
	snowplow.clear()
	sequence += 1
	if boss.entrance_seconds > 0.0:
		_enter_boss_intro()
	_event("boss_started")
	match boss.id:
		"alien":
			_event("alien_boss_started")
		"mechanical_spider":
			_event("spider_boss_started")
		"snowplow":
			_event("snowplow_intro")
		"jackie_tuning":
			_event("jackie_boss_started")
		Michu.ID:
			_michu_lap = 0
			_event("michu_boss_started")
	if boss.entrance_seconds <= 0.0:
		_finish_boss_intro()


func _enter_boss_intro() -> void:
	phase = "boss_intro"
	_land_before(boss.entrance_seconds)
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


func _advance_boss_intro(dt: float) -> void:
	var previous := _phase_time
	_phase_time = minf(previous + dt, boss.entrance_seconds)
	var elapsed := _phase_time - previous
	_advance_clock(elapsed)
	_advance_jump(elapsed)
	var progress := _phase_time / boss.entrance_seconds
	var previous_speed := speed
	var approach_speed := maxf(BOSS_APPROACH_SPEED, boss.entrance_cruise_speed)
	var cruise := lerpf(_stop_speed, minf(_stop_speed, approach_speed), smoothstep(0.0, 0.16, progress))
	speed = cruise * (1.0 - smoothstep(0.76, 1.0, progress))
	rpm = roundi(850 + speed * 28)
	gear = mini(6, 1 + floori(speed / 21.0))
	var path := (previous_speed + speed) * 0.5 * elapsed / 3.6
	_roll_along_road(path, elapsed)
	lane_x = lerpf(_boss_entry_lane, 0.0, smoothstep(0.0, 0.75, progress))
	_update_wheel_contact()
	distance += path
	_update_lap()
	_update_score()
	if _world_driver == null:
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
	if boss is Surfer:
		_prepare_surfer_spells()
	if _world_driver == null:
		boss.begin_combat(self)
		_fill_road()


func _prepare_surfer_spells() -> void:
	# En tête, un OVNI empêcherait tout renvoi sans talent de permutation.
	for queue in [spell_queue, _legacy_spells, airstyle_pending]:
		while "alien" in queue:
			queue.erase("alien")
			boss.reserved_aliens[player_index] += 1
	_refill_spells()


func _begin_boss_outro() -> void:
	_enter_boss_outro()
	boss.begin_outro(self)
	_clear_road_objects()
	traffic.clear()
	if boss.id != "nyc_taxi":
		sequence += 1


func _enter_boss_outro() -> void:
	end_run()
	phase = "boss_outro"
	_stop_speed = minf(_stop_speed, BOSS_OUTRO_SPEED)
	_update_score()


func _finish_boss_outro(encounter: BossEncounter = null) -> void:
	if encounter == null:
		encounter = boss
	finished = debug_boss_lap > 0
	defeated_boss = encounter if finished or encounter.scenery_end_z > road_z else null
	boss = null
	phase = "driving"
	_phase_time = 0.0
	stop_progress = 0.0
	rpm = 850
	release_controls()
	if not finished:
		if encounter is Surfer:
			# La scène de victoire a vidé la file, y compris les ballons restants.
			for i in encounter.reserved_aliens[player_index]:
				if not store_spell("alien"):
					_legacy_spells.append("alien")
		_oil_spills_unlocked = _oil_spills_unlocked or encounter.id == "mechanical_spider"
		lap_progress = fmod(Road.progress_at(course_z()), 1.0)
		if _world_driver == null:
			# Les infractions commises entre l’annonce et le combat restent acquises.
			_schedule_michu(lap)
			_resume_road_after_boss()
			_fill_road()
	sequence += 1
	_event("boss_outro_finished")
	if encounter is Surfer and not finished and _world_driver == null and Surfer.BALL not in powers.inherited:
		_event("boss_surfer_ball_unlocked")
	if encounter.id == "alien":
		_event("alien_boss_finished")


func _resume_road_after_boss() -> void:
	_clear_road_objects()
	_next_road_item_z = road_z + _placement_rng.randf_range(42.0, 65.0)


func _hit_boss_projectile(damage := 0.25, event_kind := "boss_player_hit") -> void:
	if health <= 0.0 or rocket_remaining > 0.0 or rocket_grace > 0.0 or _consume_shield():
		return
	_take_damage(damage)
	hit = 0.65
	_event(event_kind)
	if health == 0.0:
		end_run()


func _toll_speed_limit() -> float:
	var gate := toll
	if gate == null:
		return INF
	var relative_z := road_z - gate.z
	if relative_z < Toll.APPROACH or relative_z >= Toll.FORK_TO:
		return INF
	var slow := smoothstep(Toll.APPROACH, Toll.FORK_FROM, relative_z) \
		* (1.0 - smoothstep(Toll.FULL_TO, Toll.FORK_TO, relative_z))
	return lerpf(ROCKET_SPEED, Toll.LIMIT_KMH, slow)


func _guide_through_toll(dt: float) -> void:
	var gate := toll
	if gate == null:
		return
	var relative_z := road_z - gate.z
	if relative_z < Toll.CHOICE_AT or relative_z >= Toll.FORK_TO:
		return
	var side: int = gate.sides.get(player_index, 0)
	if side == 0:
		side = 1 if lane_x > 0.16 or (lane_x >= -0.16 and _input > 0.1) else -1
		gate.sides[player_index] = side
	if relative_z >= Toll.OPEN_AT and gate.raise_barrier(side, world_driver().time):
		_event("toll_barrier")
	var split := Toll.fork(relative_z)
	var inner_clearance := Toll.INNER_EDGE + BUS_HALF_WIDTH + 0.22
	var inner := inner_clearance * split
	var outer := road_half_width + Toll.WIDENING * split - BUS_HALF_WIDTH - 0.18
	var offset := side * lane_x * LANE_WIDTH
	var inside := clampf(offset, inner, outer)
	if inside != offset:
		_lane_motion += side * inside / LANE_WIDTH - lane_x
		lane_x = side * inside / LANE_WIDTH
		var ahead_split := Toll.fork(relative_z + 1.0)
		var edge_slope := (ahead_split - split) * (inner_clearance if offset < inner else Toll.WIDENING)
		var tangent := atan(road_slope(road_z) + side * edge_slope)
		world_heading = lerp_angle(world_heading, tangent, 1.0 - exp(-10.0 * dt))
		heading = world_heading - atan(road_slope(road_z))


func _update_speed(dt: float, powered: bool, shared_boost: bool, shoulder_limited: bool) -> void:
	if _stop_sign_remaining > 0.0:
		_stop_sign_remaining = maxf(0.0, _stop_sign_remaining - dt)
		if is_zero_approx(_stop_sign_remaining):
			_stop_sign_remaining = 0.0
		speed = minf(speed, _stop_sign_entry_speed * _stop_sign_remaining / STOP_SIGN_SECONDS)
	elif powered:
		speed = move_toward(speed, ROCKET_SPEED, 55.0 * dt)
	elif boost > 0.0 or shared_boost:
		speed = move_toward(speed, maxf(speed, maxf(BOOST_SPEED, target_speed)), 36.0 * dt)
	else:
		var target := target_speed
		if shoulder_limited:
			var relief := 10.0 * int(talent_ranks.get("offroad", 0))
			target = minf(target_speed, target_speed * SHOULDER_SPEED_FACTOR + relief)
		if braking:
			target = minf(34.0, target)
		var rate := 62.0 + 1.5 * maxf(0.0, speed - 165.0) if speed > target else 13.0
		speed = move_toward(speed, target, rate * dt)


func _update_drive_engine() -> void:
	gear = mini(6, 1 + floori(speed / 21.0))
	rpm = roundi(1500.0 + speed * 89.0 / (1.0 + (gear - 1) * 0.64))


func _steering_motion(path: float, dt: float, command: float, remaining_slip: float, speed_kmh: float) -> float:
	if dodging and not _dodge_forced and path <= 0.0:
		_end_dodge()
	if dodging:
		# Chaque sous-pas propose son déplacement aux contacts, sans rattraper un écart imposé.
		var before := smoothstep(0.0, 1.0, _dodge_progress)
		_dodge_progress = minf(1.0, _dodge_progress + dt / DODGE_SECONDS)
		steer = _dodge_lanes * sin(TAU * _dodge_progress)
		return _dodge_lanes * LANE_WIDTH * (smoothstep(0.0, 1.0, _dodge_progress) - before)
	var previous_steer := steer
	var response := 9.0 if command != 0.0 else 15.0
	steer += (command - steer) * (1.0 - exp(-response * dt))
	if command == 0.0 and absf(steer) < 0.0001:
		steer = 0.0
	var grip := 0.74 if flat else 1.0
	if guidance_enabled and remaining_slip == 0.0:
		# La commande déplace le bus par rapport à la route. Le relâchement
		# garde le décalage choisi, sans avoir à contre-braquer.
		var travel := minf(PLACEMENT_SPEED * dt, path * tan(MAX_HEADING)) * grip
		var edge := float(lanes.back()) * LANE_WIDTH
		var offset := lane_x * LANE_WIDTH
		var target := clampf(offset + command * travel, -edge, edge)
		# Revenir progressivement sur la chaussée après une glissade ou une poussée.
		return move_toward(offset, target, travel) - offset
	var wheel_angle := (previous_steer + steer) * 0.5 * 0.28 / (1.0 + absf(speed_kmh) / 72.0)
	var slip_yaw := 0.0
	if remaining_slip > 0.0:
		grip = 0.55
		var slide := remaining_slip / _slip_scale
		slip_yaw = _slide_direction * 2.1 * sin(slide * 8.3) * sin(PI * slide / SLIP_SECONDS)
	var previous_heading := world_heading
	var road_angle := atan(road_slope(road_z))
	var yaw := path / WHEELBASE * tan(wheel_angle) * grip + slip_yaw * dt
	world_heading = clampf(previous_heading + yaw, road_angle - MAX_HEADING, road_angle + MAX_HEADING)
	if path == 0.0:
		return 0.0
	var next_z := Road.z_at_distance(Road.metres_at_z(road_z) + path)
	var mid_heading := (previous_heading + world_heading) * 0.5
	# Le jeu avance le long du parcours tandis que la trajectoire latérale suit le cap du bus.
	return (next_z - road_z) * tan(mid_heading) + road_x(road_z) - road_x(next_z)


func _drive(forward_metres: float, lateral_metres: float, dt: float, reference_z: float, align_with_road: bool) -> float:
	var previous_z := road_z
	if reference_z != INF:
		road_z = _road_z_at_course(reference_z)
	elif forward_metres != 0.0:
		road_z = Road.z_at_distance(Road.metres_at_z(road_z) + forward_metres)
	var previous_lane := lane_x
	var offset := previous_lane * LANE_WIDTH
	var road_angle := atan(road_slope(road_z))
	if dodging:
		if align_with_road or is_equal_approx(_dodge_progress, 1.0):
			_end_dodge()
		else:
			var entry := _dodge_entry_heading * (1.0 - smoothstep(0.0, 0.5, _dodge_progress))
			var drift := _dodge_lanes * DODGE_YAW * sin(PI * _dodge_progress)
			world_heading = road_angle + clampf(entry + drift, -MAX_HEADING, MAX_HEADING)
	elif guidance_enabled and slip == 0.0:
		# Le bus se redresse en un dixième de seconde sans prolonger le déplacement.
		var target := DODGE_YAW * lateral_metres / (PLACEMENT_SPEED * dt)
		world_heading = road_angle + move_toward(heading, target, DODGE_YAW * dt / 0.1)
	if align_with_road:
		lane_x = (offset + lateral_metres) / LANE_WIDTH
		world_heading = road_angle
	elif _limit_to_roadside(road_x(road_z) + offset + lateral_metres, road_angle):
		world_heading += (road_angle - world_heading) * (1.0 - exp(-7.0 * dt))
	heading = world_heading - road_angle
	_lane_motion = lane_x - previous_lane
	return road_z - previous_z


func _limit_to_roadside(bus_x: float, road_angle: float) -> bool:
	var angle := world_heading - road_angle
	var half_span := BUS_HALF_WIDTH * absf(cos(angle)) + BUS_HALF_LENGTH * absf(sin(angle))
	var limit := drivable_half_width - (half_span + 0.16) / cos(road_angle)
	var offset := bus_x - road_x(road_z)
	lane_x = clampf(offset, -limit, limit) / LANE_WIDTH
	return absf(offset) > limit


func _update_wheel_contact(rolling := false) -> void:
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
	tire_tracks.update(rear_wheels, rolling, jump_height == 0.0)


func _tire_contact(x: float, z: float) -> float:
	var offset := absf(x - road_x(z))
	var gate := toll
	var split := Toll.fork(z - gate.z) if gate != null else 0.0
	var beyond := offset - (road_half_width + Toll.WIDENING * split)
	if split > 0.0:
		beyond = maxf(beyond, Toll.INNER_EDGE * split - offset)
	return clampf(0.5 + beyond / TIRE_WIDTH, 0.0, 1.0)


# Les effets au contact n'utilisent pas les tirages de placement.
func _random() -> float:
	_random_state = (_random_state * 1664525 + 1013904223) & 0xffffffff
	return float(_random_state) / 4294967296.0


func _object_appearance_roll(id: int) -> int:
	return hash(Vector2i(course_seed ^ 0x7ae279cb, id))


func _road_loot_unlocked(kind: String, level := lap) -> bool:
	return not _bosses_enabled or powers.available(kind, level)


func _loot_lap(z: float) -> int:
	return lap_for_road_marker(Road.lap_at_z(road_z + z))


func _add_object(lane: float, z: float, type: String, properties: Dictionary = {}, allow_clearway := false) -> bool:
	if type in EPIC_SPELLS:
		return false
	_object_id += 1
	# Les ballons tombés pendant le duel ne font pas partie du tirage de la route.
	if type == Surfer.BALL and not boss is Surfer and not _road_loot_unlocked(type, _loot_lap(z)):
		return false
	var absolute_z := road_z + z
	if not _boss_active() and (toll_clearway_at(absolute_z) or (not allow_clearway and Road.is_stop_clearway(absolute_z))):
		return false
	var object := {"id": _object_id, "lane": lane, "z": z, "type": type, "passed": false}
	if is_pickup(type):
		object.pickup_type = _pickup_type(type)
	object.merge(properties)
	if RoadHazards.DEFINITIONS.has(type):
		var spawn_biome := biome_for_lap(Road.lap_at_z(road_z + z))
		object.merge(RoadHazards.appearance(type, spawn_biome, _object_appearance_roll(_object_id)))
	var plow = _snowplow_at(absolute_z, lane)
	if plow != null:
		plow._record_snowplowed(object, "objects", road_z - plow.road_z)
	else:
		_objects.append(object)
	return true


func _add_shoulder_hazard(side: float, z: float, type: String) -> void:
	var shoulder_lane := (road_half_width + drivable_half_width) * 0.5 / LANE_WIDTH
	_add_object(side * shoulder_lane, z, type, {"shoulder": true})


func _ramp_width(width_roll: int) -> int:
	if width_roll < 5:
		return lanes.size()
	if width_roll < 15:
		return 3
	return 2 if width_roll < 35 else 1


func _add_ramp(z: float, placement: float, width_roll: int) -> void:
	var lane_count := _ramp_width(width_roll)
	if lane_count == 1:
		var last_lane: float = lanes.back()
		_add_object(placement * (2.0 * last_lane) - last_lane, z, "ramp")
		return
	var first := float(lanes.front()) + floorf(placement * (lanes.size() - lane_count + 1))
	_add_object(first + (lane_count - 1) * 0.5, z, "ramp", {"lane_count": lane_count})


func _fill_road(ahead := 210.0) -> void:
	if _world_driver != null:
		return
	if boss != null:
		if boss.active:
			boss.fill_road(self)
		return
	_fill_road_items(ahead)


func _fill_road_items(ahead: float) -> void:
	while _next_road_item_z < road_z + ahead:
		var spawn_z := _next_road_item_z
		if spawn_z < road_z:
			# Reprise après un saut de position, sans remplir la route derrière le bus.
			_next_road_item_z = road_z + RoadPatterns.MIN_BREAK_METRES
			continue
		var marker := Road.lap_at_z(spawn_z)
		var gate_z := toll_z_at(spawn_z)
		if gate_z != INF and spawn_z > gate_z + Toll.CLEAR_TO \
				and (lap_for_road_marker(marker) > lap or (_toll != null and _toll.marker == marker and not _toll.paid)):
			return # Le choix au péage fixe la difficulté de la prochaine séquence.
		var percent := difficulty_at(spawn_z)
		var gap := RoadDensity.gaps(percent).x
		var opening := marker == 1 and spawn_z < 80.0 and _recent_patterns.is_empty()
		var cones := 0 if opening else RoadPatterns.cone_rows(_placement_rng, percent)
		var start := Road.metres_at_z(spawn_z) + (RoadPatterns.CONE_OFFSET if cones >= 1 else 0.0)
		var before_gate := gate_z != INF and spawn_z <= gate_z + Toll.CLEAR_TO
		var limit := gate_z + Toll.CLEAR_FROM if before_gate else Road.stop_z(marker) - Road.STOP_CLEAR_BEFORE
		var limit_metres := Road.metres_at_z(limit)
		var index: int
		var layout: PackedStringArray
		var offsets: PackedFloat64Array
		var end: float
		# Essayer des séquences plus courtes avant de laisser place au quai ou au péage.
		for attempt in 6:
			index = RoadPatterns.pick(_placement_rng, percent, _recent_patterns, opening)
			layout = RoadPatterns.rows(index, lanes.size() == 5, _placement_rng.randi() % 2 == 1)
			offsets = RoadPatterns.offsets(layout, gap)
			end = start + offsets[-1] + (RoadPatterns.CONE_OFFSET if cones == 2 else 0.0)
			if "^" in layout[-1]:
				end = start + offsets[-1] + RoadPatterns.JUMP_TARGET_METRES
			if end < limit_metres:
				break
		if end >= limit_metres:
			if not before_gate:
				_fill_stop_approach(start, limit_metres, marker)
			_next_road_item_z = gate_z + Toll.CLEAR_TO + 8.0 if before_gate else Road.z_for_lap(marker + 1) + 38.0
			continue
		if opening:
			# D’abord les cônes et les cartons. Pas de circulation pendant cette mise en jambes.
			_traffic._next_spawn = Road.z_at_distance(end)
		_recent_patterns.append(index)
		if _recent_patterns.size() > RoadPatterns.HISTORY:
			_recent_patterns.remove_at(0)
		_place_pattern(layout, offsets, start, marker, cones, RoadPatterns.CATALOG[index].rank == 1)
		var pause := maxf(RoadPatterns.MIN_BREAK_METRES, gap * 2.15) + _placement_rng.randf_range(0.0, 3.0)
		_next_road_item_z = Road.z_at_distance(end + pause)


# Quand un motif entier ne tient plus, finir par des objets isolés avant la zone de desserte.
func _fill_stop_approach(metres: float, limit: float, marker: int) -> void:
	while metres < limit - RoadHazards.CONTACT_RANGE:
		var row := "-".repeat(lanes.size())
		row[_placement_rng.randi_range(0, lanes.size() - 1)] = "X"
		_add_pattern_row(row, Road.z_at_distance(metres) - road_z, marker)
		metres += _placement_rng.randf_range(RoadPatterns.MIN_TURN_METRES, 38.0)


func _place_pattern(layout: PackedStringArray, offsets: PackedFloat64Array, start: float, marker: int,
		cones: int, gentle := false) -> void:
	var jump_lane := -1
	for i in layout.size():
		var metres := start + offsets[i]
		var row := RoadPatterns.vary(layout[i], _placement_rng, gentle) if _road_items else layout[i]
		if jump_lane >= 0:
			# Libérer la réception et éviter les bonus impossibles à ramasser en vol.
			row = row.replace("+", "-")
			row[jump_lane] = "-"
			jump_lane = -1
		if "^" in row:
			var previous := layout[i - 1] if i > 0 else (".-.-." if lanes.size() == 5 else ".-.")
			jump_lane = RoadPatterns.jump_lane(row, previous, _placement_rng)
		var z := Road.z_at_distance(metres) - road_z
		_add_pattern_row(row, z, marker, cones, gentle, jump_lane)
		if jump_lane >= 0:
			var target_z := Road.z_at_distance(metres + RoadPatterns.JUMP_TARGET_METRES) - road_z
			var obstacle := "oil" if gentle else ("barrier" if _placement_rng.randi() % 2 else "pothole")
			_add_object(lanes[jump_lane], target_z, obstacle)
		if cones >= 1 and _road_items:
			# Les passages extérieurs restent praticables, mais sortir de la route coûte plus cher.
			var edge := "barrier" if cones == 1 else "rockfall"
			if row[0] in RoadPatterns.PATH:
				_add_shoulder_hazard(-1.0, z, edge)
			if row[-1] in RoadPatterns.PATH:
				_add_shoulder_hazard(1.0, z, edge)


func _add_pattern_cones(obstacles: PackedStringArray, metres: float) -> void:
	var z := Road.z_at_distance(metres) - road_z
	for i in lanes.size():
		if not obstacles[i + 1].is_empty():
			_add_object(lanes[i], z, "cone")


# Résoudre les cases variables avant de compter les voies réellement praticables.
func _pattern_obstacles(row: String, z: float, marker: int, gentle: bool) -> PackedStringArray:
	var obstacles := PackedStringArray()
	obstacles.resize(row.length() + 2)
	var animal := -1
	for i in row.length():
		var cell := row[i]
		if cell in RoadPatterns.SHOULDER:
			if _road_items:
				obstacles[0 if i == 0 else -1] = RoadPatterns.SHOULDER[cell]
		elif cell in RoadPatterns.FIXED:
			var kind: String = RoadPatterns.FIXED[cell]
			if not _road_items and kind not in HAZARDS:
				kind = "cone" if cell == "c" else "pothole"
			obstacles[i + 1] = kind
		elif cell in "XFA":
			var kind := _pattern_hazard(z, marker, cell)
			if RoadHazards.DEFINITIONS.get(kind, {}).get("bumper", false):
				if animal >= 0:
					continue
				animal = i + 1
			obstacles[i + 1] = kind
	if animal >= 0:
		RoadPatterns.flank_bumper(obstacles, row, animal, _placement_rng, gentle)
	return obstacles


func _add_pattern_row(row: String, z: float, marker: int, cones := 0, gentle := false, jump_lane := -1) -> void:
	var obstacles := _pattern_obstacles(row, z, marker, gentle)
	var free := lanes.size()
	for i in row.length():
		if row[i] in "Vv" or RoadHazards.blocks_lane(obstacles[i + 1]):
			free -= 1
	var narrow := free <= (2 if lanes.size() == 5 else 1)
	var metres := Road.metres_at_z(road_z + z) if cones > 0 else 0.0
	if cones >= 1:
		_add_pattern_cones(obstacles, metres - RoadPatterns.CONE_OFFSET)
	for i in row.length():
		var lane: float = lanes[i]
		var cell := row[i]
		var kind := obstacles[i + 1]
		if not kind.is_empty():
			# Les grands arbres de profil demandent une case de réserve côté intérieur.
			var wide := (i == 0 and row[1] == ".") or (i == row.length() - 1 and row[-2] == ".")
			_add_pattern_hazard(lane, z, kind, wide, narrow)
		elif cell in "Vv":
			if _road_items:
				_traffic.plan_pattern_vehicle(lane, road_z + z, -1 if cell == "V" else 1)
		elif cell == "+":
			if _road_items:
				_add_road_loot(lane, z)
			else:
				_add_road_loot(lane, z, BASIC_LOOT)
		elif cell in "^=":
			_add_pattern_gate(jump_lane if jump_lane >= 0 else i, z, cell == "^" or not _road_items)
	if not obstacles[0].is_empty():
		_add_shoulder_hazard(-1.0, z, obstacles[0])
	if not obstacles[-1].is_empty():
		_add_shoulder_hazard(1.0, z, obstacles[-1])
	if cones == 2:
		_add_pattern_cones(obstacles, metres + RoadPatterns.CONE_OFFSET)


# La voie indiquée reste incluse lorsque le tremplin ou le radar s’élargit.
func _add_pattern_gate(index: int, z: float, ramp: bool) -> void:
	var width := 1
	if _road_items:
		width = _ramp_width(_placement_rng.randi_range(0, 99)) if ramp else _placement_rng.randi_range(1, lanes.size())
	var first := _placement_rng.randi_range(maxi(0, index - width + 1), mini(index, lanes.size() - width))
	var properties := {"lane_count": width}
	if not ramp:
		properties.speed_limit = RADAR_LIMITS[_placement_rng.randi_range(0, RADAR_LIMITS.size() - 1)]
	_add_object(lanes[first] + (width - 1) * 0.5, z, "ramp" if ramp else "radar", properties)


func _add_pattern_hazard(lane: float, z: float, kind: String, wide: bool, narrow: bool) -> void:
	if not wide and kind in RoadHazards.TREES:
		var yaw := RoadHazards.orientation(kind, _object_appearance_roll(_object_id + 1))
		var spacing := LANE_WIDTH * cos(atan(road_slope(road_z + z)))
		if RoadHazards.lateral_half_span(kind, yaw) + BUS_HALF_WIDTH + 0.16 >= spacing:
			# Conserver la voie adjacente et ne pas décaler les tirages suivants.
			kind = "branch"
	_add_object(lane, z, kind, {"narrow": narrow or (wide and kind in RoadHazards.TREES)})


func _pattern_hazard(z: float, marker: int, cell: String) -> String:
	if _road_items:
		if cell != "X":
			return RoadHazards.themed(biome_for_lap(marker), _placement_rng.randi(), cell == "A")
		var roll := _placement_rng.randi_range(0, RARE_HAZARD_ROLLS - 1)
		if road_z + z >= 250.0:
			# Seules les cases X, plus rares que les obstacles fixes, portent ces effets.
			if roll < 2 * RARE_HAZARDS.size():
				var kind: String = RARE_HAZARDS[roll % RARE_HAZARDS.size()]
				if _road_loot_unlocked(kind, lap_for_road_marker(marker)):
					return kind
			if roll == 2 * RARE_HAZARDS.size() and _oil_spills_unlocked:
				return OIL_SPILL
		if roll >= RARE_HAZARD_ROLLS - 5:
			return "rockfall"
		if roll >= 8:
			return RoadHazards.pick(biome_for_lap(marker), _placement_rng.randi())
	return HAZARDS[_placement_rng.randi_range(0, HAZARDS.size() - 1)]


func _add_road_loot(lane: float, z: float, allowed_loot: Array[String] = []) -> void:
	if not _boss_active() and Road.is_stop_clearway(road_z + z):
		return
	var kind := _roll_road_loot(z, allowed_loot)
	if not kind.is_empty():
		_add_object(lane, z, kind)


func _roll_road_loot(z: float, allowed_loot: Array[String] = []) -> String:
	var spawn_z := road_z + z
	var level := _loot_lap(z)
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
		if not allowed_loot.is_empty() and kind not in allowed_loot:
			continue
		if nearby.has(kind) or spawn_z - LOOT_CONTACT_MARGIN < _loot_ready_z.get(kind, -INF):
			continue
		if not _road_loot_unlocked(kind, level):
			continue
		eligible.append(kind)
		total_weight += int(LOOT_WEIGHTS[kind])
	if total_weight == 0:
		return ""
	var roll := _loot_rng.randi_range(1, total_weight)
	# Une chance supplémentaire sur vingt au premier emplacement admissible
	# du tour. Son tirage indépendant conserve les suites aléatoires de la route.
	if talent_ranks.get("rocket", 0) and "rocket" in eligible:
		if level > _rocket_roll_lap:
			_rocket_roll_lap = level
			if hash(Vector2i(course_seed, level)) % 20 == 0:
				return "rocket"
	for kind in eligible:
		roll -= int(LOOT_WEIGHTS[kind])
		if roll <= 0:
			return kind
	return ""


static func _loot_cooldown(kind: String) -> float:
	return LOOT_COOLDOWN_OVERRIDES.get(kind, LOOT_COOLDOWN_METRES)


static func is_pickup(kind: String) -> bool:
	return LOOT_WEIGHTS.has(kind)


static func _pickup_type(kind: String) -> String:
	return "spell" if kind in SPELLS else "effect"


func has_passed_object(object: Dictionary) -> bool:
	return object.passed if _teammate == null else _passed_objects.has(object.id)


func _clear_road_objects() -> void:
	# Les transitions de boss contournent la purge habituelle derrière les bus.
	_traffic.pattern_queue.clear()
	objects.clear()
	_passed_objects.clear()
	var partner = teammate()
	if partner != null:
		partner._passed_objects.clear()


func _check_objects(travel: float) -> void:
	var driver = world_driver()
	var deferred: bool = driver._defer_warps
	driver._defer_warps = true
	var shared: Array[Dictionary] = driver._objects
	var delta := boss_relative_z(0.0)
	var dodges := 0
	# Un obstacle reste accessible tant que le bus peut revenir à sa hauteur.
	var depth_z := road_z - course_z()
	for object in shared:
		if _world_driver == null:
			object.z -= travel
		if object.type == Jackie.DISCO_BALL and boss is Jackie and not object.get("collected", false):
			boss.try_reveal_disco_ball(driver, object)
		var local_z: float = object.z + delta
		# La boule de Jackie se révèle au loin, avant les tests de collision.
		if local_z > RoadHazards.CONTACT_RANGE or has_passed_object(object) or object.has("impact") \
				or object.get("collected", false) or health <= 0.0 or alien_transport_active():
			continue
		var reach := RoadHazards.CONTACT_RANGE if RoadHazards.DEFINITIONS.has(object.type) else 4.5
		if local_z <= reach and _snowplow_at(road_z + local_z, object.lane) == null:
			var bus_x := road_x(road_z) + lane_x * LANE_WIDTH
			if _check_contact(object, bus_x, local_z, depth_z):
				dodges += 1
	if _world_driver == null:
		_prune_objects()
	if dodges > 0:
		_reward("dodge", 10, 0, dodges)
	if not deferred:
		driver._finish_warps()


func _prune_objects(keep_rear := true) -> void:
	var partner = teammate()
	var plowing: bool = not snowplow.is_empty() or (partner != null and not partner.snowplow.is_empty())
	var rear_z := course_z() - (Road.REAR_VISIBILITY_METRES if keep_rear else 0.0)
	var kept := 0
	for index in _objects.size():
		var object := _objects[index]
		if road_z + object.z > rear_z and not object.get("collected", false):
			var plow = _snowplow_at(road_z + object.z, object.lane) if plowing else null
			if plow == null:
				if kept != index:
					_objects[kept] = object
				kept += 1
				continue
			plow._record_snowplowed(object, "objects", road_z - plow.road_z)
		_passed_objects.erase(object.id)
		if partner != null:
			partner._passed_objects.erase(object.id)
	if kept < _objects.size():
		_objects.resize(kept)


func _mark_object_passed(object: Dictionary) -> void:
	var partner = teammate()
	if partner != null:
		_passed_objects[object.id] = true
	object.passed = partner == null or partner._passed_objects.has(object.id)


func _check_contact(object: Dictionary, bus_x: float, z: float, depth_z: float) -> bool:
	var object_z := road_z + z
	var road_angle := atan(road_slope(object_z)) + float(object.get("yaw", 0.0))
	var offset := road_x(object_z) + float(object.lane) * LANE_WIDTH - bus_x
	var dx := offset * cos(road_angle) - z * sin(road_angle)
	var dz := offset * sin(road_angle) + z * cos(road_angle)
	var type: String = object.type
	var ghost := active_bonus == "ghost"
	if type == "ramp":
		if dz <= 0.0:
			_mark_object_passed(object)
			var half_width := ramp_half_width(int(object.get("lane_count", 1)))
			# Au premier contact du rebond, le ballon dirige encore la trajectoire.
			if not ghost and jump_height == 0.0 and balloon_elapsed < 0.0 and dz >= -2.6 and absf(dx) <= half_width:
				_take_off()
		return false
	if type == "radar":
		if dz <= 0.0:
			_mark_object_passed(object)
			if (not ghost and jump_height <= RADAR_HEIGHT and dz >= -2.6
					and absf(dx) <= radar_half_width(int(object.get("lane_count", 1)))):
				_encounter(object)
		return false
	if _boss_active() and boss.pickup_footprints.has(type):
		var footprint: Vector2 = boss.pickup_footprints[type]
		if jump_height == 0.0 and _touches(dx, dz, world_heading - road_angle, footprint.x, footprint.y):
			_mark_object_passed(object)
			object.collected = true
			boss.collect(type, self)
		elif z + depth_z < -4.5:
			_mark_object_passed(object)
		return false
	var hazard: Dictionary = RoadHazards.DEFINITIONS.get(type, {})
	var dimensions: Vector2
	var contact_height: float
	if hazard.is_empty():
		if not FOOTPRINTS.has(type):
			return false
		dimensions = Vector2(FOOTPRINTS[type][0], FOOTPRINTS[type][1])
		contact_height = CONTACT_HEIGHTS.get(type, 0.0)
	else:
		dimensions = object.get("footprint", hazard.footprint)
		contact_height = object.get("contact_height", hazard.height)
	if jump_height <= contact_height and _touches(dx, dz, world_heading - road_angle, dimensions.x, dimensions.y):
		if object.get("pickup_type", _pickup_type(type)) == "spell":
			if spell_queue.size() >= spell_capacity() or object.get("spell_owner", player_index) != player_index:
				return false
		_mark_object_passed(object)
		if ghost:
			return false
		_record_road_impact(object, object_z)
		if not hazard.is_empty():
			_encounter_road_hazard(object, hazard)
			return false
		object.collected = type not in ["pothole", "rockfall"]
		_encounter(object)
	elif z + depth_z < -(4.5 if hazard.is_empty() else RoadHazards.CONTACT_RANGE):
		_mark_object_passed(object)
		return not ghost and not object.get("shoulder", false) \
			and (type in HAZARDS or type in RARE_HAZARDS or type == "rockfall" or type == OIL_SPILL
				or hazard.has("damage") or hazard.get("bumper", false))
	return false


func _record_road_impact(object: Dictionary, object_z: float) -> void:
	# Le mouvement visuel ne modifie pas l’empreinte accessible au second bus.
	var side := signf(float(object.lane))
	if side == 0.0:
		side = signf(object.lane - lane_x)
	if side == 0.0:
		side = 1.0 if int(object.id) % 2 != 0 else -1.0
	impacts.append({"type": object.type, "object_id": object.id,
		"x": road_x(object_z) + object.lane * LANE_WIDTH, "z": object_z,
		"yaw": atan(road_slope(object_z)), "side": side, "speed": speed / 3.6,
		"start": time, "duration": IMPACT_DURATIONS.get(object.type, 0.60)})


func _encounter_road_hazard(object: Dictionary, definition: Dictionary) -> void:
	if definition.get("bumper", false):
		_bump_from(object.lane, object.id)
	elif object.type in RoadHazards.BREAKDOWNS:
		Traffic.collide(self, object, definition)
	elif object.type == RoadHazards.COW_PAT:
		tire_tracks.soil(rear_wheels)
	elif object.type == RoadHazards.DELIVERY_BOX:
		object.collected = true
		_event("delivery_box_hit")
	elif rocket_remaining <= 0.0 and rocket_grace <= 0.0 and not _consume_shield():
		_take_damage(definition.damage)
		hit = 0.65
		_event("road_hazard_hit")
		if health == 0.0:
			end_run()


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


func _reward(kind: String, base_points: int, combo_gain := 0, count := 1) -> int:
	combo_hundredths += combo_gain
	@warning_ignore("integer_division")
	var points := (base_points * combo_hundredths + 50) / 100
	_event(kind, points * count)
	return points * count


func _reduce_combo(penalty: int) -> void:
	combo_hundredths = maxi(BASE_COMBO_HUNDREDTHS, combo_hundredths - penalty)


func _update_score() -> void:
	score = floori(distance) + _bonus
	if career:
		quests.record_score(score)


func _event(kind: String, points := 0) -> void:
	if kind == "boss_defeated" and boss != null:
		powers.defeat(boss.id)
		# Seul le pilote de la route chronomètre les victoires observées.
		# Les pouvoirs peuvent aussi provenir d’une ancienne sauvegarde.
		if _world_driver == null and debug_boss_lap == 0 and boss.id in Career.BOSSES and boss.id not in _boss_wins:
			_boss_wins.append(boss.id)
			if _boss_wins.size() == Career.BOSSES.size():
				_speedrun_ms = maxi(1, roundi((time - _speedrun_start) * 1000.0))
	if career:
		match kind:
			"ticket":
				quests.collect("tickets", 1)
			"stop_departed":
				quests.collect("passengers", passengers.entering.size())
			"boss_defeated":
				if boss != null:
					quests.reach("boss_" + boss.id)
		if points < 0:
			# Les mètres parcourus juste avant une infraction peuvent franchir un palier.
			quests.record_score(floori(distance) + _bonus)
	points = maxi(points, -floori(distance) - _bonus)
	_bonus += points
	_update_score()
	event_happened.emit(kind, points)


func store_spell(kind: String) -> bool:
	if spell_queue.size() >= spell_capacity():
		return false
	spell_queue.append(kind)
	return true


func _encounter(object: Dictionary) -> void:
	var type: String = object.type
	var is_spell: bool = object.get("pickup_type", _pickup_type(type)) == "spell"
	if is_spell and spell_queue.size() >= spell_capacity():
		return
	if _road_items and boss == null and LOOT_WEIGHTS.has(type):
		world_driver()._loot_ready_z[type] = road_z + _loot_cooldown(type)
	if is_spell:
		if store_spell(type):
			_reward("jump_stored" if type == "jump" else type, 0 if type == "rocket" else 50, PICKUP_COMBO_GAIN)
		return
	match type:
		"hypnosis":
			_hypnosis_end_distance = distance + HYPNOSIS_METRES
			if boss is Jackie and object.has("jackie_car_id"):
				boss.link_player(self, object.jackie_car_id)
		Jackie.HOTDOG:
			_hit_boss_projectile()
			return
		"stop_sign":
			_record_infraction()
			_end_dodge()
			_stop_sign_entry_speed = speed
			_stop_sign_remaining = STOP_SIGN_SECONDS
			braking = true
			_cancel_shared_propulsion()
		"oil", OIL_SPILL:
			_end_dodge()
			# "oil" est la flaque d’eau historique. L’huile ne dépend pas d’Hydrophobe.
			_slip_scale = 1.0 - 0.1 * int(talent_ranks.get("hydro", 0)) if type == "oil" else 1.0
			slip = SLIP_SECONDS * _slip_scale
			_slide_direction = -1.0 if _random() < 0.5 else 1.0
			if teammate() == null:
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
		"shield", "super_shield", "spring", "super_spring", "shock_absorber", "ghost", "warp", "bumper":
			_apply_effect(type)
			_reward(type, 50, PICKUP_COMBO_GAIN)
			return
		"radar":
			if radar_speed_ok(object):
				_reward("radar_clear", 80, 25)
				if boss is Michu:
					boss.pass_limiter(self)
			elif _radar_margin(object) == 0:
				_event("michu_at_limit")
			else:
				_record_infraction()
				_reduce_combo(150)
				_event("speeding", -100)
				radar_speeding.emit(object.lane, world_driver().road_z + object.z)
			return
		"rocket":
			# Fusée déjà sur la route dans une sauvegarde antérieure.
			_ignite_rocket()
			_reward("spell_rocket", 0, PICKUP_COMBO_GAIN)
			return
	_event(type)
	if health == 0:
		end_run()


func _apply_effect(kind: String) -> void:
	match kind:
		"shield", "super_shield":
			_clear_active_bonus()
			if kind == "super_shield":
				super_shield_charges = 3
			shield_active = true
		"warp":
			var driver = world_driver()
			if driver._defer_warps:
				driver._pending_warps += 1
			else:
				driver._warp()
		"bumper":
			bumper_health = 1.0
		_:
			_activate_road_bonus(kind)


func _spell_impact(kind: String, duration: float) -> Dictionary:
	var effect := {"type": kind, "start": time, "duration": duration,
		"x": road_x(road_z) + lane_x * LANE_WIDTH, "z": road_z, "height": jump_height, "yaw": world_heading}
	impacts.append(effect)
	return effect


func _finish_warps() -> void:
	# Les deux bus et le trafic doivent avoir fini le même sous-pas avant de
	# déplacer le repère commun. Un aimant activé avant ce pas agit immédiatement.
	_defer_warps = false
	while _pending_warps > 0:
		_pending_warps -= 1
		_warp()


func _warp() -> void:
	var reference := Road.z_at_distance(Road.metres_at_z(course_z()) + WARP_METRES)
	var previous_z := road_z
	var players := contact_drivers()
	for player in players:
		player._spell_impact("spell_warp", 0.70)
		player._end_dodge()
		player.road_z = player._road_z_at_course(reference)
		EpicSpell.rebase(player.epic, WARP_METRES)
		if player.attack_spell != null and player.attack_spell.kind == AttackSpell.ULTRA_EAGLE:
			player.attack_spell.warp_flock(WARP_METRES)
		player.steer = 0.0
		player.heading = 0.0
		player.world_heading = atan(road_slope(player.road_z))
		player._lane_motion = 0.0
	# Le saut de position ne rapporte ni mètres conduits ni esquives.
	_shift_road_items(previous_z - road_z)
	_prune_objects(false)
	for player in players:
		player._clear_landing_zone()
		player._update_lap()
		player._guide_through_toll(0.0)
		player._update_wheel_contact()
	if _toll != null:
		_update_toll_passage()


func _attract_items(kind: String) -> void:
	var effect := _spell_impact("spell_" + kind, MAGNET_SECONDS)
	effect.items = []
	# La répartition et les départs des objets persistent avec le vortex en sauvegarde.
	effect.magnet_next = 0
	_sweep_magnet(effect)


func _sweep_magnet(effect: Dictionary) -> void:
	var driver = world_driver()
	var charged: bool = effect.type == "spell_super_magnet"
	var before: int = effect.items.size()
	var pickups: Array[Dictionary] = []
	# Figer le cercle et les positions avant de distribuer les bonus. Un warp
	# aspiré peut déplacer le lanceur pendant cette même activation.
	effect.x = road_x(road_z) + lane_x * LANE_WIDTH
	effect.z = road_z
	for item: Dictionary in driver._objects:
		if item.get("collected", false) or item.has("impact"):
			continue
		var pickup := is_pickup(item.type)
		if not pickup and (not charged or (boss != null and boss.pickup_footprints.has(item.type))):
			continue
		if not _magnet_capture(effect, item, driver.road_z + item.z):
			continue
		item.collected = true
		if pickup:
			pickups.append({"object": item, "motion": effect.items.back()})
	if charged:
		var vehicles: Array[Dictionary] = driver._traffic.vehicles
		for i in range(vehicles.size() - 1, -1, -1):
			var car := vehicles[i]
			if not car.has("impact") and _magnet_capture(effect, car, driver.road_z + car.z):
				vehicles.remove_at(i)
	if effect.items.size() == before:
		return
	driver._prune_objects()
	# Alterner les joueurs en commençant par le lanceur, sans écraser un sort,
	# ni détourner une scie réservée. Les effets automatiques restent immédiats.
	var players := contact_drivers()
	for capture in pickups:
		var item: Dictionary = capture.object
		for offset in players.size():
			var index: int = (effect.magnet_next + offset) % players.size()
			var recipient = players[index]
			if item.get("spell_owner", recipient.player_index) != recipient.player_index:
				continue
			if item.type in SPELLS and recipient.spell_queue.size() >= recipient.spell_capacity():
				continue
			capture.motion.recipient = recipient.player_index
			recipient._encounter(item)
			effect.magnet_next = (index + 1) % players.size()
			break


func _magnet_capture(effect: Dictionary, item: Dictionary, z: float) -> bool:
	if absf(z - effect.z) > MAGNET_RADIUS:
		return false
	var x: float = road_x(z) + item.lane * LANE_WIDTH
	if Vector2(x - effect.x, z - effect.z).length_squared() > MAGNET_RADIUS * MAGNET_RADIUS:
		return false
	effect.items.append({"type": item.type, "x": x, "z": z, "height": item.get("height", 0.0), "start": time})
	return true


func _ignite_rocket() -> void:
	_clear_active_bonus()
	rocket_remaining = 400.0
	rocket_grace = 0.0


func _cancel_shared_propulsion() -> void:
	for player in [self, teammate()]:
		if player != null:
			player.boost = 0.0
			player.rocket_remaining = 0.0
			player.rocket_grace = 0.0


func _begin_alien_transport() -> void:
	var driver = world_driver()
	var partner = driver.teammate()
	var shared: bool = partner != null and partner._can_join_alien_transport()
	driver._alien_transport = AlienRide.new()
	driver._alien_transport.begin(driver, shared)
	_clear_active_bonus()
	_cancel_shared_propulsion()
	for player in [driver, partner] if shared else [driver]:
		player.slip = 0.0
		player.steer = 0.0
		player._reset_jump()
		player.release_controls()


func _activate_road_bonus(kind: String) -> void:
	if kind in ["spring", "super_spring"]:
		if kind == "super_spring":
			super_spring_charges = 3
		spring_ready = true
		return
	_clear_active_bonus()
	boost = 0.0
	shield_active = super_shield_charges > 0
	slip = 0.0
	if kind == "snowflake":
		var end_z := Road.z_at_distance(Road.metres_at_z(road_z) + SNOWPLOW_METRES)
		snowplow = {"z": road_z, "end_z": end_z, "lane": lane_x, "start": time,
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


func _snowplow_contains(z: float, lane: float) -> bool:
	# Une cible centrée exactement sur un bord reste sur la voie voisine.
	return not snowplow.is_empty() and z >= snowplow.z and z <= snowplow.end_z \
		and absf(lane - snowplow.get("lane", 0.0)) < SNOWPLOW_HALF_LANES


func _snowplow_at(z: float, lane: float):
	if _snowplow_contains(z, lane):
		return self
	var partner = teammate()
	return partner if partner != null and partner._snowplow_contains(z, lane) else null


func _record_snowplowed(item: Dictionary, group: String, z_delta := 0.0) -> void:
	var record := item.duplicate()
	record.z += road_z + z_delta
	record.cleared_at = time
	snowplow[group].append(record)


func _clear_landing_zone() -> void:
	var driver = world_driver()
	var partner = teammate()
	var delta := boss_relative_z(0.0)
	driver._traffic.clear_landing_zone(delta)
	for index in range(driver._objects.size() - 1, -1, -1):
		var item: Dictionary = driver._objects[index]
		if absf(item.z + delta) < 8.0:
			_passed_objects.erase(item.id)
			if partner != null:
				partner._passed_objects.erase(item.id)
			driver._objects.remove_at(index)


func _consume_shield() -> bool:
	var partner = teammate()
	if epic.get("kind") == "ultra_turtle" or (partner != null and partner.epic.get("kind") == "ultra_turtle"):
		return true
	if not shield_active:
		return false
	var golden := super_shield_charges > 0
	if golden:
		super_shield_charges -= 1
	shield_active = super_shield_charges > 0
	impacts.append({
		"type": "shield_used", "golden": golden, "x": road_x(road_z) + lane_x * LANE_WIDTH, "z": road_z,
		"yaw": world_heading - spin_axis.y * spin_angle, "height": jump_height,
		"velocity": Vector2(sin(world_heading), cos(world_heading)) * (speed / 3.6),
		"start": time, "duration": SHIELD_BREAK_SECONDS,
	})
	_event("shield_block" if shield_active else "shield_used")
	return true


func _take_off(event := "jump") -> void:
	_end_dodge()
	var rabbit := can_rabbit_jump()
	var has_spring := rabbit or spring_ready
	var second := event == "double_jump_again"
	if not second:
		airstyle_count = 0
	if has_spring or event != "jump":
		var impulse := _spell_impact("spell_jump", 0.62)
		impulse.second = second
		impulse.spring = has_spring
	if not rabbit:
		if super_spring_charges > 0:
			super_spring_charges -= 1
		spring_ready = super_spring_charges > 0
	_jump_scale = 1.0
	if has_spring:
		_jump_scale = SPRING_JUMP_SCALE
	elif active_bonus == "shock_absorber":
		_jump_scale = SHOCK_JUMP_SCALE
	var momentum := clampf((speed - 30.0) / 115.0, 0.0, 1.0)
	_jump_progress = 0.0
	var duration := SPRING_JUMP_SECONDS if has_spring else (0.60 + 0.68 * momentum) * _jump_scale
	_jump_peak = (1.75 + 2.9 * momentum) * _jump_scale
	_jump_start_height = 0.45 * _jump_scale
	if second or has_spring:
		# Plafonner le vrai sommet de la parabole, départ du bus compris.
		var peak := _jump_peak + _jump_start_height * 0.5 + _jump_start_height ** 2 / (16.0 * _jump_peak)
		_jump_start_height = jump_height if second else 0.45
		var rise := minf(peak, SPRING_JUMP_HEIGHT) - _jump_start_height
		if second:
			rise = clampf(DOUBLE_JUMP_HEIGHT - _jump_start_height, 0.0, peak)
		_jump_peak = ((sqrt(rise) + sqrt(rise + _jump_start_height)) * 0.5) ** 2
		if second and not has_spring:
			duration *= sqrt(_jump_peak / peak)
	_jump_rate = maxf(1.0 / duration, speed / (3.6 * MAX_JUMP_METRES))
	jump_height = _jump_start_height
	_update_wheel_contact()
	# Le lapin permet de prolonger le même saut à volonté. Seul le départ
	# depuis le sol marque des points, les figures restent comptées en vol.
	if rabbit and second:
		_event("rabbit_bounce")
	else:
		_reward("spring_jump" if has_spring and event == "jump" else event, 200 if has_spring else 100, 10)


func _set_input(steering: float) -> void:
	_input = signf(_dodge_lanes) if dodging and not _dodge_forced else steering


func _read_spin_input(steering: float, depth: float) -> void:
	# Suivre les deux axes dès le sol. Une direction maintenue au décollage
	# laisse l'autre libre et ne relance jamais une figure toute seule.
	var axes := Vector2(signf(steering) if absf(steering) >= SPIN_THRESHOLD else 0.0,
		signf(depth) if absf(depth) >= SPIN_THRESHOLD else 0.0)
	var lateral := axes.x != 0.0 and axes.x != _held_axes.x
	var longitudinal := axes.y != 0.0 and axes.y != _held_axes.y
	_held_axes = axes
	if phase == "driving" and hypnosis_distance_remaining > 0.0:
		axes = -axes
	if lateral and (not longitudinal or absf(steering) >= absf(depth)):
		_request_spin(Vector3.FORWARD * axes.x)
	elif longitudinal:
		_request_spin(Vector3.LEFT * axes.y)


func _airtime_left() -> float:
	if phase == "crashing":
		return CRASH_SECONDS * (CRASH_TOUCHDOWN - crash_progress)
	# Le ballon et l’OVNI modifient aussi jump_height, mais seul un tremplin initialise _jump_rate.
	if phase == "driving" and _jump_rate > 0.0:
		return (1.0 - _jump_progress) / _jump_rate
	return 0.0


func _request_spin(axis: Vector3) -> void:
	# Accepter un appui un peu avant la fin du tour, sans prolonger le vol.
	var remaining := _spin_duration - _spin_elapsed
	var airtime := _airtime_left()
	if remaining > SPIN_BUFFER_SECONDS or airtime < remaining + MIN_SPIN_SECONDS:
		return
	if spin_axis != Vector3.ZERO:
		_queued_spin = axis
	else:
		_start_spin(axis, airtime)


func _start_spin(axis: Vector3, airtime: float) -> void:
	spin_axis = axis
	_spin_duration = minf(SPIN_SECONDS, airtime)
	if phase == "driving":
		spin_points = _reward("spin", 50, 5)


func _advance_spin(dt: float) -> void:
	if spin_axis == Vector3.ZERO:
		return
	_spin_elapsed += dt
	if _spin_elapsed + 1e-8 >= _spin_duration:
		# Une impulsion ou une figure mise en attente ne compte pas encore.
		if _jump_rate > 0.0 and phase in ["driving", "pulling_in", "boss_intro"]:
			airstyle_count += 1
		var next := _queued_spin
		var excess := maxf(0.0, _spin_elapsed - _spin_duration)
		_reset_spin()
		if next == Vector3.ZERO or _airtime_left() <= 0.0:
			return
		# La fraction du pas après le premier tour appartient déjà au second.
		_start_spin(next, _airtime_left() + excess)
		_spin_elapsed = excess
	spin_angle = TAU * smoothstep(0.0, _spin_duration, _spin_elapsed)


func _reset_spin() -> void:
	spin_axis = Vector3.ZERO
	spin_angle = 0.0
	spin_points = 0
	_queued_spin = Vector3.ZERO
	_spin_duration = 0.0
	_spin_elapsed = 0.0


func _land_before(seconds: float) -> void:
	if jump_height <= 0.0 or _jump_rate <= 0.0:
		return
	var rate := (1.0 - _jump_progress) / maxf(0.1, seconds - 0.1)
	if rate <= _jump_rate:
		return
	# Raccourcir la parabole sans déplacer le bus ni accélérer sa montée.
	# Le terme entre parenthèses dans _advance_jump reste identique à cet instant.
	var peak := _jump_peak * _jump_rate / rate
	_jump_start_height += 4.0 * (_jump_peak - peak) * _jump_progress
	_jump_peak = peak
	_jump_rate = rate


func _advance_jump(dt: float) -> void:
	var elapsed := balloon_elapsed
	if elapsed >= 0.0:
		if elapsed < BALLOON_BURST_AT:
			jump_height = BALLOON_HEIGHT * smoothstep(0.0, BALLOON_TRANSITION_SECONDS, elapsed)
		elif elapsed < BALLOON_TOUCHDOWN:
			var fall := inverse_lerp(BALLOON_BURST_AT, BALLOON_TOUCHDOWN, elapsed)
			jump_height = BALLOON_HEIGHT * (1.0 - fall * fall)
		else:
			var rebound := inverse_lerp(BALLOON_TOUCHDOWN, BALLOON_SECONDS, elapsed)
			jump_height = 0.65 * 4.0 * rebound * (1.0 - rebound)
		return
	if jump_height == 0.0:
		return
	# La fusée d’un des pilotes peut accélérer les deux bus après le décollage.
	_jump_rate = maxf(_jump_rate, speed / (3.6 * MAX_JUMP_METRES))
	_jump_progress = minf(1.0, _jump_progress + dt * _jump_rate)
	jump_height = (_jump_start_height + 4.0 * _jump_peak * _jump_progress) * (1.0 - _jump_progress)
	_advance_spin(dt)
	if _jump_progress == 1.0:
		var figures := airstyle_count
		_reset_jump()
		if active_spell in ["jump", "double_jump"]:
			_advance_spell()
		if figures >= Talents.airstyle_small_threshold(talent_ranks) and health > 0.0 \
				and phase in ["driving", "pulling_in", "boss_intro"]:
			_grant_airstyle(figures)


static func _airstyle_rarity(figures: int, roll: int, ranks: Dictionary = {}) -> String:
	if figures >= 6:
		return "EPIC"
	# À trois figures, le grand palier peut être atteint dès le premier gain.
	if figures < Talents.airstyle_big_threshold(ranks):
		return "C" if roll <= 75 else "U"
	if roll <= 20:
		return "C"
	if roll <= 80:
		return "U"
	return "R" if roll <= 95 else "EPIC"


func _grant_airstyle(figures: int) -> void:
	# Même récompense à la reprise et en LAN, sans modifier la route ni le tirage de l’autre pilote.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(course_seed, player_index, _airstyle_draws))
	_airstyle_draws += 1
	airstyle_figures = figures
	airstyle_rarity = _airstyle_rarity(figures, rng.randi_range(1, 100), talent_ranks)
	var choices: Array[String] = []
	var driver = world_driver()
	# Un GIGA encore verrouillé laisse place aux ULTRA disponibles.
	var giga: bool = figures >= 8 and driver._road_loot_unlocked(EpicSpell.GIGA)
	if airstyle_rarity == "EPIC" and not giga and not ULTRA_SPELLS.any(driver._road_loot_unlocked):
		# La fusée est accessible dès le départ, même sans autre pouvoir rare.
		airstyle_rarity = "R"
	for kind: String in AIRSTYLE_REWARDS[airstyle_rarity]:
		if airstyle_rarity == "EPIC" and (kind == EpicSpell.GIGA) != giga:
			continue
		if not driver._road_loot_unlocked(kind):
			continue
		# Le duel de Brice met de côté jusqu’à une file d’OVNI par pilote.
		if kind == "alien" and (boss != null or spell_queue.count(kind) + airstyle_pending.count(kind) >= spell_capacity()):
			continue
		if kind == "warp" and (phase != "driving" or driver.phase != "driving"):
			continue
		choices.append(kind)
	airstyle_reward = choices[rng.randi_range(0, choices.size() - 1)]
	if airstyle_reward in SPELLS:
		# Le saut qui vient de se terminer occupe encore son socle pendant le fondu.
		if active_spell == "jump" and _spell_finished_at >= 0.0 and spell_queue.size() >= spell_capacity():
			_consume_spell(0)
			active_spell = ""
		if not store_spell(airstyle_reward):
			airstyle_pending.append(airstyle_reward)
	else:
		_apply_effect(airstyle_reward)
	var burst := _spell_impact("airstyle", 1.15)
	burst.figures = figures
	burst.rarity = airstyle_rarity
	burst.reward = airstyle_reward
	_event("airstyle")


func _reset_jump() -> void:
	jump_height = 0.0
	airstyle_count = 0
	_jump_start_height = 0.0
	_reset_spin()
	_jump_progress = 0.0
	_jump_rate = 0.0
	_jump_peak = 0.0
	_jump_scale = 1.0
