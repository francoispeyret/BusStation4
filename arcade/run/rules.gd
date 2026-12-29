extends RefCounted
## Valeurs de référence partagées par la simulation, la vue et les tests.
## Les fonctions de géométrie et les catalogues ne dépendent d’aucune partie.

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
const Median := preload("res://arcade/median.gd")
const RoadHazards := preload("res://arcade/road_hazards.gd")
const AttackSpell := preload("res://arcade/attack_spell.gd")
const HenSpell := preload("res://arcade/hen_spell.gd")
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

# Calendrier des combats et phases sans conduite.
const BOSS_INTERVAL := 10
const TAXI_BOSS_LAP := BOSS_INTERVAL
const SNOWPLOW_BOSS_LAP := 2 * BOSS_INTERVAL
const ALIEN_BOSS_LAP := 3 * BOSS_INTERVAL
const SURFER_BOSS_LAP := 4 * BOSS_INTERVAL
const JACKIE_BOSS_LAP := 5 * BOSS_INTERVAL
const SPIDER_BOSS_LAP := 6 * BOSS_INTERVAL
const GWEN_BOSS_LAP := 7 * BOSS_INTERVAL
const BOSS_SCHEDULE := {
	TAXI_BOSS_LAP: preload("res://arcade/bosses/taxi.gd"),
	SNOWPLOW_BOSS_LAP: preload("res://arcade/bosses/snowplow.gd"),
	ALIEN_BOSS_LAP: preload("res://arcade/bosses/alien.gd"),
	SURFER_BOSS_LAP: Surfer,
	JACKIE_BOSS_LAP: Jackie,
	SPIDER_BOSS_LAP: Spider,
	GWEN_BOSS_LAP: Gwen,
}
const LEGACY_BOSS_SWAPS := {40: Spider, 60: Surfer}
const MICHU_INFRACTIONS := 20
const MICHU_DEBUG_LAP := 2
const MAX_LEVEL_TEST_LAPS := 999
const BOSS_APPROACH_SPEED := 42.0
const BOSS_OUTRO_SPEED := 78.0
const CINEMATIC_PHASES := ["stopping", "crashing", "boss_intro", "boss_dialogue", "boss_outro", "respawning"]

# Gabarit du bus, direction et déplacements latéraux.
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

# Départ, vitesse longitudinale et freinage final.
const INTRO_SECONDS := 3.2
const CINEMATIC_PROTECTION_METRES := 50.0
const LAUNCH_WAIT := 0.65
const INITIAL_TARGET_SPEED := 70.0
const MAX_TARGET_SPEED := 90.0
const TARGET_SPEED_RATE := 40.0
const SHOULDER_SPEED_FACTOR := 0.70
const BRAKE_SECONDS := 3.0
const OUTRO_SECONDS := 4.5
const CRASH_SECONDS := 3.0
const CRASH_TOUCHDOWN := 0.64

# Arrêts au quai et conduite automatique.
const STOP_REQUEST_FAR := 120.0
const STOP_REQUEST_NEAR := 20.0
const STOP_REJOIN_METRES := 22.0
const STOP_REJOIN_SECONDS := 3.2
const SCENIC_CRUISE_SPEED := 52.0
const SCENIC_STOP_APPROACH := 75.0

# Sauts et figures.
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

# Propulsion, radars et effets de route.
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

# File de sorts et récompenses de figures.
const MAX_SPELL_CAPACITY := Talents.BASE_SPELL_CAPACITY + Talents.LIMITS.capacity
const AIRSTYLE_ULTRA_CHANCE := 5
const ULTRA_SPELLS := [AttackSpell.ULTRA_EAGLE] + EpicSpell.ULTRAS
const EPIC_REWARDS := ULTRA_SPELLS + [HenSpell.MEGA]
const EPIC_SPELLS := EPIC_REWARDS + [EpicSpell.GIGA]
const SPELLS := ["snowflake", "alien", "balloon", "jump", "double_jump", "magnet", "super_magnet", "rocket"] \
	+ AttackSpell.KINDS + EpicSpell.KINDS + [HenSpell.HEN, HenSpell.SUPER]
# Pouvoirs marqués « Oui » dans la colonne AIRSTYLE. Le tirage des figures
# est indépendant des poids et des délais d’apparition sur la route.
const AIRSTYLE_REWARDS := {
	"C": ["spring", "shield", "bumper", AttackSpell.EAGLE, AttackSpell.BIKE, Surfer.BALL, "jump", "balloon"],
	"U": ["warp", "super_spring", "double_jump", AttackSpell.SAW, "magnet", AttackSpell.SUPER_BIKE, AttackSpell.SUPER_EAGLE, HenSpell.HEN],
	"R": ["super_shield", "snowflake", "alien", "super_magnet", AttackSpell.SUPER_SAW, "rocket", AttackSpell.MEGA_EAGLE, HenSpell.SUPER],
	"EPIC": EPIC_SPELLS,
}
const MAGNET_RADIUS := 2.5 * LANE_WIDTH
const MAGNET_SECONDS := 3.0
const BALLOON_SECONDS := 4.0
const BALLOON_TRANSITION_SECONDS := 0.52
const BALLOON_HEIGHT := RADAR_HEIGHT + 1.10
const BALLOON_BURST_AT := BALLOON_SECONDS - 0.60
const BALLOON_TOUCHDOWN := BALLOON_SECONDS - 0.20

