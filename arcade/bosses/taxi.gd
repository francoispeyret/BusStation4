extends "res://arcade/bosses/encounter.gd"
## Les tirs gardent les voies annoncées. Certaines attaques sont renforcées par le bouclier.

const City := preload("res://view/biomes/city_layout.gd")
const Lots := preload("res://view/biomes/city_lots.gd")
const Road := preload("res://arcade/road.gd")
const BIOME := "city"
const BICYCLE := "boss_bicycle"
const BIKE_SECONDS := 0.70
const HOTDOG_SECONDS := 1.25
const HOTDOG_HALF_WIDTH := Road.LANE_WIDTH * 0.5
const HOTDOG_END_Z := -5.0
const ATTACK_INTERVAL := 5.20
const WARNING_SECONDS := 0.82
const TRUNK_LEAD := 2.0
const TRUNK_CLOSED := 0.80
const RECOVERY_SECONDS := 6.0
const BARRAGE_CHANCE := 0.72
const ENTRANCE_DRIFT_AT := 8.55
const ENTRANCE_SECONDS := ENTRANCE_DRIFT_AT + 2.25
const LAUGH_AT := ENTRANCE_DRIFT_AT + 0.40
const CRASH_AT := 1.60
const COLLAPSE_SECONDS := 3.0
const SCREAM_AT := 0.72
const SECONDARY_BLASTS := [0.36, 0.81, 1.34]
const TAXI_DISTANCE := 34.0
const TAXI_REAR_OFFSET := 5.1
const TAXI_TRUNK_HEIGHT := 2.75
const SHIELD_REAR_OFFSET := 8.5
const SHIELD_HEIGHT := 3.1
const MARK_SPACING := 110.0
const MARK_LANES := [0.0, -1.0, 0.0, 1.0, 1.0, 0.0, -1.0, -1.0, 1.0, 0.0]
const OBJECTS_AHEAD := 210.0

var crash_side := 1.0
var crash_z := 0.0
var crash_start_z := 0.0
var crash_progress := 0.0
var crash_lot: Lots.CrashLot
var crash_path := PackedVector2Array()
var attack_target_offset_z := 0.0

var _combat_started_at := 0.0
var _next_attack := INF
var _launch_at := -1.0
var _next_mark := 0.0
var _wave := 0
var _projectile_id := 0
var _outro_elapsed := 0.0
var _attack_rng := RandomNumberGenerator.new()
var _last_hotdog_contact: Dictionary[int, float] = {}


func _init() -> void:
	id = "nyc_taxi"
	title = "Taxi new-yorkais"
	speaker = "Malik"
	dialogue = "Moi, c’est Malik. Ce boulevard est à moi. Montre-moi ce que ton bus a dans le ventre !"
	biome = BIOME
	instruction = "Passe sur les vélos blancs"
	max_health = 10
	attack_spell_recovery = RECOVERY_SECONDS
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = CRASH_AT + COLLAPSE_SECONDS
	z = TAXI_DISTANCE
	pickup_footprints[BICYCLE] = Vector2(0.55, 0.90)


func begin(run) -> void:
	super.begin(run)
	_attack_rng.seed = run.course_seed ^ 0x7a5849


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	if previous < ENTRANCE_DRIFT_AT and elapsed >= ENTRANCE_DRIFT_AT:
		run.scoring.record("boss_drift")
	if previous < LAUGH_AT and elapsed >= LAUGH_AT:
		run.scoring.record("boss_laugh")


func begin_combat(run) -> void:
	_combat_started_at = run.time
	_next_attack = run.time + 2.2
	_next_mark = run.road_z + 51.0


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	z = TAXI_DISTANCE + 2.0 * sin((run.time - _combat_started_at) * 0.57)
	_advance_projectiles(run)
	if active and run.health > 0.0:
		var phase := hotdog_time(run.time)
		if phase - dt < -TRUNK_LEAD and phase >= -TRUNK_LEAD:
			run.scoring.record("taxi_trunk_open")
		if phase - dt < TRUNK_CLOSED and phase >= TRUNK_CLOSED:
			run.scoring.record("taxi_trunk_close")
		_advance_attack(run)


