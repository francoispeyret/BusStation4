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
const SPRING_LEAD := 32.0
const RAMP_LEAD := 49.0
const RAMP_CLEARANCE := 22.0
const PHASE_INSTRUCTIONS := {
	CombatPhase.CLOSE: "Ressort, puis tremplin",
	CombatPhase.RETREATING: "L’Alien s’éloigne",
	CombatPhase.ATTACKING: "Évite les véhicules",
	CombatPhase.RETURNING: "Prépare ton saut",
}
const TOUCHDOWN_AT := 1.6
const OUTRO_SECONDS := 5.2
const BREAKUP_TIMES := [1.78, 2.13, 2.52, 2.97, 3.43, 3.91]
const MARK_LANES := [0.0, 1.0, 0.0, -1.0]

var height := 29.0
var roll := 0.0
var yaw := 0.0
var pitch := 0.0
var beams: Array[Dictionary] = []
var combat_phase := CombatPhase.CLOSE
# Chaque origine contient la voie, la hauteur et le Z absolu du vaisseau au moment de l’explosion.
var breakup_poses: Array[Transform3D] = []

var _attack_rng := RandomNumberGenerator.new()
var _phase_started_at := 0.0
var _close_until_z := 0.0
var _close_lane := 0.0
var _retreat_from := Vector2.ZERO
var _attack_z := 0.0
var _return_from_z := 0.0
var _pass_index := 0
var _hit_this_jump := false
var _outro_elapsed := 0.0
var _outro_start := Vector3.ZERO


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


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var descent := smoothstep(0.0, 1.0, entrance_progress)
	height = lerpf(29.0, FLIGHT_HEIGHT, descent)
	z = lerpf(30.0, FLIGHT_DISTANCE, descent)


func begin_combat(run) -> void:
	_begin_close_pass(run)


func advance(run, _dt: float) -> void:
	_advance_combat_phase(run)
	if run.jump_height == 0.0:
		_hit_this_jump = false
	if combat_phase == CombatPhase.CLOSE and not _hit_this_jump \
			and run.jump_scale == run.SPRING_JUMP_SCALE and _touches_coach(run):
		_hit_this_jump = true
		_take_hit(run, 0.0)
		run._event("alien_boss_hit")


func _advance_combat_phase(run) -> void:
	var age: float = run.time - _phase_started_at
	match combat_phase:
		CombatPhase.CLOSE:
			z = FLIGHT_DISTANCE + 0.56 * sin(age * 0.74)
			height = FLIGHT_HEIGHT + 0.17 * sin(age * 1.36)
			if run.road_z >= _close_until_z:
				_retreat_from = Vector2(z, height)
				_set_combat_phase(CombatPhase.RETREATING, run.time)
		CombatPhase.RETREATING:
			var progress := smoothstep(0.0, RETREAT_SECONDS, age)
			lane = lerpf(_close_lane, 0.0, progress)
			z = lerpf(_retreat_from.x, ATTACK_DISTANCE, progress)
			height = lerpf(_retreat_from.y, ATTACK_HEIGHT, progress)
			if age >= RETREAT_SECONDS:
				_attack_z = run.road_z + z
				_set_combat_phase(CombatPhase.ATTACKING, run.time)
				_open_beams(run)
		CombatPhase.ATTACKING:
			z = _attack_z - run.road_z
			if age >= BEAM_SECONDS:
				stop_attacks()
				_return_from_z = z
				_pass_index += 1
				_close_lane = MARK_LANES[_pass_index % MARK_LANES.size()]
				_set_combat_phase(CombatPhase.RETURNING, run.time)
			else:
				_advance_beams(run, age)
		CombatPhase.RETURNING:
			var progress := smoothstep(0.0, RETURN_SECONDS, age)
			lane = lerpf(0.0, _close_lane, progress)
			z = lerpf(_return_from_z, FLIGHT_DISTANCE, progress)
			height = lerpf(ATTACK_HEIGHT, FLIGHT_HEIGHT, progress)
			if age >= RETURN_SECONDS:
				_begin_close_pass(run)


func _set_combat_phase(next_phase: CombatPhase, now: float) -> void:
	combat_phase = next_phase
	_phase_started_at = now
	instruction = PHASE_INSTRUCTIONS[next_phase]


func _begin_close_pass(run) -> void:
	_set_combat_phase(CombatPhase.CLOSE, run.time)
	# Le passage dure jusqu’au tremplin, même si le joueur roule lentement.
	run._add_object(_close_lane, SPRING_LEAD, "spring")
	run._add_object(_close_lane, RAMP_LEAD, "ramp")
	_close_until_z = run.road_z + RAMP_LEAD + RAMP_CLEARANCE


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


func _advance_beams(run, age: float) -> void:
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
	for index in count:
		var aim := target_lane + index * 0.90 * side
		var distance := z + index * 2.6
		var kind := "bus" if index == 0 and _attack_rng.randf() < 0.18 else "car"
		beams.append({"lane": aim, "z": distance, "absolute_z": run.road_z + distance,
			"strength": 0.0, "teleported": false, "vehicle": kind})
		attack_target_lanes.append(aim)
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
	if _outro_elapsed < TOUCHDOWN_AT and elapsed >= TOUCHDOWN_AT:
		run._event("alien_boss_crash")
	while breakup_poses.size() < BREAKUP_TIMES.size():
		var burst_at: float = BREAKUP_TIMES[breakup_poses.size()]
		if elapsed < burst_at:
			break
		_set_outro_pose(run.road_z, burst_at)
		breakup_poses.append(Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)),
			Vector3(lane, height, run.road_z + z)))
		run._event("alien_boss_explosion")
	_set_outro_pose(run.road_z, elapsed)
	_outro_elapsed = elapsed


func _set_outro_pose(road_z: float, elapsed: float) -> void:
	if elapsed < TOUCHDOWN_AT:
		var turn := smoothstep(0.0, TOUCHDOWN_AT, elapsed)
		roll = -PI * 0.5 * turn
		lane = _outro_start.x - 0.58 * turn
		height = maxf(lerpf(_outro_start.y, DIAMETER * 0.5, turn) + 5.8 * sin(PI * turn),
			0.1 + DIAMETER * 0.5 * sin(-roll))
		z = _outro_start.z - road_z + 5.0 * turn
		return
	var rolling := (elapsed - TOUCHDOWN_AT) / (outro_seconds - TOUCHDOWN_AT)
	var swing := sin(TAU * 2.1 * rolling) * sin(PI * rolling)
	var escape := smoothstep(0.34, 1.0, rolling)
	lane = _outro_start.x - 0.58 + 0.76 * swing - 14.0 * escape
	z = _outro_start.z - road_z + 5.0 + 28.0 * rolling
	yaw = 0.35 * swing + 1.15 * escape
	roll = -PI * 0.5
	pitch = -2.8 * rolling - 4.1 * escape
	height = DIAMETER * 0.5 + 0.12 * absf(sin(pitch))
