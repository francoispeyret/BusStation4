extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const BIOME := "village"
const DISCO_BALL := "jackie_disco_ball"
const HOTDOG := "jackie_hotdog"
const ROW_SIZE := 5
const FRONT_Z := 34.0
const WAITING_Z := 79.0
const COOP_EXTRA_DISTANCE := 16.0
const PATTERN_STEP_Z := 7.0
const PATTERNS := [
	[2, 1, 0, 1, 2],
	[0, 1, 2, 3, 4],
	[1, 0, 1, 0, 1],
	[0, 1, 0, 1, 0],
	[0, 1, 2, 1, 0],
]
const DRIFT_AT := 3.1
const GROWL_AT := 4.3
const ENTRANCE_SECONDS := 5.2
const OUTRO_SECONDS := 3.8
const WARNING_SECONDS := 1.1
const FORMATION_SECONDS := 3.2
const FORMATION_DEPTH_SPEED := 12.0
const FORMATION_LANE_SPEED := 0.85
const DROP_BEHIND := 4.4
const DROP_SPACING := 1.0
const REVEAL_AHEAD := 20.0
const SPIN_SECONDS := 0.95
const EXPLODE_PROGRESS := 0.58
const SUPPLY_SPACING := 147.0
const HYPNOSIS_INSTRUCTION := "Prends une hypnose pour contrôler une auto"
const CONTROL_INSTRUCTION := "Braque jusqu’au bord de l’accotement"

var cars: Array[Dictionary] = []
var active_row := 0

var _edge_lane := 0.0
var _slot_spacing := 0.0
var _formation_offset := 0.0
var _pattern := 0
var _warn_at := INF
var _drop_at := INF
var _pending_drops: Array[Dictionary] = []
var _hypnosis_due := true
var _last_reveal_at: Dictionary[String, float] = {}
var _road_rng := RandomNumberGenerator.new()
var _supply_z := 0.0
var _supply_index := 0
var _second_shield := false
var _escape_car: Dictionary = {}
var _escape_start := Vector2.ZERO


func _init() -> void:
	id = "jackie_tuning"
	title = "Le gang Jacky Tuning"
	speaker = "Jackie"
	dialogue = "J’ai cru voir les lasers d’une boîte de nuit !\n\nC’est par ici la fête ?\n\nComment ça, elle est déjà terminée ?\n\nJe vais te montrer, moi, on va te faire la fête !"
	biome = BIOME
	instruction = HYPNOSIS_INSTRUCTION
	max_health = ROW_SIZE * 2
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS


func begin(run) -> void:
	super.begin(run)
	_road_rng.seed = run.course_seed ^ 0x43f6841a
	_second_shield = _road_rng.randf() < 0.5
	_edge_lane = run.drivable_half_width / Road.LANE_WIDTH
	_slot_spacing = (_edge_lane - 0.5) / 2.0
	# Laisser le temps de voir la boule même quand un bus avance en butée de profondeur.
	_formation_offset = COOP_EXTRA_DISTANCE if run.teammate() != null else 0.0
	for row in 2:
		for slot in ROW_SIZE:
			var slot_lane := _slot_lane(slot)
			cars.append({
				"id": row * ROW_SIZE + slot, "index": slot, "row": row,
				"lane": slot_lane, "z": 227.0 + _row_distance(row) + 2.0 * absf(slot_lane),
				"yaw": PI, "crash_progress": -1.0, "crash_direction": 0.0,
				"controlled": false, "controlled_player": -1, "active": row == active_row,
				"fleeing": false, "attack": "", "attack_kind": "",
			})
	z = cars[0].z


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	for car in cars:
		var stagger: float = car.index * 0.047 + car.row * 0.11
		var approach := clampf((elapsed - stagger) / DRIFT_AT, 0.0, 1.0)
		var drift := smoothstep(DRIFT_AT + stagger, ENTRANCE_SECONDS - 0.10, elapsed)
		var stagger_depth := smoothstep(0.65, 1.0, approach) * (1.0 - smoothstep(0.92, 1.0, drift))
		var side := 1.0 if car.index >= 2 else -1.0
		var slot_lane := _slot_lane(car.index)
		car.lane = slot_lane + side * 0.10 * sin(PI * drift)
		var drift_spacing: float = (5.0 if car.index % 2 == 0 else -5.0) + (car.index - 2) * 0.85
		car.z = (_row_distance(car.row) + 227.0 * (1.0 - approach)
			+ 9.0 * approach * (1.0 - drift) + drift_spacing * stagger_depth)
		car.yaw = side * (PI * (1.0 - drift) - 0.21 * sin(PI * drift * drift))
	z = cars[0].z
	if previous < DRIFT_AT and elapsed >= DRIFT_AT:
		run.scoring.record("jackie_boss_drift")
	if previous < GROWL_AT and elapsed >= GROWL_AT:
		run.scoring.record("jackie_boss_growl")