func stop_attacks() -> void:
	super.stop_attacks()
	_next_attack = INF
	_launch_at = -1.0


# Temps signé autour du tir. Anticiper le geste sans tirer la cible au sort plus tôt.
func hotdog_time(time: float) -> float:
	if _launch_at >= 0.0:
		return time - _launch_at
	if not is_finite(_next_attack):
		return -INF
	# La fermeture doit se terminer même si un bus avancé en coop intercepte le tir tôt.
	var next_fire := _next_attack + WARNING_SECONDS
	var last_fire := next_fire - ATTACK_INTERVAL
	if last_fire > _combat_started_at and time < last_fire + HOTDOG_SECONDS:
		return maxf(0.0, time - last_fire)
	return time - next_fire


func rebase(delta: float) -> void:
	super.rebase(delta)
	attack_target_offset_z += delta
	for shot in projectiles:
		if shot.has("target_z"):
			shot.target_z += delta


func begin_outro(run) -> void:
	crash_start_z = run.road_z + run.boss_relative_z(z)
	var tangent_x: float = Road.road_x(run.road_z) + 56.0 * Road.road_slope(run.road_z)
	var ideal_z: float = run.road_z + 56.0
	var preferred_side := -1 if Road.road_x(ideal_z) > tangent_x else 1
	var best := INF
	var first := floori(crash_start_z / City.BLOCK_LENGTH) * City.BLOCK_LENGTH
	for start in range(first, first + 3 * City.BLOCK_LENGTH, City.BLOCK_LENGTH):
		for lot in Lots.crash_lots(start, run):
			if lot.z < crash_start_z + 9.0:
				continue
			var distance := absf(lot.z - ideal_z) + (0.0 if lot.side == preferred_side else 7.0)
			if distance < best:
				best = distance
				crash_lot = lot
	if not crash_lot:
		# La ville est prolongée par le combat. Ce repli couvre un parcours de débogage modifié.
		crash_lot = Lots.CrashLot.new()
		crash_lot.z = ideal_z
		crash_lot.side = preferred_side
		crash_lot.section_start = floori(ideal_z / City.BLOCK_LENGTH) * City.BLOCK_LENGTH
		crash_lot.row = -1
		crash_lot.face_x = Road.road_x(ideal_z) + preferred_side * (run.drivable_half_width + City.BOULEVARD_SIDEWALK)
		crash_lot.transform = Transform3D(Basis(Vector3.UP, preferred_side * PI * 0.5),
			Vector3(crash_lot.face_x + preferred_side * 6.2, -0.07, 0.0))
	crash_z = crash_lot.z
	crash_side = crash_lot.side
	scenery_end_z = crash_lot.section_start + 2.0 * City.BLOCK_LENGTH
	var departure := Vector2(Road.road_x(crash_start_z) + lane * Road.LANE_WIDTH, crash_start_z)
	var contact := Vector2(crash_lot.face_x - crash_side * 8.25, crash_z - 1.25)
	var span := departure.distance_to(contact)
	var tangent := Vector2(Road.road_slope(crash_start_z), 1.0).normalized()
	var approach := Vector2(0.94 * crash_side, 0.34)
	crash_path = PackedVector2Array([departure, departure + tangent * minf(12.0, span * 0.40),
		contact - approach * minf(9.0, span * 0.36), contact])
	outro_focus = Vector3(departure.x, 3.0, departure.y)

func outro_taxi_pose(elapsed: float) -> Vector3:
	var t := clampf(elapsed / CRASH_AT, 0.0, 1.0)
	var a := crash_path[0].lerp(crash_path[1], t)
	var b := crash_path[1].lerp(crash_path[2], t)
	var c := crash_path[2].lerp(crash_path[3], t)
	var u := a.lerp(b, t)
	var v := b.lerp(c, t)
	var point := u.lerp(v, t)
	var heading := u.direction_to(v)
	point += heading * 1.35 * smoothstep(0.0, 0.20, elapsed - CRASH_AT)
	return Vector3(point.x, atan2(heading.x, heading.y), point.y)


