extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const BIOME := "desert"
const BOSS_WIDTH := 5.0 * Road.LANE_WIDTH
const ENTRANCE_SECONDS := 5.2
const ENTRANCE_MOVE_AT := 2.35
const FOLLOW_DISTANCE := 31.0
const CONTACT_DISTANCE := 7.8
const COOP_PURSUIT_SPEED := 10.0
const FLANK_INNER_LANE := 1.43
const FLANK_OUTER_LANE := BOSS_WIDTH / (2.0 * Road.LANE_WIDTH)
const SWEEP_SECONDS := Vector2(1.0, 3.0)
const SWEEP_WARNING_SECONDS := 0.6
const SWEEP_REST := 6.0
const SWEEP_EDGE := 2.22
const BEAM_HEIGHT := 1.1
const BEAM_RADIUS := 0.46
const BEAM_HALF_DEPTH := 1.10
const BEAM_AHEAD := 1.25
const CHARGE_SECONDS := 3.0
const CHARGE_DEPTH := 8.0
const CHARGE_HEIGHT := 2.35
const CHARGE_AHEAD := 2.15
const STOMP_INTERVAL := Vector2(4.0, 6.0)
const STOMP_WINDUP := 0.55
const STOMP_RECOVERY := 0.24
const STOMP_BEHIND := 2.2
const COLLAPSE_SECONDS := 0.95
const EXPLODE_AT := COLLAPSE_SECONDS + 3.0
const OUTRO_SECONDS := EXPLODE_AT + 1.85
const OUTRO_COAST := 24.0
const ITEM_LOOKAHEAD := 210.0
const SUPPLY_GAP := Vector2(157.0, 175.0)
const BOOST_LANE := 1.70
const SCORCH_SPACING := 0.90
const SCORCH_TRAIL := 48.0
const EXPLOSION_SECONDS := 2.0
const FLANK_INSTRUCTION := "Vise un flanc avec un turbo"

var walk_distance := 0.0
var sweeping := false
var sweep_warning := 0.0
var beam_lane := 0.0
var beam_z := BEAM_AHEAD
var charge_progress := 0.0
var charge_z := CHARGE_AHEAD
var stomp_lane := 0.0
var stomp_started_at := INF
var stomp_impact_z := INF
var scorches: Array[Dictionary] = []
var explosions: Array[Dictionary] = []
var collapse_progress := 0.0
var outro_glow := 0.0
var exploded := false

var _attack_rng := RandomNumberGenerator.new()
var _road_rng := RandomNumberGenerator.new()
var _stomp_rng := RandomNumberGenerator.new()
var _absolute_z := 0.0
var _previous_road_z := 0.0
var _outro_start_z := 0.0
var _outro_stop_z := 0.0
var _boost_hits: Dictionary[int, bool] = {}
var _next_sweep_at := INF
var _sweep_started_at := 0.0
var _sweep_duration := 0.0
var _sweep_from := 0.0
var _sweep_to := 0.0
var _sweep_hit: Dictionary[int, bool] = {}
var _previous_scorch: Dictionary = {}
var _mark_id := 0
var _charge_at := INF
var _queued_charges := 0
var _next_stomp_at := INF
var _stomp_pending := false
var _next_supply_z := 0.0
var _supply_index := 0
var _second_shield := false


func _init() -> void:
	id = "mechanical_spider"
	title = "L’Araignée mécanique"
	speaker = "Nain mécanicien"
	dialogue = "C’est toi qui as fait rouler cette soucoupe n’importe où ?\n\nMalotru ! Tu as renversé mon thé !\n\nIl est temps que quelqu’un te donne une bonne leçon !"
	biome = BIOME
	instruction = FLANK_INSTRUCTION
	max_health = 10
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS


func begin(run) -> void:
	super.begin(run)
	_attack_rng.seed = run.course_seed ^ 0x1e875a67
	_road_rng.seed = run.course_seed ^ 0x65b74da1
	_stomp_rng.seed = run.course_seed ^ 0x31a9f26c
	_second_shield = _road_rng.randf() < 0.5
	var approach_speed := minf(run.speed, run.BOSS_APPROACH_SPEED)
	var slowdown_seconds := entrance_seconds * 0.16
	var approach_metres := (ENTRANCE_MOVE_AT * approach_speed
		+ slowdown_seconds * (minf(run.speed, 100.0) - approach_speed) * 0.5) / 3.6
	z = FOLLOW_DISTANCE + maxf(13.0, approach_metres + 2.5)
	_absolute_z = run.road_z + z
	_previous_road_z = run.road_z
	_next_supply_z = run.road_z + _road_rng.randf_range(104.0, 117.0)


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var waking := smoothstep(ENTRANCE_MOVE_AT, ENTRANCE_MOVE_AT + 0.48, elapsed)
	_move_to(_absolute_z + (run.road_z - _previous_road_z) * waking)
	_previous_road_z = run.road_z
	z = _absolute_z - run.road_z
	fill_road(run)