func begin_combat(run) -> void:
	_supply_z = run.road_z + 74.0
	_warn_at = run.time + FORMATION_SECONDS


func rebase(delta: float) -> void:
	super.rebase(delta)
	for car in cars:
		car.z += delta


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	_advance_crashes(run)
	var course_offset: float = run.course_z() - run.road_z
	var formation_ready := true
	for car in cars:
		if car.crash_progress >= 0.0 or car.controlled:
			continue
		var target_lane := _slot_lane(car.index)
		var target_z := course_offset + _row_distance(car.row)
		if car.active:
			target_z += PATTERNS[_pattern][car.index] * PATTERN_STEP_Z
		car.lane = move_toward(car.lane, target_lane, FORMATION_LANE_SPEED * dt)
		car.z = move_toward(car.z, target_z, FORMATION_DEPTH_SPEED * dt)
		car.yaw = move_toward(car.yaw, 0.0, 2.4 * dt)
		if car.active and (not is_equal_approx(car.z, target_z) or not is_equal_approx(car.lane, target_lane)):
			formation_ready = false
	if run.time >= _drop_at:
		_release_attacks(run)
	elif formation_ready and run.time >= _warn_at:
		_plan_attacks(run)
	attack_warning = maxf(0.0, _drop_at - run.time) if is_finite(_drop_at) else 0.0


func fill_road(run) -> void:
	if run.phase != "driving":
		return
	for drop in _pending_drops:
		var relative_z: float = drop.absolute_z - run.road_z
		if _occupied(run, drop.lane, relative_z):
			continue
		run.spawns.add_object(drop.lane, relative_z, DISCO_BALL, {
			"jackie_car_id": drop.car_id, "jackie_payload": drop.kind, "jackie_dropped_at": run.time,
		})
	_pending_drops.clear()
	while _supply_z - run.road_z < 210.0:
		var relative_z: float = _supply_z - run.road_z
		var lane: float = run.lanes[_road_rng.randi_range(0, run.lanes.size() - 1)]
		run.spawns.add_object(lane, relative_z, "ramp")
		run.spawns.add_object(-lane, relative_z + 35.0, "boost")
		run.spawns.add_object(lane, relative_z + 63.0, run.OIL_SPILL)
		if _supply_index == 0 or (_second_shield and _supply_index == 2):
			run.spawns.add_object(-lane, relative_z + 94.0, "shield")
		_supply_index += 1
		_supply_z += SUPPLY_SPACING


func _occupied(run, drop_lane: float, relative_z: float) -> bool:
	# À l’arrêt, plusieurs formations peuvent viser exactement le même emplacement.
	for item in run.objects:
		if item.has("jackie_car_id") and not item.get("collected", false) \
				and is_equal_approx(item.lane, drop_lane) and absf(item.z - relative_z) < DROP_SPACING:
			return true
	return false


