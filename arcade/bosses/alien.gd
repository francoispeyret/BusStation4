extends "res://arcade/bosses/encounter.gd"

enum CombatPhase { CLOSE, RETREATING, ATTACKING, RETURNING }

const Road := preload("res://arcade/road.gd")
const BIOME := "mesa"
const DIAMETER := 5.0 * Road.LANE_WIDTH
const HALF_DEPTH := 7.85
const HULL_UNDERSIDE := 0.80
const FLIGHT_HEIGHT := 7.0
const COACH_ROOF := 2.9
const FLIGHT_DISTANCE := 8.9
const ENTRANCE_SECONDS := 6.0
const RETREAT_SECONDS := 1.6
const RETURN_SECONDS := 1.9
const ATTACK_DISTANCE := 80.0
const ATTACK_HEIGHT := 10.0
const BEAM_TELEPORT_AT := 1.05
const BEAM_SECONDS := 1.65
const SECOND_WAVE_INTERVAL := 1.0
const SECOND_WAVE_RETREAT_SECONDS := 0.25
const SECOND_WAVE_WARNING_SECONDS := 0.45
const MAX_VEHICLES_PER_WAVE := 3
const CLOSE_DISTANCE := 138.0
const CLOSE_LANE_RATE := 2.0
const ITEM_LOOKAHEAD := 210.0
const RAMP_GAP := Vector2(43.0, 61.0)
const SPRING_GAP := Vector2(65.0, 101.0)
const SPRING_RAMP_CLEARANCE := 20.0
const ROAD_LANES := [-1.0, 0.0, 1.0]
const PHASE_INSTRUCTIONS := {
	CombatPhase.CLOSE: "Ressort, puis tremplin",
	CombatPhase.RETREATING: "L’Alien s’éloigne",
	CombatPhase.ATTACKING: "Évite les véhicules",
	CombatPhase.RETURNING: "Prépare ton saut",
}
const ESCAPE_AT := 4.0
const ESCAPE_SECONDS := 1.0
const ESCAPE_END := ESCAPE_AT + ESCAPE_SECONDS
const TRAIL_SECONDS := 4.0
const OUTRO_SECONDS := ESCAPE_END + TRAIL_SECONDS
const LIFT_DISTANCE := 68.0
const LIFT_HEIGHT := 24.0
const ESCAPE_DISTANCE := 2320.0
const ESCAPE_HEIGHT := 1110.0

var height := 29.0
var roll := 0.0
var yaw := 0.0
var pitch := 0.0
var beams: Array[Dictionary] = []
var combat_phase := CombatPhase.CLOSE
var outro_position := Vector3.ZERO
var escape_start := Vector3.ZERO

var _attack_rng := RandomNumberGenerator.new()
var _wave_rng := RandomNumberGenerator.new()
var _second_wave_pending := false
var _second_wave_spawn_at := INF
var _ramp_rng := RandomNumberGenerator.new()
var _spring_rng := RandomNumberGenerator.new()
var _next_ramp_z := 0.0
var _next_spring_z := 0.0
var _ramp_lane_index := 0
var _phase_started_at := 0.0
var _close_until_z := 0.0
var _retreat_from := Vector3.ZERO
var _attack_z := 0.0
var _return_from_z := 0.0
var _hit_this_jump: Dictionary[int, bool] = {}
var _outro_start := Vector3.ZERO
var _escape_span := Vector3.ZERO
var _escaping := false


func _init() -> void:
	id = "alien"
	title = "Boss Alien"
	speaker = "Alien"
	dialogue = "C'est toi qui a lancé un chasse-neige dans l'espace ? Pff, Ton mode de transport est dépassé !\nTu vas voir de quoi mon vaisseau spatial est capable !"
	biome = BIOME
	instruction = PHASE_INSTRUCTIONS[CombatPhase.CLOSE]
	max_health = 10
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS
	z = 30.0