# Score et pénalités de combo.
const BASE_COMBO_HUNDREDTHS := 100
const PICKUP_COMBO_GAIN := 5
const SHOULDER_COMBO_METRES := 10.0
const SHOULDER_COMBO_PENALTY := 10

# Placement des objets et fréquence des récompenses.
const LANES := [-1, 0, 1]
const COOP_LANES := [-2, -1, 0, 1, 2]
const HAZARDS := ["cone", "barrier", "oil", "pothole"]
const OIL_SPILL := "oil_spill"
const RARE_HAZARDS := ["hypnosis", "stop_sign"]
const RARE_HAZARD_ROLLS := 40
const BASIC_LOOT: Array[String] = ["boost", "repair", "rocket"]
# Les pouvoirs épiques ne sont jamais posés directement sur la route.
const LOOT_WEIGHTS := {
	"boost": 24, "ticket": 20, "spring": 20, "shock_absorber": 12, "repair": 9,
	"bumper": 7, "shield": 5, "snowflake": 1, "ghost": 3, "balloon": 5, "rocket": 2, "alien": 1,
	AttackSpell.SAW: 3, AttackSpell.EAGLE: 5, Surfer.BALL: 5,
	"warp": 3, "super_spring": 5, "super_shield": 1,
	"jump": 5, "double_jump": 3, "magnet": 3, "super_magnet": 1,
	AttackSpell.BIKE: 5, AttackSpell.SUPER_BIKE: 3, AttackSpell.SUPER_EAGLE: 3,
	AttackSpell.MEGA_EAGLE: 1, AttackSpell.SUPER_SAW: 1,
	HenSpell.HEN: 3, HenSpell.SUPER: 1,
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
	HenSpell.HEN: 300.0, HenSpell.SUPER: 500.0,
}
# La prise peut avoir lieu quelques mètres avant ou après la position de l’objet.
const LOOT_CONTACT_MARGIN := 6.0
const BONUS_METRES := {"shock_absorber": 120.0, "ghost": 200.0}

# Paysages et cycle de lumière.
const BIOMES := ["hills", "flowers", "village", "forest", "mesa", "desert", "beach", "bridge", "city", "snow", "canyon", "caldera", "geode", "salines", "savanna", "harbor"]
const PERIODS := ["Matin", "Journée", "Fin de journée", "Nuit"]
const LIGHT_CYCLE_SECONDS := 280.0
const LIGHT_PHASES := 4.0
const LIGHT_PERIOD_STARTS := [0.0, 56.0, 175.0, 210.0]
const LIGHT_NOON_PHASE := 1.27
const LIGHT_NOON_SECONDS := LIGHT_CYCLE_SECONDS * LIGHT_NOON_PHASE / LIGHT_PHASES
const CLEAR_NIGHT_PHASE := 3.42
const LIGHT_DAY_HOURS := 24.0

# Empreintes de collision et durée des impacts.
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
	HenSpell.HEN: [0.72, 0.48], HenSpell.SUPER: [0.72, 0.48],
	HenSpell.EGG: [0.58, 0.48], HenSpell.MEGA_EGG: [0.58, 0.48],
}
const CONTACT_HEIGHTS := {"rockfall": 1.12, "hypnosis": 2.42, "stop_sign": 2.86}


static func road_x(z: float) -> float:
	return Road.road_x(z)


static func road_slope(z: float) -> float:
	return Road.road_slope(z)


static func radar_half_width(lane_count: int) -> float:
	return lane_count * LANE_WIDTH * 0.5


static func ramp_half_width(lane_count: int) -> float:
	return lane_count * LANE_WIDTH * 0.5 if lane_count > 1 else 1.8


static func debug_bosses() -> Dictionary:
	# La borne d’essai de Michu ne réserve aucun tour en course.
	var catalog := BOSS_SCHEDULE.duplicate()
	catalog[MICHU_DEBUG_LAP] = Michu
	return catalog


static func _loot_cooldown(kind: String) -> float:
	return LOOT_COOLDOWN_OVERRIDES.get(kind, LOOT_COOLDOWN_METRES)


static func is_pickup(kind: String) -> bool:
	return LOOT_WEIGHTS.has(kind) or kind in HenSpell.EGGS


static func _pickup_type(kind: String) -> String:
	return "spell" if kind in SPELLS else "effect"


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


static func _airstyle_rarity(figures: int, roll: int, ranks: Dictionary = {}) -> String:
	if figures >= Talents.airstyle_ultra_threshold(ranks):
		return "EPIC"
	# À trois figures, le grand palier peut être atteint dès le premier gain.
	if figures < Talents.airstyle_big_threshold(ranks):
		return "C" if roll <= 75 else "U"
	if roll <= 20:
		return "C"
	if roll <= 80:
		return "U"
	return "R" if roll <= 100 - AIRSTYLE_ULTRA_CHANCE else "EPIC"
