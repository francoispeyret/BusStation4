extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const BIOME := "mesa"
const DIAMETER := 5.0 * Road.LANE_WIDTH
const HALF_DEPTH := 7.85
const HULL_UNDERSIDE := 0.80
const FLIGHT_HEIGHT := 7.0
const COACH_ROOF := 2.9
const FLIGHT_DISTANCE := 8.9
const ENTRANCE_SECONDS := 6.0
const ATTACK_INTERVAL := 6.0
const BEAM_TELEPORT_AT := 1.05
const BEAM_SECONDS := 1.65
const TOUCHDOWN_AT := 1.6
const OUTRO_SECONDS := 5.2
const MARK_LANES := [0.0, 1.0, 0.0, -1.0]
# Espacements moyens en course tardive, zones de dégagement des arrêts comprises.
const SPRING_SPACING := 810.0
const RAMP_SPACING := 185.0
const ITEM_FREQUENCY := 3.0

var height := 29.0
var roll := 0.0
var yaw := 0.0
var pitch := 0.0
var beams: Array[Dictionary] = []

var _attack_rng := RandomNumberGenerator.new()
var _next_attack := 0.0
var _attack_started_at := 0.0
var _first_spring_z := 0.0
var _next_spring_z := 0.0
var _next_ramp_z := 0.0
var _spring_set := 0
var _ramp_set := 0
var _combat_started_at := 0.0
var _hit_this_jump := false
var _outro_elapsed := 0.0
var _outro_start := Vector3.ZERO


func _init() -> void:
	id = "alien"
	title = "Boss Alien"
	speaker = "Alien"
	dialogue = "C'est toi qui a lancé un chasse-neige dans l'espace ? Pff, Ton mode de transport est dépassé !\nTu vas voir de quoi mon vaisseau spatial est capable !"
	biome = BIOME
	instruction = "Ressort, puis tremplin"
	max_health = 5
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS
	z = 30.0


func begin(run) -> void:
	super.begin(run)
	_attack_rng.seed = run.course_seed ^ 0x29ba738f


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var descent := smoothstep(0.0, 1.0, entrance_progress)
	height = lerpf(29.0, FLIGHT_HEIGHT, descent)
	z = lerpf(30.0, FLIGHT_DISTANCE, descent)


func begin_combat(run) -> void:
	_combat_started_at = run.time
	_next_attack = run.time + 5.7
	_first_spring_z = run.road_z + 32.0
	_next_spring_z = _first_spring_z
	_next_ramp_z = run.road_z + 49.0


func advance(run, _dt: float) -> void:
	var elapsed: float = run.time - _combat_started_at
	z = FLIGHT_DISTANCE + 0.56 * sin(elapsed * 0.74)
	height = FLIGHT_HEIGHT + 0.17 * sin(elapsed * 1.36)
	if run.jump_height == 0.0:
		_hit_this_jump = false
	if not _hit_this_jump and run.jump_scale == run.SPRING_JUMP_SCALE and _touches_coach(run):
		_hit_this_jump = true
		_take_hit(run, 0.0)
		run._event("alien_boss_hit")
	if active and run.health > 0.0:
		_advance_beams(run)


func _touches_coach(run) -> bool:
	if run.jump_height <= 0.0 or run.jump_height + COACH_ROOF < height - HULL_UNDERSIDE:
		return false
	var saucer_z: float = run.road_z + z
	var angle := atan(Road.road_slope(saucer_z))
	var offset: float = Road.road_x(run.road_z) - Road.road_x(saucer_z) + (run.lane_x - lane) * Road.LANE_WIDTH
	var x := offset * cos(angle) + z * sin(angle)
	var depth := offset * sin(angle) - z * cos(angle)
	return pow(x / (DIAMETER * 0.5 + run.BUS_HALF_WIDTH), 2.0) \
		+ pow(depth / (HALF_DEPTH + run.BUS_HALF_LENGTH), 2.0) <= 1.0