func begin_combat(run) -> void:
	_next_sweep_at = run.time + 2.2
	_next_stomp_at = run.time + _stomp_rng.randf_range(STOMP_INTERVAL.x, STOMP_INTERVAL.y)


func rebase(delta: float) -> void:
	super.rebase(delta)
	beam_z += delta
	charge_z += delta


func fill_road(run) -> void:
	if _stomp_pending:
		_place_stomp_hole(run)
	var horizon: float = run.road_z + ITEM_LOOKAHEAD
	while _next_supply_z < horizon:
		var relative_z: float = _next_supply_z - run.road_z
		var boost_lane := BOOST_LANE if _road_rng.randf() < 0.5 else -BOOST_LANE
		run._add_object(boost_lane, relative_z, "boost")
		run._add_object(float(_road_rng.randi_range(-1, 1)), relative_z + 39.0, "ramp")
		run._add_object(float(_road_rng.randi_range(-1, 1)), relative_z + 71.0, run.OIL_SPILL)
		run._add_object(float(_road_rng.randi_range(-1, 1)), relative_z + 113.0, "ramp")
		if _supply_index == 0:
			run._add_object(-signf(boost_lane), relative_z - 27.0, "shield")
		elif _second_shield and _supply_index == 2:
			run._add_object(-signf(boost_lane), relative_z + 92.0, "shield")
		_supply_index += 1
		_next_supply_z += _road_rng.randf_range(SUPPLY_GAP.x, SUPPLY_GAP.y)


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	var players: Array = run.contact_drivers()
	_advance_movement(run, players, dt)
	while not scorches.is_empty() and scorches.front().absolute_z < run.road_z - SCORCH_TRAIL:
		scorches.pop_front()
	while not explosions.is_empty() and explosions.front().time + EXPLOSION_SECONDS < run.time:
		explosions.pop_front()
	_advance_attack(run)
	if active and run.health > 0.0:
		_advance_stomp(run)
	for player in players:
		if not active or player.health <= 0.0 or not _touches_flank(player):
			continue
		_boost_hits[player.player_index] = true
		_damage_body(run, player)


func attack_spell_targets(_run, _kind: String) -> Array[Dictionary]:
	return [_spell_target(0, lane, z, CHARGE_HEIGHT, Vector2(BOSS_WIDTH * 0.5, 3.8))]


func receive_attack_spell(run, player, _kind: String, _target_id: int) -> bool:
	if not active or invulnerability > 0.0 or _last_flank_protected():
		return false
	_damage_body(run, player)
	return true


func _damage_body(run, player) -> void:
	_take_hit(player, 0.0)
	player._event("spider_boss_hit")
	if health in [7, 4, 1]:
		_queued_charges += 1
		if not sweeping and not is_finite(_charge_at):
			_begin_charge(run)


func _advance_movement(run, players: Array, dt: float) -> void:
	var coop: bool = run.teammate() != null
	var pursuit_target := -INF
	var flank_target := -INF
	for player in players:
		if player.boost <= 0.0:
			_boost_hits.erase(player.player_index)
		elif player.health > 0.0 and not _boost_hits.has(player.player_index):
			var player_target := CONTACT_DISTANCE
			if coop:
				player_target -= player.boss_relative_z(0.0)
				if _lines_up_with_flank(player):
					flank_target = maxf(flank_target, player_target)
			pursuit_target = maxf(pursuit_target, player_target)
	if is_finite(pursuit_target):
		var pursuit_speed := maxf(0.0, run.speed - maxf(run.target_speed, 45.0)) / 3.6
		if coop:
			# Atteindre d’abord le bus le plus avancé qui peut toucher un flanc.
			var target := flank_target if is_finite(flank_target) else pursuit_target
			z = move_toward(z, target, maxf(COOP_PURSUIT_SPEED, pursuit_speed) * dt)
		else:
			z = maxf(CONTACT_DISTANCE, z - pursuit_speed * dt)
	else:
		z = move_toward(z, FOLLOW_DISTANCE, 17.5 * dt)
	_move_to(run.road_z + z)


func _move_to(absolute_z: float) -> void:
	var slope := Road.road_slope(absolute_z)
	walk_distance += absf(absolute_z - _absolute_z) * sqrt(1.0 + slope * slope)
	_absolute_z = absolute_z