func begin(run) -> void:
	super.begin(run)
	_attack_rng.seed = run.course_seed ^ 0x29ba738f
	_wave_rng.seed = run.course_seed ^ 0x5e2c986b
	_ramp_rng.seed = run.course_seed ^ 0x4b31c9a7
	_spring_rng.seed = run.course_seed ^ 0x1fd730cb
	# Les premiers objets restent devant le bus à la fin de la descente.
	_next_ramp_z = run.road_z + _ramp_rng.randf_range(108.0, 124.0)
	_next_spring_z = run.road_z + _spring_rng.randf_range(89.0, 109.0)
	_ramp_lane_index = _ramp_rng.randi_range(0, ROAD_LANES.size() - 1)


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var descent := smoothstep(0.0, 1.0, entrance_progress)
	height = lerpf(29.0, FLIGHT_HEIGHT, descent)
	z = lerpf(30.0, FLIGHT_DISTANCE, descent)
	fill_road(run)


func begin_combat(run) -> void:
	_begin_close_pass(run)


func attack_spell_targets(_run, kind: String) -> Array[Dictionary]:
	if kind == AttackSpell.SAW and combat_phase != CombatPhase.CLOSE:
		return []
	var hull := _spell_target(0, lane, z, height - HULL_UNDERSIDE, Vector2(DIAMETER * 0.5, HALF_DEPTH))
	hull.min_saw_height = height - HULL_UNDERSIDE - AttackSpell.SAW_RADIUS
	return [hull]


func receive_attack_spell(run, player, kind: String, target_id: int) -> bool:
	if not super.receive_attack_spell(run, player, kind, target_id):
		return false
	player.scoring.record("alien_boss_hit")
	return true


func advance(run, dt: float) -> void:
	_advance_combat_phase(run, dt)
	for player in run.contact_drivers():
		if player.jump_height == 0.0:
			_hit_this_jump.erase(player.player_index)
		if active and combat_phase == CombatPhase.CLOSE and not _hit_this_jump.has(player.player_index) \
				and player.jump_scale > 1.0 and _touches_coach(player):
			_hit_this_jump[player.player_index] = true
			_take_hit(player, 0.0)
			player.scoring.record("alien_boss_hit")


func _advance_combat_phase(run, dt: float) -> void:
	var age: float = run.time - _phase_started_at
	var coach_lane := clampf(run.lane_x, ROAD_LANES.front(), ROAD_LANES.back())
	match combat_phase:
		CombatPhase.CLOSE:
			lane = move_toward(lane, coach_lane, CLOSE_LANE_RATE * dt)
			z = _close_flight_z(run) + 0.56 * sin(age * 0.74)
			height = FLIGHT_HEIGHT + 0.17 * sin(age * 1.36)
			if run.road_z >= _close_until_z:
				_second_wave_pending = _wave_rng.randi_range(1, 3) == 1
				_begin_retreat(run.time)
		CombatPhase.RETREATING:
			var duration := minf(RETREAT_SECONDS, _second_wave_spawn_at - SECOND_WAVE_WARNING_SECONDS - _phase_started_at)
			var progress := 1.0 if age >= duration else smoothstep(0.0, duration, age)
			lane = lerpf(_retreat_from.x, 0.0, progress)
			z = lerpf(_retreat_from.y, ATTACK_DISTANCE, progress)
			height = lerpf(_retreat_from.z, ATTACK_HEIGHT, progress)
			if age >= duration:
				_attack_z = run.road_z + z
				_set_combat_phase(CombatPhase.ATTACKING, run.time)
				_open_beams(run)
		CombatPhase.ATTACKING:
			_advance_attack(run)
		CombatPhase.RETURNING:
			var progress := smoothstep(0.0, RETURN_SECONDS, age)
			lane = move_toward(lane, coach_lane, CLOSE_LANE_RATE * dt * progress)
			z = lerpf(_return_from_z, _close_flight_z(run), progress)
			height = lerpf(ATTACK_HEIGHT, FLIGHT_HEIGHT, progress)
			if age >= RETURN_SECONDS:
				_begin_close_pass(run)


