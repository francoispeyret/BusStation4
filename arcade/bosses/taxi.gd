extends "res://arcade/bosses/encounter.gd"
## Le taxi vise la position du bus au début de l'annonce. Le tir garde cette cible.

const Road := preload("res://arcade/road.gd")
const BIOME := "city"
const BICYCLE := "boss_bicycle"
const BIKE_SECONDS := 0.70
const HOTDOG_SECONDS := 1.25
const ATTACK_INTERVAL := 5.20
const WARNING_SECONDS := 0.82
const RECOVERY_SECONDS := 10.0
const ENTRANCE_SECONDS := 2.5
const LAUGH_AT := 0.95
const CRASH_AT := 1.60
const COLLAPSE_SECONDS := 3.0
const SCREAM_AT := 0.72
const SECONDARY_BLASTS := [0.36, 0.81, 1.34]
const TAXI_DISTANCE := 34.0
const TAXI_REAR_OFFSET := 5.1
const TAXI_TRUNK_HEIGHT := 2.3
const MARK_SPACING := 110.0
const MARK_LANES := [0.0, -1.0, 0.0, 1.0, 1.0, 0.0, -1.0, -1.0, 1.0, 0.0]
const OBJECTS_AHEAD := 210.0

var crash_side := 1.0
var crash_z := 0.0
var crash_start_z := 0.0
var crash_progress := 0.0

var _started_at := 0.0
var _next_attack := 0.0
var _launch_at := -1.0
var _next_mark := 0.0
var _wave := 0
var _projectile_id := 0
var _outro_elapsed := 0.0


func _init() -> void:
	id = "nyc_taxi"
	title = "Taxi new-yorkais"
	biome = BIOME
	instruction = "Passe sur les vélos blancs"
	max_health = 10
	entrance_progress = 0.0
	outro_seconds = CRASH_AT + COLLAPSE_SECONDS
	z = TAXI_DISTANCE
	pickup_footprints[BICYCLE] = Vector2(0.55, 0.90)


func begin(run) -> void:
	super.begin(run)
	_started_at = run.time


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	var age: float = run.time - _started_at
	if entrance_progress < 1.0:
		if age - dt < LAUGH_AT and age >= LAUGH_AT:
			run._event("boss_laugh")
		entrance_progress = minf(1.0, age / ENTRANCE_SECONDS)
		if entrance_progress < 1.0:
			return
		_next_attack = run.time + 2.2
		_next_mark = run.road_z + 51.0
	z = TAXI_DISTANCE + 2.0 * sin((age - ENTRANCE_SECONDS) * 0.57)
	_advance_projectiles(run)
	if active and run.health > 0.0:
		_advance_attack(run)


func begin_outro(run) -> void:
	crash_start_z = run.road_z + z
	crash_z = run.road_z + 54.0
	var tangent_x: float = Road.road_x(run.road_z) + 54.0 * Road.road_slope(run.road_z)
	crash_side = -1.0 if Road.road_x(crash_z) > tangent_x else 1.0
	outro_focus = Vector3(Road.road_x(crash_z) + 15.0 * crash_side, 7.0, crash_z)


func advance_outro(run, elapsed: float) -> void:
	var previous := _outro_elapsed
	_outro_elapsed = elapsed
	super.advance_outro(run, elapsed)
	crash_progress = 1.0 if exit_progress == 1.0 else clampf((elapsed - CRASH_AT) / COLLAPSE_SECONDS, 0.0, 1.0)
	if previous < SCREAM_AT and elapsed >= SCREAM_AT:
		run._event("boss_scream")
	if previous < CRASH_AT and elapsed >= CRASH_AT:
		run._event("boss_crash")
	for offset: float in SECONDARY_BLASTS:
		if previous < CRASH_AT + offset and elapsed >= CRASH_AT + offset:
			run._event("boss_explosion")


func replaces_scenery(kind: String, offset: float, absolute_z: float) -> bool:
	return not active and kind.begins_with("cityTower") and offset * crash_side > 0.0 \
		and absf(offset) < 28.0 and absf(absolute_z - crash_z) < 15.0