func try_reveal_disco_ball(run, ball: Dictionary) -> void:
	var absolute_z: float = run.road_z + ball.z
	var road_angle := atan(Road.road_slope(absolute_z))
	var road_c := cos(road_angle)
	var road_s := sin(road_angle)
	var ball_x := Road.road_x(absolute_z) + float(ball.lane) * Road.LANE_WIDTH
	var kind: String = ball.jackie_payload
	var item_half_depth: float = run.FOOTPRINTS[kind][1]
	for player in run.contact_drivers():
		if player.health <= 0.0 or player.finished:
			continue
		var player_x := Road.road_x(player.road_z) + float(player.lane_x) * Road.LANE_WIDTH
		var gap := (ball_x - player_x) * road_s + (absolute_z - float(player.road_z)) * road_c
		var yaw: float = player.world_heading - road_angle
		# Anticiper le premier contact possible, mesuré depuis le nez du bus.
		var nose: float = player.BUS_HALF_LENGTH * absf(cos(yaw)) + player.BUS_HALF_WIDTH * absf(sin(yaw))
		if gap <= nose + item_half_depth + REVEAL_AHEAD:
			ball.type = kind
			ball.jackie_revealed_at = run.time
			if _last_reveal_at.get(kind, -INF) != run.time:
				_last_reveal_at[kind] = run.time
				run.scoring.record("jackie_attack_hypnosis" if kind == "hypnosis" else "jackie_attack_hotdog")
			return


func link_player(player, car_id: int) -> void:
	if not active or car_id < 0 or car_id >= cars.size():
		return
	var car := cars[car_id]
	if not car.active or car.controlled:
		return
	for other in cars:
		if other.controlled_player == player.player_index:
			return
	car.controlled = true
	car.controlled_player = player.player_index
	_clear_attack(car)
	instruction = CONTROL_INSTRUCTION


func attack_spell_targets(_run, _kind: String) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for car in cars:
		if car.active:
			targets.append(_spell_target(car.id, car.lane, car.z, 1.24, Vector2(1.30, 2.55), car.yaw))
	return targets


func receive_attack_spell(run, player, _kind: String, target_id: int) -> bool:
	if not active or target_id < 0 or target_id >= cars.size() or not cars[target_id].active:
		return false
	_lose_car(run, player, cars[target_id])
	return true


func advance_controls(run, dt: float, command: Vector2, partner_command: Vector2) -> void:
	var partner = run.teammate()
	var front_z: float = run.course_z() - run.road_z + _row_distance(active_row)
	var linked := false
	for car in cars:
		if not car.controlled:
			continue
		var local: bool = car.controlled_player == run.player_index
		var player = run if local else partner
		if player == null or player.phase != "driving" or player.hypnosis_distance_remaining <= 0.0:
			_unlink(car)
			continue
		var motion := command if local else partner_command
		car.lane = move_toward(car.lane, signf(motion.x) * _edge_lane, absf(motion.x) * 1.8 * dt)
		car.z = clampf(car.z + motion.y * 6.0 * dt,
			front_z - 5.0, front_z + 4.0 * PATTERN_STEP_Z + 5.0)
		car.yaw = move_toward(car.yaw, -0.61 * motion.x, 3.8 * dt)
		if absf(car.lane) >= _edge_lane:
			_lose_car(run, player, car)
			if not active:
				return
		else:
			linked = true
	instruction = CONTROL_INSTRUCTION if linked else HYPNOSIS_INSTRUCTION


func stop_attacks() -> void:
	super.stop_attacks()
	_warn_at = INF
	_drop_at = INF
	_pending_drops.clear()
	for car in cars:
		_clear_attack(car)
		_unlink(car)


func begin_outro(run) -> void:
	_escape_start = Vector2(_escape_car.lane, run.road_z + _escape_car.z)
	scenery_end_z = _escape_start.y + 110.0
	_set_outro_focus(run)
	run.scoring.record("jackie_boss_escape")


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	_advance_crashes(run)
	_escape_car.lane = _escape_start.x * (1.0 - smoothstep(0.0, 1.55, elapsed))
	_escape_car.z = _escape_start.y + 13.0 * elapsed + 8.0 * elapsed * elapsed - run.road_z
	_escape_car.yaw = -signf(_escape_start.x) * 0.28 * sin(PI * smoothstep(0.0, 1.55, elapsed))
	_set_outro_focus(run)


func _slot_lane(slot: int) -> float:
	return (slot - 2) * _slot_spacing