func advance_outro(run, elapsed: float) -> void:
	var previous := _outro_elapsed
	_outro_elapsed = elapsed
	super.advance_outro(run, elapsed)
	crash_progress = 1.0 if exit_progress == 1.0 else clampf((elapsed - CRASH_AT) / COLLAPSE_SECONDS, 0.0, 1.0)
	var taxi := outro_taxi_pose(elapsed)
	var tower := Vector3(crash_lot.face_x, lerpf(5.4, 2.5, crash_progress), crash_z)
	outro_focus = Vector3(taxi.x, 3.0, taxi.z).lerp(tower, smoothstep(0.46, 1.0, elapsed / CRASH_AT))
	if previous < SCREAM_AT and elapsed >= SCREAM_AT:
		run.scoring.record("boss_scream")
	if previous < CRASH_AT and elapsed >= CRASH_AT:
		run.scoring.record("boss_crash")
	for offset: float in SECONDARY_BLASTS:
		if previous < CRASH_AT + offset and elapsed >= CRASH_AT + offset:
			run.scoring.record("boss_explosion")


func fill_road(run) -> void:
	if run.phase != "driving":
		return
	while _next_mark - run.road_z < OBJECTS_AHEAD:
		var mark_lane: float = MARK_LANES[_wave % MARK_LANES.size()]
		var mark_z: float = _next_mark - run.road_z
		var block := floori(_next_mark / City.BLOCK_LENGTH) * City.BLOCK_LENGTH
		var paint_offset := _next_mark - block
		var crossing_end := City.CROSSWALK_FAR + City.CROSSWALK_LENGTH
		if paint_offset >= City.CROSSWALK_NEAR - 2.0 and paint_offset <= crossing_end + 2.0 \
				and City.has_crossing(block, run):
			mark_z += crossing_end + 4.0 - paint_offset
		run.spawns.add_object(mark_lane, mark_z, BICYCLE)
		if _wave % 2 == 0:
			var pothole_lane := -mark_lane if mark_lane != 0.0 else float(1 - _wave % 4)
			run.spawns.add_object(pothole_lane, mark_z + 33.0, "pothole")
		if _wave % 3 == 1:
			run.spawns.add_object(float(_wave % 2) * 2.0 - 1.0, mark_z + 52.0, "ramp")
		_next_mark += MARK_SPACING
		_wave += 1


func collect(kind: String, run) -> void:
	if not active or entrance_progress < 1.0 or kind != BICYCLE:
		return
	_add_projectile("bicycle", run.time, run.lane_x, 2.5 - run.boss_relative_z(0.0), 1.7 + run.jump_height)
	run.scoring.record(BICYCLE)


func _add_projectile(kind: String, time: float, from_lane: float, from_z: float, height: float) -> void:
	_projectile_id += 1
	projectiles.append({"id": _projectile_id, "kind": kind, "lane": from_lane, "z": from_z, "height": height,
		"progress": 0.0, "launched_at": time, "from_lane": from_lane, "from_z": from_z, "from_height": height})