func _set_combat_phase(next_phase: CombatPhase, now: float) -> void:
	combat_phase = next_phase
	_phase_started_at = now
	instruction = PHASE_INSTRUCTIONS[next_phase]


func _begin_close_pass(run) -> void:
	_set_combat_phase(CombatPhase.CLOSE, run.time)
	z = _close_flight_z(run)
	_close_until_z = run.road_z + CLOSE_DISTANCE


func _close_flight_z(run) -> float:
	var rear_z: float = run.road_z
	for player in run.contact_drivers():
		rear_z = minf(rear_z, player.road_z)
	return FLIGHT_DISTANCE + (rear_z - run.road_z)


func _begin_retreat(now: float) -> void:
	_retreat_from = Vector3(lane, z, height)
	_set_combat_phase(CombatPhase.RETREATING, now)


func fill_road(run) -> void:
	var horizon: float = run.road_z + ITEM_LOOKAHEAD
	while _next_ramp_z < horizon + SPRING_RAMP_CLEARANCE:
		run.spawns.add_object(ROAD_LANES[_ramp_lane_index], _next_ramp_z - run.road_z, "ramp")
		_next_ramp_z += _ramp_rng.randf_range(RAMP_GAP.x, RAMP_GAP.y)
		_ramp_lane_index = (_ramp_lane_index + _ramp_rng.randi_range(1, ROAD_LANES.size() - 1)) % ROAD_LANES.size()
	while _next_spring_z < horizon:
		# Les tremplins sont déjà placés jusque de l’autre côté de la zone de dégagement.
		for object in run.objects:
			if object.type != "ramp":
				continue
			var ramp_z: float = run.road_z + object.z
			if absf(_next_spring_z - ramp_z) < SPRING_RAMP_CLEARANCE:
				_next_spring_z = ramp_z + SPRING_RAMP_CLEARANCE
		if _next_spring_z >= horizon:
			break
		var spring_lane: float = ROAD_LANES[_spring_rng.randi_range(0, ROAD_LANES.size() - 1)]
		run.spawns.add_object(spring_lane, _next_spring_z - run.road_z, "spring")
		_next_spring_z += _spring_rng.randf_range(SPRING_GAP.x, SPRING_GAP.y)


func _touches_coach(run) -> bool:
	if run.jump_height <= 0.0 or run.jump_height + COACH_ROOF < height - HULL_UNDERSIDE \
			or run.jump_height > height + HULL_UNDERSIDE:
		return false
	var relative_z: float = run.boss_relative_z(z)
	var saucer_z: float = run.road_z + relative_z
	var angle := atan(Road.road_slope(saucer_z))
	var offset: float = Road.road_x(run.road_z) - Road.road_x(saucer_z) + (run.lane_x - lane) * Road.LANE_WIDTH
	var x := offset * cos(angle) + relative_z * sin(angle)
	var depth := offset * sin(angle) - relative_z * cos(angle)
	return pow(x / (DIAMETER * 0.5 + run.BUS_HALF_WIDTH), 2.0) \
		+ pow(depth / (HALF_DEPTH + run.BUS_HALF_LENGTH), 2.0) <= 1.0


func _advance_attack(run) -> void:
	z = _attack_z - run.road_z
	var now: float = run.time
	var teleport_at := _beam_teleport_at()
	if _second_wave_pending and now >= teleport_at and is_inf(_second_wave_spawn_at):
		# Le délai part du sous-pas où les véhicules apparaissent réellement.
		_second_wave_spawn_at = now + SECOND_WAVE_INTERVAL
	var end_at := teleport_at + (BEAM_SECONDS - BEAM_TELEPORT_AT)
	if _second_wave_pending:
		end_at = minf(end_at, _second_wave_spawn_at - SECOND_WAVE_WARNING_SECONDS - SECOND_WAVE_RETREAT_SECONDS)
	_advance_beams(run, teleport_at, end_at)
	if now < end_at:
		return
	var next_wave_at := _second_wave_spawn_at if _second_wave_pending else INF
	stop_attacks()
	if is_finite(next_wave_at):
		_second_wave_spawn_at = next_wave_at
		_begin_retreat(now)
	else:
		_return_from_z = z
		_set_combat_phase(CombatPhase.RETURNING, now)