func _row_distance(row: int) -> float:
	return _formation_offset + (FRONT_Z if row == active_row else WAITING_Z)


func _plan_attacks(run) -> void:
	var nearest := INF
	for car in cars:
		if car.active and not car.controlled:
			nearest = minf(nearest, car.z)
	if not is_finite(nearest):
		return
	var target = _next_attack_target(run) if _hypnosis_due else null
	var leaders: Array[Dictionary] = []
	var hypnosis_source: Dictionary = {}
	var best := INF
	for car in cars:
		if not car.active or car.controlled or car.z > nearest + 1.0:
			continue
		leaders.append(car)
		if target == null:
			continue
		var lateral_distance := absf(float(car.lane) - float(target.lane_x))
		if lateral_distance < best:
			hypnosis_source = car
			best = lateral_distance
	for car in leaders:
		car.attack = DISCO_BALL
		car.attack_kind = "hypnosis" if car.id == hypnosis_source.get("id", -1) else HOTDOG
		attack_target_lanes.append(car.lane)
	_warn_at = INF
	_drop_at = run.time + WARNING_SECONDS


func _release_attacks(run) -> void:
	var hypnosis := false
	for car in cars:
		if car.attack.is_empty():
			continue
		_pending_drops.append({
			"kind": car.attack_kind, "car_id": car.id, "lane": car.lane,
			"absolute_z": run.road_z + car.z - DROP_BEHIND,
		})
		hypnosis = hypnosis or car.attack_kind == "hypnosis"
		_clear_attack(car)
	if not _pending_drops.is_empty():
		_hypnosis_due = not hypnosis
		run.scoring.record("jackie_disco_drop")
	attack_target_lanes.clear()
	_drop_at = INF
	_warn_at = run.time + FORMATION_SECONDS
	_pattern = (_pattern + 1) % PATTERNS.size()


func _unlink(car: Dictionary) -> void:
	car.controlled = false
	car.controlled_player = -1


func _clear_attack(car: Dictionary) -> void:
	car.attack = ""
	car.attack_kind = ""


func _lose_car(run, player, car: Dictionary) -> void:
	if car.controlled:
		var controller = run if car.controlled_player == run.player_index else run.teammate()
		if controller != null:
			controller._hypnosis_end_distance = controller.distance
	_unlink(car)
	car.active = false
	for object in run.objects:
		if (object.type == "hypnosis" or (object.type == DISCO_BALL and object.jackie_payload == "hypnosis")) \
				and object.get("jackie_car_id") == car.id:
			object.collected = true
	if health == 1:
		car.fleeing = true
		_escape_car = car
	else:
		car.crash_progress = 0.0
		car.crash_direction = signf(car.lane)
		car.crash_started = run.time
		car.crash_lane = car.lane
		car.crash_z = run.road_z + car.z
		player.scoring.record("jackie_car_spin")
	_take_hit(player, 0.0)
	if health == ROW_SIZE:
		active_row = 1
		_pattern = 2
		_warn_at = run.time + FORMATION_SECONDS + 1.0
		_drop_at = INF
		attack_target_lanes.clear()
		for other in cars:
			_clear_attack(other)
			other.active = other.row == active_row


func _advance_crashes(run) -> void:
	for car in cars:
		if car.crash_progress < 0.0 or car.crash_progress >= 1.0:
			continue
		var previous: float = car.crash_progress
		var progress := clampf((run.time - car.crash_started) / SPIN_SECONDS, 0.0, 1.0)
		car.crash_progress = progress
		car.lane = car.crash_lane + car.crash_direction * 1.7 * progress
		car.z = car.crash_z + 14.0 * progress - run.road_z
		car.yaw = -car.crash_direction * (0.32 + TAU * progress)
		if previous < EXPLODE_PROGRESS and progress >= EXPLODE_PROGRESS:
			run.scoring.record("jackie_car_explosion")


func _set_outro_focus(run) -> void:
	var absolute_z: float = run.road_z + _escape_car.z
	outro_focus = Vector3(Road.road_x(absolute_z) + _escape_car.lane * Road.LANE_WIDTH, 1.4, absolute_z)