func _advance_stomp(run) -> void:
	if run.time >= _next_stomp_at:
		var side := -1.0 if _stomp_rng.randf() < 0.5 else 1.0
		if run.teammate() != null:
			var target = _next_attack_target(run)
			if not is_zero_approx(target.lane_x):
				side = signf(target.lane_x)
		stomp_lane = side * (run.road_half_width + run.drivable_half_width) * 0.5 / Road.LANE_WIDTH
		stomp_started_at = run.time
		stomp_impact_z = INF
		_next_stomp_at = run.time + _stomp_rng.randf_range(STOMP_INTERVAL.x, STOMP_INTERVAL.y)
	if not is_finite(stomp_impact_z) and run.time >= stomp_started_at + STOMP_WINDUP:
		stomp_impact_z = _absolute_z - STOMP_BEHIND
		_stomp_pending = true


func _place_stomp_hole(run) -> void:
	_stomp_pending = false
	var relative_z: float = stomp_impact_z - run.road_z
	run._event("spider_stomp")
	# En cas d’arrêt, plusieurs coups au même endroit ne superposent pas de trous.
	for object in run.objects:
		if object.type == "pothole" and object.lane == stomp_lane and absf(object.z - relative_z) < 2.0:
			return
	run._add_object(stomp_lane, relative_z, "pothole", {"shoulder": true})


func _touches_flank(run) -> bool:
	var contact_center: float = -run.boss_relative_z(0.0)
	if run.boost <= 0.0 or _boost_hits.has(run.player_index) \
			or z < contact_center - CONTACT_DISTANCE or z > contact_center + CONTACT_DISTANCE:
		return false
	# Le dernier flanc reste protégé jusqu’à la troisième décharge.
	if _last_flank_protected():
		return false
	return _lines_up_with_flank(run)


func _last_flank_protected() -> bool:
	return health == 1 and (_queued_charges > 0 or is_finite(_charge_at))


func _lines_up_with_flank(run) -> bool:
	var lateral_distance := absf(run.lane_x - lane)
	return lateral_distance >= FLANK_INNER_LANE and lateral_distance <= FLANK_OUTER_LANE \
		and run.jump_height <= CHARGE_HEIGHT


func _advance_attack(run) -> void:
	if is_finite(_charge_at):
		attack_warning = maxf(0.0, _charge_at - run.time)
		charge_progress = 1.0 - attack_warning / CHARGE_SECONDS
		if attack_warning == 0.0:
			_fire_charge(run)
		return
	if sweeping:
		_advance_sweep(run)
		if sweeping or run.health <= 0.0:
			return
	if _queued_charges > 0:
		_begin_charge(run)
	elif sweep_warning > 0.0:
		if run.time >= _next_sweep_at:
			_begin_sweep(run)
			_advance_sweep(run)
		else:
			sweep_warning = _next_sweep_at - run.time
	elif run.time >= _next_sweep_at - SWEEP_WARNING_SECONDS:
		_begin_sweep_warning(run)


func _begin_sweep_warning(run) -> void:
	_sweep_duration = _attack_rng.randf_range(SWEEP_SECONDS.x, SWEEP_SECONDS.y)
	var span := _attack_rng.randf_range(1.4, 2.95)
	if run.teammate() == null:
		_sweep_from = _attack_rng.randf_range(-SWEEP_EDGE, SWEEP_EDGE - span)
	else:
		var target = _next_attack_target(run)
		var edge := maxf(SWEEP_EDGE, absf(target.lane_x))
		_sweep_from = clampf(target.lane_x - span * 0.5, -edge, edge - span)
		beam_z = BEAM_AHEAD - target.boss_relative_z(0.0)
	_sweep_to = _sweep_from + span
	if _attack_rng.randf() < 0.5:
		var first := _sweep_from
		_sweep_from = _sweep_to
		_sweep_to = first
	beam_lane = _sweep_from
	sweep_warning = SWEEP_WARNING_SECONDS
	_next_sweep_at = run.time + sweep_warning
	instruction = "Écarte-toi du laser"


func _begin_sweep(run) -> void:
	sweep_warning = 0.0
	_sweep_started_at = run.time
	_sweep_hit.clear()
	_previous_scorch = {}
	sweeping = true
	instruction = "Évite le balayage laser"
	run._event("spider_sweep_started")


func _advance_sweep(run) -> void:
	var progress := clampf((run.time - _sweep_started_at) / _sweep_duration, 0.0, 1.0)
	beam_lane = lerpf(_sweep_from, _sweep_to, progress)
	_burn_road(run)
	for player in run.contact_drivers():
		if not _sweep_hit.has(player.player_index) and player.jump_height <= BEAM_HEIGHT + BEAM_RADIUS \
				and _touches_zone(player, beam_lane, player.boss_relative_z(beam_z), BEAM_RADIUS, BEAM_HALF_DEPTH):
			_sweep_hit[player.player_index] = true
			player._hit_boss_projectile(0.25, "spider_laser_hit")
	if progress == 1.0:
		sweeping = false
		_next_sweep_at = _sweep_started_at + _sweep_duration + SWEEP_REST
		instruction = FLANK_INSTRUCTION