func _advance_attack(run) -> void:
	if _launch_at >= 0.0:
		attack_warning = maxf(0.0, _launch_at - run.time)
		if attack_warning == 0.0:
			var barrage := invulnerability > 0.0 and attack_target_lanes.size() > 1
			if not barrage:
				attack_target_lanes.resize(1)
			for aim: float in attack_target_lanes:
				var from_lane := clampf(0.65 * aim, -1.4, 1.4) if barrage else lane
				_add_projectile("hotdog", run.time, from_lane, z - TAXI_REAR_OFFSET, TAXI_TRUNK_HEIGHT)
				projectiles.back().target_lane = aim
				projectiles.back().target_z = HOTDOG_END_Z + attack_target_offset_z
			attack_target_lanes.clear()
			_launch_at = -1.0
			_next_attack = run.time + ATTACK_INTERVAL - WARNING_SECONDS
			run.scoring.record("boss_barrage" if barrage else "boss_attack")
	elif run.time >= _next_attack:
		var target = _next_attack_target(run)
		target_lane = target.lane_x
		attack_target_offset_z = -target.boss_relative_z(0.0)
		attack_target_lanes.assign([target_lane])
		if invulnerability > WARNING_SECONDS + 0.025 and _attack_rng.randf() < BARRAGE_CHANCE:
			_choose_barrage_lanes()
		attack_warning = WARNING_SECONDS
		_launch_at = run.time + WARNING_SECONDS


func _choose_barrage_lanes() -> void:
	var inside := absf(target_lane) < 0.5
	var side := (-1.0 if _attack_rng.randf() < 0.5 else 1.0) if inside else signf(target_lane)
	# Menacer un côté de la chaussée et laisser le côté opposé ouvert.
	attack_target_lanes.append(side if inside else 0.0)
	if absf(target_lane - 2.0 * side) >= 0.75 and _attack_rng.randf() < 0.55:
		attack_target_lanes.append(2.0 * side)


func _advance_projectiles(run) -> void:
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var bicycle: bool = shot.kind == "bicycle"
		var flight := BIKE_SECONDS if bicycle else HOTDOG_SECONDS
		var u := clampf((run.time - shot.launched_at) / flight, 0.0, 1.0)
		shot.progress = u
		if bicycle:
			var shield := invulnerability > flight * (1.0 - u)
			var aim := 0.0 if shield else clampf(shot.from_lane, -1.65, 1.65)
			var rear := SHIELD_REAR_OFFSET if shield else TAXI_REAR_OFFSET
			var height := SHIELD_HEIGHT if shield else TAXI_TRUNK_HEIGHT
			shot.lane = lerpf(shot.from_lane, aim, smoothstep(0.0, 1.0, u))
			shot.z = lerpf(shot.from_z, z - rear, u)
			shot.height = lerpf(shot.from_height, height, u) + 2.6 * sin(PI * u)
			if u >= 1.0:
				projectiles.remove_at(index)
				_take_hit(run, RECOVERY_SECONDS)
				if not active:
					return
		else:
			shot.lane = lerpf(shot.from_lane, shot.target_lane, smoothstep(0.0, 0.85, u))
			shot.z = lerpf(shot.from_z, shot.get("target_z", HOTDOG_END_Z), u)
			shot.height = lerpf(shot.from_height, 0.85, u) + 1.45 * sin(PI * u)
			var impacted := []
			for player in run.contact_drivers():
				if _touches_bus(shot, player):
					impacted.append(player)
			if not impacted.is_empty() or u >= 1.0:
				projectiles.remove_at(index)
			for player in impacted:
				if _last_hotdog_contact.get(player.player_index, -INF) != shot.launched_at:
					_last_hotdog_contact[player.player_index] = shot.launched_at
					player.damage.hit_boss_projectile()
			if run.health == 0.0:
				return


func _touches_bus(shot: Dictionary, run) -> bool:
	var relative_z: float = run.boss_relative_z(shot.z)
	if absf(relative_z) > 4.5 or shot.height + 0.30 < run.jump_height:
		return false
	var ahead: float = run.road_z + relative_z
	var road_angle := atan(Road.road_slope(ahead))
	var dx: float = Road.road_x(ahead) - Road.road_x(run.road_z) + (shot.lane - run.lane_x) * Road.LANE_WIDTH
	return run._touches(dx * cos(road_angle) - relative_z * sin(road_angle),
		dx * sin(road_angle) + relative_z * cos(road_angle), run.world_heading - road_angle, HOTDOG_HALF_WIDTH, 0.46)