func fill_road(run) -> void:
	if run.phase != "driving":
		return
	var spring_interval := SPRING_SPACING / ITEM_FREQUENCY
	while _next_spring_z - run.road_z < 210.0:
		var spring_lane: float = MARK_LANES[_spring_set % MARK_LANES.size()]
		run._add_object(spring_lane, _next_spring_z - run.road_z, "spring")
		_next_spring_z += spring_interval
		_spring_set += 1
	while _next_ramp_z - run.road_z < 210.0:
		var spring_set := floori((_next_ramp_z - _first_spring_z) / spring_interval)
		var ramp_lane: float = MARK_LANES[spring_set % MARK_LANES.size()]
		run._add_object(ramp_lane, _next_ramp_z - run.road_z, "ramp")
		var spread := 20.0 * sin(_ramp_set * 2.4)
		_next_ramp_z += (RAMP_SPACING + spread) / ITEM_FREQUENCY
		_ramp_set += 1


func _advance_beams(run) -> void:
	if beams.is_empty():
		if run.time >= _next_attack:
			_open_beams(run)
		return
	var age: float = run.time - _attack_started_at
	if age >= BEAM_SECONDS:
		beams.clear()
		attack_warning = 0.0
		attack_target_lanes.clear()
		return
	attack_warning = maxf(0.0, BEAM_TELEPORT_AT - age)
	var strength := smoothstep(0.0, 0.30, age) * (1.0 - smoothstep(BEAM_TELEPORT_AT + 0.08, BEAM_SECONDS, age))
	for beam in beams:
		beam.z = beam.absolute_z - run.road_z
		beam.strength = strength
		if age >= BEAM_TELEPORT_AT and not beam.teleported:
			beam.teleported = true
			var vehicle: Dictionary = run._traffic.add_vehicle(beam.vehicle, -1, beam.lane, beam.z)
			vehicle.swerve_at = -1.0


func _open_beams(run) -> void:
	target_lane = clampf(run.lane_x, -1.38, 1.38)
	var side := -signf(target_lane) if absf(target_lane) > 0.42 else (-1.0 if _attack_rng.randf() < 0.5 else 1.0)
	var count := _attack_rng.randi_range(1, 3)
	var ahead := 19.0 + float(run.speed) / 3.6 * BEAM_TELEPORT_AT
	for index in count:
		var aim := target_lane + index * 0.90 * side
		var distance := ahead + index * 2.6
		var kind := "bus" if index == 0 and _attack_rng.randf() < 0.18 else "car"
		beams.append({"lane": aim, "z": distance, "absolute_z": run.road_z + distance,
			"strength": 0.0, "teleported": false, "vehicle": kind})
		attack_target_lanes.append(aim)
	_attack_started_at = run.time
	_next_attack = run.time + ATTACK_INTERVAL
	attack_warning = BEAM_TELEPORT_AT
	run._event("alien_boss_beam")


func stop_attacks() -> void:
	super.stop_attacks()
	beams.clear()


func begin_outro(run) -> void:
	_outro_start = Vector3(lane, height, run.road_z + z)
	outro_focus = Vector3(Road.road_x(_outro_start.z) - 4.6, 5.6, _outro_start.z)


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	if elapsed < TOUCHDOWN_AT:
		var turn := smoothstep(0.0, TOUCHDOWN_AT, elapsed)
		roll = -PI * 0.5 * turn
		lane = _outro_start.x - 0.58 * turn
		height = maxf(lerpf(_outro_start.y, DIAMETER * 0.5, turn) + 5.8 * sin(PI * turn),
			0.1 + DIAMETER * 0.5 * sin(-roll))
		z = _outro_start.z - run.road_z + 5.0 * turn
	else:
		var rolling := (elapsed - TOUCHDOWN_AT) / (outro_seconds - TOUCHDOWN_AT)
		var swing := sin(TAU * 2.1 * rolling) * sin(PI * rolling)
		var escape := smoothstep(0.34, 1.0, rolling)
		lane = _outro_start.x - 0.58 + 0.76 * swing - 14.0 * escape
		z = _outro_start.z - run.road_z + 5.0 + 28.0 * rolling
		yaw = 0.35 * swing + 1.15 * escape
		roll = -PI * 0.5
		pitch = -2.8 * rolling - 4.1 * escape
		height = DIAMETER * 0.5 + 0.12 * absf(sin(pitch))
		if _outro_elapsed < TOUCHDOWN_AT:
			run._event("alien_boss_crash")
	_outro_elapsed = elapsed