func fill_road(run) -> void:
	if entrance_progress < 1.0:
		return
	while _next_mark - run.road_z < OBJECTS_AHEAD:
		var mark_lane: float = MARK_LANES[_wave % MARK_LANES.size()]
		var mark_z: float = _next_mark - run.road_z
		# Les passages piétons occupent les mètres 28 à 32 de chaque section de ville.
		var paint_offset := fposmod(_next_mark, 72.0)
		if paint_offset >= 24.0 and paint_offset <= 35.0:
			mark_z += 37.0 - paint_offset
		run._add_object(mark_lane, mark_z, BICYCLE)
		if _wave % 2 == 0:
			var pothole_lane := -mark_lane if mark_lane != 0.0 else float(1 - _wave % 4)
			run._add_object(pothole_lane, mark_z + 33.0, "pothole")
		if _wave % 3 == 1:
			run._add_object(float(_wave % 2) * 2.0 - 1.0, mark_z + 52.0, "ramp")
		_next_mark += MARK_SPACING
		_wave += 1


func collect(kind: String, run) -> void:
	if not active or entrance_progress < 1.0 or kind != BICYCLE:
		return
	_add_projectile("bicycle", run.time, run.lane_x, 2.5, 1.7 + run.jump_height)
	run._event(BICYCLE)


func _add_projectile(kind: String, time: float, from_lane: float, from_z: float, height: float) -> void:
	_projectile_id += 1
	projectiles.append({"id": _projectile_id, "kind": kind, "lane": from_lane, "z": from_z, "height": height,
		"progress": 0.0, "launched_at": time, "from_lane": from_lane, "from_z": from_z, "from_height": height})


func _advance_attack(run) -> void:
	if _launch_at >= 0.0:
		attack_warning = maxf(0.0, _launch_at - run.time)
		if attack_warning == 0.0:
			_add_projectile("hotdog", run.time, lane, z - TAXI_REAR_OFFSET, TAXI_TRUNK_HEIGHT)
			projectiles.back().target_lane = target_lane
			_launch_at = -1.0
			_next_attack = run.time + ATTACK_INTERVAL - WARNING_SECONDS
			run._event("boss_attack")
	elif run.time >= _next_attack:
		target_lane = run.lane_x
		attack_warning = WARNING_SECONDS
		_launch_at = run.time + WARNING_SECONDS


func _advance_projectiles(run) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var bicycle: bool = shot.kind == "bicycle"
		var flight := BIKE_SECONDS if bicycle else HOTDOG_SECONDS
		var u := clampf((run.time - shot.launched_at) / flight, 0.0, 1.0)
		shot.progress = u
		if bicycle:
			shot.lane = lerpf(shot.from_lane, clampf(shot.from_lane, -1.15, 1.15), smoothstep(0.0, 1.0, u))
			shot.z = lerpf(shot.from_z, z - TAXI_REAR_OFFSET, u)
			shot.height = lerpf(shot.from_height, TAXI_TRUNK_HEIGHT, u) + 2.6 * sin(PI * u)
			if u >= 1.0:
				projectiles.remove_at(index)
				_take_hit(run, RECOVERY_SECONDS)
				if not active:
					return
		else:
			shot.lane = lerpf(shot.from_lane, shot.target_lane, smoothstep(0.0, 0.85, u))
			shot.z = lerpf(shot.from_z, -5.0, u)
			shot.height = lerpf(shot.from_height, 0.85, u) + 1.45 * sin(PI * u)
			if _touches_bus(shot, run):
				projectiles.remove_at(index)
				run._hit_boss_projectile()
				if run.health == 0.0:
					return
			elif u >= 1.0:
				projectiles.remove_at(index)


func _touches_bus(shot: Dictionary, run) -> bool:
	if absf(shot.z) > 4.5 or shot.height + 0.30 < run.jump_height:
		return false
	var ahead: float = run.road_z + shot.z
	var road_angle := atan(Road.road_slope(ahead))
	var dx: float = Road.road_x(ahead) - Road.road_x(run.road_z) + (shot.lane - run.lane_x) * Road.LANE_WIDTH
	return run._touches(dx * cos(road_angle) - shot.z * sin(road_angle),
		dx * sin(road_angle) + shot.z * cos(road_angle), run.world_heading - road_angle, 0.36, 0.46)
