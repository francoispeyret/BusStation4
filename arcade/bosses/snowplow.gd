extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
const BIOME := "snow"
const CORRIDOR_EXTRA_LANES := 0.5
const FOLLOW_DISTANCE := 42.0
const DEPOSIT_OFFSET := 12.0
const COOP_FIRST_JET_ATTACK_DISTANCE := 48.0
const COOP_JET_ATTACK_SPACING := 72.0
const COOP_JET_ATTACK_EDGE_MARGIN := 0.20
const FIRST_SHIELD_DISTANCE := 35.0
const SHIELD_SPACING := 175.0
const FIRST_PUDDLE_DISTANCE := FIRST_SHIELD_DISTANCE + SHIELD_SPACING * 0.5
const PUDDLE_BANK_INSET := 0.13
const SUPPLY_LOOKAHEAD := 210.0
const BANK_HIT_COOLDOWN := 1.4
const SNOWBALL_SECONDS := 0.80
const SNOWBALL_REAR_OFFSET := 4.2
const SNOWBALL_TARGET_HEIGHT := 2.4
const ASCENT_AT := 0.55
const OUTRO_SECONDS := 4.5
const OUTRO_COAST := 9.0
const PICKUP_INSTRUCTION := "Ramasse un bouclier"
const SHIELD_INSTRUCTION := "Roule sur un tas de neige"

var course: SnowCourse
var jets_active := false
var jets_started_at := 0.0
var ascent_progress := 0.0
var bridge_start_z := 0.0

var _next_shield_z := 0.0
var _shield_side := 0.0
var _next_puddle_z := 0.0
var _puddle_side := 1
var _next_jet_attack_z := INF
var _jet_attack_offset := 0.0
var _next_bank_hit_at: Dictionary[int, float] = {}
var _projectile_id := 0
var _ascent_started := false


func _init() -> void:
	id = "snowplow"
	title = "Le Chasse-neige"
	speaker = "La Valkyrie"
	dialogue = "Tu es arrivé sur mon domaine et les pistes ne sont pas encore ouvertes !\nTon bus n'est pas le bienvenu ! Que le plus valeureux de nous deux s'envole pour le valhalla !"
	biome = BIOME
	instruction = PICKUP_INSTRUCTION
	max_health = 10
	attack_spell_recovery = Taxi.RECOVERY_SECONDS
	entrance_progress = 0.0
	entrance_seconds = Taxi.ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS
	z = FOLLOW_DISTANCE


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	if previous < Taxi.ENTRANCE_DRIFT_AT and elapsed >= Taxi.ENTRANCE_DRIFT_AT:
		run.scoring.record("boss_drift")


func begin_combat(run) -> void:
	var width := float(run.player_count) + CORRIDOR_EXTRA_LANES
	var road_half_lanes: float = run.road_half_width / Road.LANE_WIDTH
	var landing_z: float = run.road_z + z - DEPOSIT_OFFSET
	course = SnowCourse.new(landing_z, width, road_half_lanes)
	if run.player_count > 1:
		_jet_attack_offset = maxf(0.0, road_half_lanes - width * 0.5 - COOP_JET_ATTACK_EDGE_MARGIN)
		_next_jet_attack_z = landing_z + COOP_FIRST_JET_ATTACK_DISTANCE
	_next_shield_z = run.road_z + FIRST_SHIELD_DISTANCE
	_next_puddle_z = run.road_z + FIRST_PUDDLE_DISTANCE
	jets_started_at = run.time
	jets_active = true