func _beam_teleport_at() -> float:
	if not _second_wave_pending and is_finite(_second_wave_spawn_at):
		return _second_wave_spawn_at
	return _phase_started_at + BEAM_TELEPORT_AT


func _advance_beams(run, teleport_at: float, end_at: float) -> void:
	var age: float = run.time - _phase_started_at
	var since_teleport: float = run.time - teleport_at
	attack_warning = maxf(0.0, -since_teleport)
	var strength := smoothstep(0.0, 0.30, age) * (1.0 - smoothstep(0.08, end_at - teleport_at, since_teleport))
	for beam in beams:
		beam.z = beam.absolute_z - run.road_z
		beam.strength = strength
		if since_teleport >= 0.0 and not beam.teleported:
			beam.teleported = true
			var vehicle: Dictionary = run._traffic.add_vehicle(beam.vehicle, -1, beam.lane, beam.z)
			vehicle.swerve_at = -1.0


func _open_beams(run) -> void:
	var target = _next_attack_target(run)
	var lane_limit: float = run.road_half_width / Road.LANE_WIDTH - 0.12
	target_lane = clampf(target.lane_x, -lane_limit, lane_limit)
	var side := -signf(target_lane) if absf(target_lane) > 0.42 else (-1.0 if _attack_rng.randf() < 0.5 else 1.0)
	var count := 1 if health > 5 else _attack_rng.randi_range(2, MAX_VEHICLES_PER_WAVE)
	for index in count:
		var aim := target_lane + index * 0.90 * side
		var distance := z + index * 2.6
		var kind := "bus" if index == 0 and _attack_rng.randf() < 0.18 else "car"
		beams.append({"lane": aim, "z": distance, "absolute_z": run.road_z + distance,
			"strength": 0.0, "teleported": false, "vehicle": kind})
		attack_target_lanes.append(aim)
	attack_warning = maxf(0.0, _beam_teleport_at() - run.time)
	run.scoring.record("alien_boss_beam")


func stop_attacks() -> void:
	super.stop_attacks()
	beams.clear()
	_second_wave_pending = false
	_second_wave_spawn_at = INF


func begin_outro(run) -> void:
	var absolute_z: float = run.road_z + z
	var slope := Road.road_slope(absolute_z)
	_outro_start = Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, height, absolute_z)
	escape_start = _outro_start + Vector3(slope * LIFT_DISTANCE - 5.2, LIFT_HEIGHT, LIFT_DISTANCE)
	_escape_span = Vector3((slope - 0.28) * ESCAPE_DISTANCE, ESCAPE_HEIGHT, ESCAPE_DISTANCE)
	outro_position = _outro_start
	outro_focus = _outro_start + Vector3(-1.0, 4.0, 8.0)


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	var lift := clampf(elapsed / ESCAPE_AT, 0.0, 1.0)
	var ascent := _outro_start.lerp(escape_start, lift * lift)
	var warp := clampf((elapsed - ESCAPE_AT) / ESCAPE_SECONDS, 0.0, 1.0)
	# Une impulsion au départ, puis une accélération qui emporte la soucoupe au loin.
	var travel := warp * (0.065 + 0.935 * warp * warp * warp)
	outro_position = ascent + _escape_span * travel
	outro_focus = ascent + Vector3(-1.0, 4.0, 8.0)
	lane = (outro_position.x - Road.road_x(outro_position.z)) / Road.LANE_WIDTH
	height = outro_position.y
	z = outro_position.z - run.road_z
	roll = -0.14 * smoothstep(0.0, 0.72, lift) + 0.12 * warp
	yaw = 0.09 * lift + 0.16 * warp
	pitch = 0.16 * lift + 0.31 * smoothstep(0.0, 0.34, warp)
	if not _escaping and elapsed >= ESCAPE_AT:
		_escaping = true
		run.scoring.record("alien_boss_escape")