func _burn_road(run) -> void:
	var absolute_z: float = run.road_z + beam_z
	if not _previous_scorch.is_empty():
		var dx: float = (beam_lane - _previous_scorch.lane) * Road.LANE_WIDTH
		var dz: float = absolute_z - _previous_scorch.absolute_z
		if dx * dx + dz * dz < SCORCH_SPACING * SCORCH_SPACING:
			return
	var mark := _road_mark(beam_lane, absolute_z, run.time, "sweep")
	mark.previous_lane = _previous_scorch.get("lane", beam_lane)
	mark.previous_absolute_z = _previous_scorch.get("absolute_z", absolute_z)
	_previous_scorch = mark
	scorches.append(mark)


func _begin_charge(run) -> void:
	_queued_charges -= 1
	sweep_warning = 0.0
	if run.teammate() == null:
		var right_chance := clampf(0.5 + run.lane_x * 0.35, 0.12, 0.88)
		target_lane = 0.5 if _attack_rng.randf() < right_chance else -0.5
	else:
		var target = _next_attack_target(run)
		target_lane = target.lane_x
		charge_z = CHARGE_AHEAD - target.boss_relative_z(0.0)
	attack_target_lanes.assign([target_lane - 0.5, target_lane + 0.5])
	charge_progress = 0.0
	attack_warning = CHARGE_SECONDS
	_charge_at = run.time + CHARGE_SECONDS
	instruction = "Sors de la zone éclairée"
	run._event("spider_charge_started")


func _fire_charge(run) -> void:
	_charge_at = INF
	charge_progress = 0.0
	attack_target_lanes.clear()
	_next_sweep_at = run.time + SWEEP_REST
	instruction = FLANK_INSTRUCTION
	_add_explosion(target_lane, run.road_z + charge_z, run.time, "charge")
	run._event("spider_charge_fired")
	for player in run.contact_drivers():
		if player.jump_height <= CHARGE_HEIGHT \
				and _touches_zone(player, target_lane, player.boss_relative_z(charge_z), Road.LANE_WIDTH, CHARGE_DEPTH * 0.5):
			player._hit_boss_projectile(0.5, "spider_blast_hit")


func _touches_zone(run, aim_lane: float, relative_z: float, half_width: float, half_depth: float) -> bool:
	var absolute_z: float = run.road_z + relative_z
	var angle := atan(Road.road_slope(absolute_z))
	var dx: float = Road.road_x(absolute_z) - Road.road_x(run.road_z) + (aim_lane - run.lane_x) * Road.LANE_WIDTH
	var c := cos(angle)
	var s := sin(angle)
	return run._touches(dx * c - relative_z * s, dx * s + relative_z * c,
		run.world_heading - angle, half_width, half_depth)


func stop_attacks() -> void:
	super.stop_attacks()
	_next_stomp_at = INF
	_stomp_pending = false
	stomp_started_at = INF
	stomp_impact_z = INF
	sweeping = false
	sweep_warning = 0.0
	_next_sweep_at = INF
	charge_progress = 0.0
	_charge_at = INF
	_queued_charges = 0


func begin_outro(run) -> void:
	_outro_start_z = _absolute_z
	_outro_stop_z = _outro_start_z + OUTRO_COAST
	scenery_end_z = _outro_stop_z + 45.0
	outro_focus = Vector3(Road.road_x(_outro_stop_z) + lane * Road.LANE_WIDTH, 3.3, _outro_stop_z)
	run._event("spider_boss_collapse")


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	collapse_progress = smoothstep(0.32, COLLAPSE_SECONDS, elapsed)
	var braking := clampf(elapsed / COLLAPSE_SECONDS, 0.0, 1.0)
	_move_to(lerpf(_outro_start_z, _outro_stop_z, 1.0 - pow(1.0 - braking, 2.0)))
	z = _absolute_z - run.road_z
	outro_glow = smoothstep(COLLAPSE_SECONDS, EXPLODE_AT, elapsed)
	if not exploded and elapsed >= EXPLODE_AT:
		exploded = true
		_add_explosion(lane, _outro_stop_z, run.time, "outro")
		run._event("spider_boss_explosion")


func _add_explosion(aim_lane: float, absolute_z: float, time: float, kind: String) -> void:
	var blast := _road_mark(aim_lane, absolute_z, time, kind)
	explosions.append(blast)
	scorches.append(blast)


func _road_mark(aim_lane: float, absolute_z: float, time: float, kind: String) -> Dictionary:
	_mark_id += 1
	return {"id": _mark_id, "lane": aim_lane, "absolute_z": absolute_z, "time": time, "kind": kind}
