extends RefCounted

const Road := preload("res://arcade/road.gd")
const SPEED_KMH := 150.0
const APPROACH_SECONDS := 1.35
const LIFT_SECONDS := 1.15
const DROP_SECONDS := 1.25
const DEPART_SECONDS := 1.55
const HOVER_HEIGHT := 10.8
const CARRIED_HEIGHT := 6.5

var pose: Dictionary = {}
var finished := false

var _elapsed := 0.0
var _start_speed := 0.0
var _start_lane := 0.0
var _target_z := 0.0
var _landing_z := 0.0


func begin(run) -> void:
	_start_speed = run.speed
	_start_lane = run.lane_x
	_target_z = Road.z_for_lap(run.lap + 1)
	pose = {"phase": "approach", "lane": _start_lane, "z": 25.0, "height": 28.0, "beam": 0.0}


func controls_bus() -> bool:
	return pose.phase != "depart"


func advance(run, dt: float) -> void:
	_elapsed += dt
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
				run._event("alien_bonus")
		"lift":
			var progress := smoothstep(0.0, LIFT_SECONDS, _elapsed)
			run.jump_height = CARRIED_HEIGHT * progress
			run.lane_x = _start_lane * (1.0 - progress)
			pose.lane = run.lane_x
			pose.beam = smoothstep(0.0, 0.25, _elapsed) * (1.0 - smoothstep(0.86, LIFT_SECONDS, _elapsed))
			if _elapsed >= LIFT_SECONDS:
				_phase("carry")
				pose.beam = 0.0
				run.speed = SPEED_KMH
		"carry":
			_move_bus(run, SPEED_KMH * dt / 3.6, 0.0, _target_z)
			if run.road_z >= _target_z:
				_phase("drop")
				run.speed = 0.0
				run._event("alien_bonus_drop")
		"drop":
			var progress := smoothstep(0.0, DROP_SECONDS, _elapsed)
			run.jump_height = CARRIED_HEIGHT * (1.0 - progress)
			pose.beam = smoothstep(0.0, 0.22, _elapsed) * (1.0 - smoothstep(0.94, DROP_SECONDS, _elapsed))
			if _elapsed >= DROP_SECONDS:
				_phase("depart")
				_landing_z = run.road_z
				pose.beam = 0.0
				run.speed = run.target_speed
				run._traffic.clear_landing_zone()
		"depart":
			var progress := smoothstep(0.0, DEPART_SECONDS, _elapsed)
			pose.z = _landing_z + 55.0 * progress - run.road_z
			pose.height = lerpf(HOVER_HEIGHT, 36.0, progress)
			finished = _elapsed >= DEPART_SECONDS


func _phase(kind: String) -> void:
	pose.phase = kind
	_elapsed = 0.0


func _move_bus(run, distance: float, lane: float, limit_z: float) -> float:
	var previous := Road.progress_at(run.road_z) * Road.LAP_METRES - 1e-8
	var limit := Road.progress_at(limit_z) * Road.LAP_METRES - 1e-8
	var next := minf(previous + distance, limit)
	run.road_z = limit_z if next >= limit else Road.z_at_distance(next)
	run.lane_x = lane
	run.world_heading = atan(Road.road_slope(run.road_z))
	run.heading = 0.0
	return next - previous