func fill_road(run) -> void:
	if not jets_active:
		return
	# Les objets suivent la géométrie des bancs jusqu’au prochain choix de cible.
	var supply_end := minf(run.road_z + SUPPLY_LOOKAHEAD, _next_jet_attack_z)
	while _next_shield_z < supply_end:
		var pickup_lane := course.center_lane(_next_shield_z) + 0.32 * _shield_side
		run.spawns.add_object(pickup_lane, _next_shield_z - run.road_z, "shield")
		_shield_side = 1.0 if _shield_side <= 0.0 else -1.0
		_next_shield_z += SHIELD_SPACING
	while _next_puddle_z < supply_end:
		var bank := course.bounds(_next_puddle_z, _puddle_side)
		var puddle_lane := bank.x - PUDDLE_BANK_INSET if _puddle_side > 0 else bank.y + PUDDLE_BANK_INSET
		run.spawns.add_object(puddle_lane, _next_puddle_z - run.road_z, "oil")
		_puddle_side = -_puddle_side
		_next_puddle_z += SHIELD_SPACING


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	var absolute_z: float = run.road_z + z
	var landing_z := absolute_z - DEPOSIT_OFFSET
	while landing_z >= _next_jet_attack_z:
		_begin_jet_attack(run)
	lane = course.center_lane(landing_z)
	course.extend(landing_z)
	var trailing_z: float = run.road_z
	for player in run.contact_drivers():
		trailing_z = minf(trailing_z, player.road_z)
	course.prune(trailing_z - 36.0)
	_advance_snowballs(run)
	if active and run.health > 0.0:
		for player in run.contact_drivers():
			_check_snow_contact(player)
		instruction = SHIELD_INSTRUCTION if run.shield_active else PICKUP_INSTRUCTION


func _begin_jet_attack(run) -> void:
	var target = _next_attack_target(run)
	var side := signf(target.lane_x)
	if side == 0.0:
		side = -1.0 if target.player_index == 0 else 1.0
	course.add_jet_attack(_next_jet_attack_z, -side * _jet_attack_offset)
	_next_jet_attack_z += COOP_JET_ATTACK_SPACING


func _check_snow_contact(run) -> void:
	if run.jump_height > 0.0 or run.speed <= 0.0:
		return
	var side := course.bank_side(run.lane_x, run.road_z)
	if side == 0:
		return
	if run.damage.consume_shield():
		course.clear(run.road_z, side)
		_projectile_id += 1
		var from_z: float = 1.0 - run.boss_relative_z(0.0)
		projectiles.append({"id": _projectile_id, "kind": "snowball", "lane": run.lane_x,
			"z": from_z, "height": 0.70, "progress": 0.0, "launched_at": run.time, "from_lane": run.lane_x,
			"from_z": from_z})
		_next_bank_hit_at[run.player_index] = run.time + BANK_HIT_COOLDOWN
		run.scoring.record("snowplow_snowball")
	elif run.time >= _next_bank_hit_at.get(run.player_index, 0.0):
		_next_bank_hit_at[run.player_index] = run.time + BANK_HIT_COOLDOWN
		run.damage.hit_boss_projectile(0.25, "snowplow_bank_hit")


func _advance_snowballs(run) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var progress := clampf((run.time - shot.launched_at) / SNOWBALL_SECONDS, 0.0, 1.0)
		shot.progress = progress
		shot.lane = lerpf(shot.from_lane, lane, smoothstep(0.0, 1.0, progress))
		shot.z = lerpf(shot.from_z, z - SNOWBALL_REAR_OFFSET, progress)
		shot.height = lerpf(0.70, SNOWBALL_TARGET_HEIGHT, progress) + 3.0 * sin(PI * progress)
		if progress >= 1.0:
			projectiles.remove_at(index)
			_take_hit(run, Taxi.RECOVERY_SECONDS)
			if not active:
				return


func stop_attacks() -> void:
	super.stop_attacks()
	jets_active = false


func begin_outro(run) -> void:
	bridge_start_z = run.road_z + z + OUTRO_COAST
	_set_outro_focus(bridge_start_z - OUTRO_COAST)


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	var absolute_z := bridge_start_z - OUTRO_COAST * (1.0 - minf(elapsed / ASCENT_AT, 1.0))
	z = absolute_z - run.road_z
	_set_outro_focus(absolute_z)
	ascent_progress = clampf((elapsed - ASCENT_AT) / (outro_seconds - ASCENT_AT), 0.0, 1.0)
	if not _ascent_started and elapsed >= ASCENT_AT:
		_ascent_started = true
		run.scoring.record("snowplow_ascension")


func _set_outro_focus(absolute_z: float) -> void:
	outro_focus = Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, 4.5, absolute_z)
