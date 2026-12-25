extends RefCounted

const Road := preload("res://arcade/road.gd")
const MAX_SPEED_KMH := 400.0
const ACCELERATION := 14.0 # m/s²
const BRAKING := 16.0 # m/s²
const APPROACH_SECONDS := 0.85
const LIFT_SECONDS := 0.90
const DROP_SECONDS := 1.25
const DEPART_SECONDS := 1.55
const HOVER_HEIGHT := 10.8
const CARRIED_HEIGHT := 6.5

var pose: Dictionary = {}
var finished := false

var _elapsed := 0.0
var _control_elapsed := 0.0
var _start_speed := 0.0
var _start_lane := 0.0
var _flight_lane := 0.0
var _target_z := 0.0
var _landing_z := 0.0
var _flight_from := 0.0
var _flight_length := 0.0
var _peak_speed := 0.0
var _brake_at := 0.0
var _flight_seconds := 0.0


func begin(run, shared: bool) -> void:
	_start_speed = run.speed
	_start_lane = run.lane_x
	_flight_lane = _start_lane if shared else 0.0
	_target_z = run._road_z_at_course(Road.z_for_lap(run.road_lap() + 1))
	# La décélération symétrique de l'approche parcourt la moitié de la distance à vitesse initiale.
	var approach_metres := _start_speed / 3.6 * APPROACH_SECONDS * 0.85 * 0.5
	_plan_flight(maxf(0.0, _road_metres(_target_z) - _road_metres(run.road_z) - approach_metres))
	pose = {"phase": "approach", "lane": _start_lane, "z": 25.0, "height": 28.0, "beam": 0.0}


func controls_bus() -> bool:
	return pose.phase != "depart"


func spell_progress() -> float:
	if not controls_bus():
		return 1.0
	var duration := APPROACH_SECONDS + LIFT_SECONDS + _flight_seconds + DROP_SECONDS
	return minf(0.999, _control_elapsed / duration)


func rebase_departure(offset: float) -> void:
	_landing_z += offset


func advance(run, dt: float) -> void:
	_elapsed += dt
	if controls_bus():
		_control_elapsed += dt
	match pose.phase:
		"approach":
			var progress := smoothstep(0.0, APPROACH_SECONDS, _elapsed)
			var next_speed := _start_speed * (1.0 - smoothstep(0.0, APPROACH_SECONDS * 0.85, _elapsed))
			var coast: float = (run.speed + next_speed) * 0.5 * dt / 3.6
			var travelled := _move_bus(run, coast, _start_lane, _target_z - 0.002)
			run.distance += travelled
			run.speed = next_speed if run.road_z < _target_z - 0.002 else 0.0
			pose.z = 25.0 * (1.0 - progress)
			pose.height = lerpf(28.0, HOVER_HEIGHT, progress)
			if _elapsed >= APPROACH_SECONDS:
				_phase("lift")
				run.scoring.record("alien_bonus")
		"lift":
			var progress := smoothstep(0.0, LIFT_SECONDS, _elapsed)
			run.jump_height = CARRIED_HEIGHT * progress
			run.lane_x = lerpf(_start_lane, _flight_lane, progress)
			pose.lane = run.lane_x
			pose.beam = smoothstep(0.0, 0.18, _elapsed) * (1.0 - smoothstep(0.67, LIFT_SECONDS, _elapsed))
			if _elapsed >= LIFT_SECONDS:
				_begin_flight(run)
		"carry":
			_advance_flight(run)
		"drop":
			var progress := smoothstep(0.0, DROP_SECONDS, _elapsed)
			run.jump_height = CARRIED_HEIGHT * (1.0 - progress)
			pose.beam = smoothstep(0.0, 0.22, _elapsed) * (1.0 - smoothstep(0.94, DROP_SECONDS, _elapsed))
			if _elapsed >= DROP_SECONDS:
				_phase("depart")
				_landing_z = run.road_z
				pose.beam = 0.0
				run.speed = run.target_speed
		"depart":
			var progress := smoothstep(0.0, DEPART_SECONDS, _elapsed)
			pose.z = _landing_z + 55.0 * progress - run.road_z
			pose.height = lerpf(HOVER_HEIGHT, 36.0, progress)
			finished = _elapsed >= DEPART_SECONDS


func _phase(kind: String) -> void:
	pose.phase = kind
	_elapsed = 0.0


func _begin_flight(run) -> void:
	_phase("carry")
	pose.beam = 0.0
	run.speed = 0.0
	_flight_from = _road_metres(run.road_z)
	_flight_length = maxf(0.0, _road_metres(_target_z) - _flight_from)
	_plan_flight(_flight_length)


func _plan_flight(length: float) -> void:
	# La place nécessaire à l’accélération et au freinage fixe la vitesse de pointe.
	var distance_factor := 0.5 * (1.0 / ACCELERATION + 1.0 / BRAKING)
	_peak_speed = minf(MAX_SPEED_KMH / 3.6, sqrt(length / distance_factor))
	var cruise_length := maxf(0.0, length - distance_factor * _peak_speed * _peak_speed)
	var cruise_seconds := cruise_length / _peak_speed if _peak_speed > 0.0 else 0.0
	_brake_at = _peak_speed / ACCELERATION + cruise_seconds
	_flight_seconds = _brake_at + _peak_speed / BRAKING


func _advance_flight(run) -> void:
	if _elapsed >= _flight_seconds:
		_place_bus(run, _target_z, _flight_lane)
		_phase("drop")
		run.speed = 0.0
		run.scoring.record("alien_bonus_drop")
		return
	var speed_mps: float
	var travelled: float
	var acceleration_seconds := _peak_speed / ACCELERATION
	if _elapsed < acceleration_seconds:
		speed_mps = ACCELERATION * _elapsed
		travelled = 0.5 * speed_mps * _elapsed
	elif _elapsed < _brake_at:
		speed_mps = _peak_speed
		travelled = _peak_speed * (_elapsed - 0.5 * acceleration_seconds)
	else:
		var seconds_left := _flight_seconds - _elapsed
		speed_mps = BRAKING * seconds_left
		travelled = _flight_length - 0.5 * speed_mps * seconds_left
	_place_bus(run, Road.z_at_distance(_flight_from + travelled), _flight_lane)
	run.speed = speed_mps * 3.6


func _move_bus(run, distance: float, lane: float, limit_z: float) -> float:
	var previous := _road_metres(run.road_z)
	var limit := _road_metres(limit_z)
	var next := minf(previous + distance, limit)
	_place_bus(run, limit_z if next >= limit else Road.z_at_distance(next), lane)
	return next - previous


static func _road_metres(road_z: float) -> float:
	return Road.progress_at(road_z) * Road.LAP_METRES - 1e-8


static func _place_bus(run, road_z: float, lane: float) -> void:
	run.road_z = road_z
	run.lane_x = lane
	run.world_heading = atan(Road.road_slope(road_z))
	run.heading = 0.0
