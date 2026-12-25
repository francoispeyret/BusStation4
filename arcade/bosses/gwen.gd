extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const ID := "gwen"
const BIOME := "forest"
const EAGLE := AttackSpell.EAGLE
const SAW := AttackSpell.SAW
const FOLLOW_DISTANCE := 34.0
const ENTRANCE_DISTANCE := 105.0
const SWEEP_REACH := 21.0
const REACH_SECONDS := 0.48
const CUT_SECONDS := 0.72
const TREE_FALL_SECONDS := 1.05
const TREE_SPACING := 28.0
const TREE_HEIGHT := 2.0 * Road.LANE_WIDTH
const FIR_FOOTPRINT := Vector2(1.10, TREE_HEIGHT * 0.5)
const AIM_SECONDS := 1.3
const SWEEP_SECONDS := 0.76
const RETRACT_SECONDS := 0.48
const STUN_SECONDS := 4.0
const SAW_RADIUS := 0.98
const SAW_HEIGHT := 1.46
const SAW_RELEASE := Vector3(0.0, 7.12, -6.15)
const SAW_RELEASE_SECONDS := 0.34
const SAW_FALL_SECONDS := 0.92
const SAW_FALL_ARC := 6.2
const LOG_DROP_SECONDS := 0.65
const LOG_SECONDS := 1.13
const CRASH_AT := 2.24
const FOREST_FALL := 0.52
const OFFSCREEN_AT := 4.77
# Instant du choc et décalage longitudinal du sapin par rapport au tracteur.
const EXIT_TREES := [Vector2(2.24, -2.4), Vector2(2.49, 2.1), Vector2(2.83, -1.5),
	Vector2(3.12, 3.1), Vector2(3.39, -2.7), Vector2(3.69, 1.4), Vector2(4.01, -1.8)]
const CAB_TARGET := Vector3(0.0, 5.38, -1.85)
const CAB_GUARD := Vector3(0.0, 5.60, 0.60)
const TRAILER_PIVOT_Z := 4.05
const LOG_SIZE := Vector3(0.74, 0.68, 2.0 * Hazards.TREE_HALF_LENGTH)
const STOWED_LOG_SCALE := Vector3(2.40, 1.68, 1.13)
const LOG_SLOTS := [
	Vector3(-2.40, 2.03, 3.72), Vector3(-0.80, 2.03, 3.76), Vector3(0.80, 2.03, 3.78),
	Vector3(2.40, 2.03, 3.70), Vector3(-1.60, 2.94, 3.71), Vector3(0.0, 2.94, 3.75),
	Vector3(1.60, 2.94, 3.77), Vector3(-0.80, 3.85, 3.70), Vector3(0.80, 3.85, 3.74),
	Vector3(0.0, 4.76, 3.55),
]
const SUPPLIES := {"repair": 10.0, "shield": 10.0, "bumper": 10.0, "spring": 35.0, "shock_absorber": 35.0}
const ROAD_LOOKAHEAD := 215.0

enum Arm { READY, REACH, CUT, AIM, SWEEP, RETRACT, STUNNED }

var arm := Arm.READY
var arm_extension := 0.0
var saw_target := Vector3.ZERO # Voie, hauteur au-dessus de la route, Z absolu.
var sweep_z := 0.0
var trees: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var crash_progress := 0.0
var blocked_at := -INF
var loose_saw: Dictionary = {}

var _arm_remaining := 0.0
var _follow_distance := FOLLOW_DISTANCE
var _target_tree: Dictionary
var _next_tree_index := 0
var _tree_next := true
var _sweep_depth := 0.0
var _rng := RandomNumberGenerator.new()
var _supply_rng := RandomNumberGenerator.new()
var _next_supply_z := 0.0
var _next_ramp_z := 0.0
var _outro_start := Vector2.ZERO
var _outro_side := 1.0
var _outro_elapsed := 0.0
var _saw_pickup: Dictionary = {}


func _init() -> void:
	id = ID
	title = "Gwen la Bûcheronne"
	speaker = title
	dialogue = "Hey ! Reste pas là ! Je suis en pleine intervention !"
	biome = BIOME
	instruction = "Ramasse un aigle, puis utilise Pouvoir"
	max_health = LOG_SLOTS.size()
	entrance_progress = 0.0
	entrance_seconds = 6.4
	entrance_cruise_speed = 64.0
	outro_seconds = 6.0


func begin(run) -> void:
	super.begin(run)
	_rng.seed = run.course_seed ^ 0x47a261f5
	_supply_rng.seed = run.course_seed ^ 0x70098c42
	z = ENTRANCE_DISTANCE + run.course_z() - run.road_z
	_next_tree_index = ceili(run.course_z() / TREE_SPACING)
	_extend_forest(run)


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var approach := 1.0 - pow(1.0 - entrance_progress, 1.45)
	z = lerpf(ENTRANCE_DISTANCE, FOLLOW_DISTANCE, approach) + run.course_z() - run.road_z
	_extend_forest(run)


func begin_combat(run) -> void:
	_arm_remaining = 1.1
	_next_supply_z = run.road_z + 43.0
	_next_ramp_z = run.road_z + 82.0


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	var desired := FOLLOW_DISTANCE
	if arm in [Arm.AIM, Arm.SWEEP]:
		var leading_depth := _sweep_depth
		for player in run.contact_drivers():
			leading_depth = maxf(leading_depth, player.depth_offset)
		desired = SWEEP_REACH + leading_depth
	_follow_distance = move_toward(_follow_distance, desired, 19.0 * dt)
	z = _follow_distance + run.course_z() - run.road_z
	_extend_forest(run)
	_advance_road_debris(run, dt)
	_arm_remaining -= dt
	if _arm_remaining <= 0.00001:
		_next_arm_phase(run)
	_update_arm(run)
	if arm == Arm.SWEEP:
		_check_saw_contact(run)


func _next_arm_phase(run) -> void:
	match arm:
		Arm.READY:
			if _tree_next and _reach_tree(run):
				_tree_next = false
			else:
				_begin_sweep(run)
				_tree_next = true
		Arm.REACH:
			arm = Arm.CUT
			_arm_remaining = CUT_SECONDS
			run.scoring.record("gwen_cutting")
		Arm.CUT:
			_target_tree.fall = 0.0
			run.scoring.record("gwen_tree_fall")
			_retract()
		Arm.AIM:
			arm = Arm.SWEEP
			_arm_remaining = SWEEP_SECONDS
			attack_warning = 0.0
			run.scoring.record("gwen_sweep")
		Arm.SWEEP:
			_retract()
		Arm.RETRACT, Arm.STUNNED:
			arm = Arm.READY
			_arm_remaining = 0.95


func _reach_tree(run) -> bool:
	var ahead: float = run.road_z + z + run.speed * (REACH_SECONDS + CUT_SECONDS * 0.45) / 3.6
	var closest := 23.0
	for tree in trees:
		var distance := absf(float(tree.z) - ahead)
		if tree.fall < 0.0 and tree.z > run.road_z + 17.0 and distance < closest:
			_target_tree = tree
			closest = distance
	if closest >= 23.0:
		return false
	arm = Arm.REACH
	_arm_remaining = REACH_SECONDS
	return true


func _begin_sweep(run) -> void:
	var target = _next_attack_target(run)
	_sweep_depth = target.depth_offset
	var lane_count: int = mini(run.player_count + 1, run.lanes.size())
	var first := roundi(target.lane_x - float(run.lanes.front()) - (lane_count - 1) * 0.5)
	first = clampi(first, 0, run.lanes.size() - lane_count)
	attack_target_lanes.clear()
	for index in range(first, first + lane_count):
		attack_target_lanes.append(float(run.lanes[index]))
	if target.lane_x < lerpf(attack_target_lanes.front(), attack_target_lanes.back(), 0.5):
		attack_target_lanes.reverse()
	target_lane = target.lane_x
	arm = Arm.AIM
	_arm_remaining = AIM_SECONDS
	run.scoring.record("gwen_sweep_warning")


func _update_arm(run) -> void:
	match arm:
		Arm.READY:
			arm_extension = 0.0
		Arm.REACH, Arm.CUT:
			arm_extension = 1.0 if arm == Arm.CUT else 1.0 - pow(clampf(_arm_remaining / REACH_SECONDS, 0.0, 1.0), 2.5)
			saw_target = Vector3(_target_tree.lane, 0.62, _target_tree.z)
		Arm.AIM, Arm.SWEEP:
			sweep_z = Road.z_at_distance(Road.metres_at_z(run.course_z()) + _sweep_depth)
			var progress := 1.0 - clampf(_arm_remaining / SWEEP_SECONDS, 0.0, 1.0)
			var start: float = attack_target_lanes.front()
			var end: float = attack_target_lanes.back()
			var sweep_lane := lerpf(start, end, smoothstep(0.0, 1.0, progress))
			if arm == Arm.AIM:
				attack_warning = clampf(_arm_remaining / AIM_SECONDS, 0.0, 1.0)
				arm_extension = smoothstep(0.0, 0.67, 1.0 - attack_warning)
				saw_target = Vector3(start, SAW_HEIGHT + 3.2 * smoothstep(0.0, 0.57, attack_warning), sweep_z)
			else:
				arm_extension = 1.0
				saw_target = Vector3(sweep_lane, SAW_HEIGHT, sweep_z)
		Arm.RETRACT, Arm.STUNNED:
			var remaining := _arm_remaining - (STUN_SECONDS - RETRACT_SECONDS) if arm == Arm.STUNNED else _arm_remaining
			arm_extension = smoothstep(0.0, RETRACT_SECONDS, remaining)


func _retract() -> void:
	arm = Arm.RETRACT
	_arm_remaining = RETRACT_SECONDS
	attack_target_lanes.clear()


func _check_saw_contact(run) -> void:
	var saw_x := Road.road_x(saw_target.z) + saw_target.x * Road.LANE_WIDTH
	var road_angle := atan(Road.road_slope(saw_target.z))
	var touched = null
	var nearest := INF
	for player in run.contact_drivers():
		if player.health <= 0.0 or player.jump_height > saw_target.y + SAW_RADIUS or player.active_bonus == "ghost":
			continue
		var dx: float = saw_x - Road.road_x(player.road_z) - player.lane_x * Road.LANE_WIDTH
		var dz: float = saw_target.z - player.road_z
		var distance := Vector2(dx, dz).length_squared()
		if distance < nearest and player._touches(dx * cos(road_angle) - dz * sin(road_angle),
				dx * sin(road_angle) + dz * cos(road_angle), player.world_heading - road_angle, SAW_RADIUS, SAW_RADIUS):
			nearest = distance
			touched = player
	if touched == null:
		return
	arm = Arm.STUNNED
	_arm_remaining = STUN_SECONDS
	attack_target_lanes.clear()
	var travel: float = run.speed * (SAW_RELEASE_SECONDS + SAW_FALL_SECONDS) / 3.6
	var landing_z := Road.z_at_distance(Road.metres_at_z(touched.road_z) + travel + 4.0)
	loose_saw = {"age": 0.0, "to_lane": touched.lane_x, "to_z": landing_z, "player": touched.player_index}
	touched.scoring.record("gwen_saw_contact")
	touched.damage.hit_boss_projectile(0.50, "gwen_saw_hit")


static func saw_drop_pose(saw: Dictionary) -> Vector4:
	var progress := clampf((float(saw.age) - SAW_RELEASE_SECONDS) / SAW_FALL_SECONDS, 0.0, 1.0)
	var origin: Vector3 = saw.origin
	var height := lerpf(origin.y, 0.16, progress) + 4.0 * SAW_FALL_ARC * progress * (1.0 - progress)
	return Vector4(lerpf(origin.x, saw.to_lane, progress), height, lerpf(origin.z, saw.to_z, progress), progress)


func attack_spell_targets(_run, kind: String) -> Array[Dictionary]:
	var aim := CAB_GUARD if kind == SAW and arm == Arm.READY else CAB_TARGET
	return [_spell_target(0, lane, z - aim.z, aim.y, Vector2(3.23, 2.20))]


func receive_attack_spell(run, player, kind: String, target_id: int) -> bool:
	if not active or invulnerability > 0.0:
		return false
	if kind == SAW and arm == Arm.READY:
		blocked_at = run.time
		player.scoring.record("gwen_saw_blocked")
		return false
	_drop_log(run, run.road_z + z)
	return super.receive_attack_spell(run, player, kind, target_id)


func _extend_forest(run) -> void:
	while _next_tree_index * TREE_SPACING < run.course_z() + 235.0:
		var index := _next_tree_index
		_next_tree_index += 1
		var absolute_z := index * TREE_SPACING + 8.0
		var side := 1.0 if index % 2 == 0 else -1.0
		var offset: float = run.drivable_half_width + (2.1 if index % 4 < 2 else 4.8)
		trees.append({"id": index, "z": absolute_z, "lane": side * offset / Road.LANE_WIDTH,
			"road_lane": side * (run.road_half_width / Road.LANE_WIDTH - 1.0),
			"variant": posmod(index, Hazards.FIR_VARIANTS), "fall": -1.0, "landed": false})
	while not trees.is_empty() and trees.front().z < run.course_z() - 44.0:
		trees.pop_front()


func _drop_log(run, absolute_z: float) -> void:
	var slot: Vector3 = LOG_SLOTS[health - 1]
	var from_z := absolute_z - TRAILER_PIVOT_Z - slot.z
	var yaws := Hazards.TREE_YAWS
	drops.append({"age": 0.0, "from_z": from_z, "to_z": from_z + run.speed * 0.18 / 3.6,
		"from_height": slot.y - 0.33, "from_lane": lane + slot.x / Road.LANE_WIDTH,
		"to_lane": float(run.lanes[_rng.randi_range(0, run.lanes.size() - 1)]),
		"yaw": yaws[_rng.randi() % yaws.size()] * (1.0 if _rng.randi() % 2 == 0 else -1.0)})


static func log_pose(drop: Dictionary) -> Vector4:
	var landing := clampf(float(drop.age) / LOG_DROP_SECONDS, 0.0, 1.0)
	var bounce := clampf((float(drop.age) - LOG_DROP_SECONDS) / (LOG_SECONDS - LOG_DROP_SECONDS), 0.0, 1.0)
	var height := float(drop.from_height) * (1.0 - landing * landing)
	height += 0.22 * absf(sin(2.0 * PI * bounce)) * (1.0 - bounce)
	return Vector4(lerpf(drop.from_lane, drop.to_lane, smoothstep(0.0, 1.0, landing)), height,
		lerpf(drop.from_z, drop.to_z, landing), float(drop.yaw) * smoothstep(0.0, 1.0, landing))


func _advance_road_debris(run, dt: float) -> void:
	for tree in trees:
		if tree.fall >= 0.0 and not tree.landed:
			tree.fall += dt
	for drop in drops:
		drop.age += dt
	if loose_saw.is_empty():
		return
	loose_saw.age += dt
	if loose_saw.age < SAW_RELEASE_SECONDS:
		return
	if not loose_saw.has("origin"):
		var nose_z := Road.z_at_distance(Road.metres_at_z(run.road_z + z) - SAW_RELEASE.z)
		loose_saw.origin = Vector3(lane, SAW_RELEASE.y, nose_z)
		loose_saw.to_z = minf(loose_saw.to_z, nose_z - 4.0)
	if loose_saw.age < SAW_RELEASE_SECONDS + SAW_FALL_SECONDS:
		return
	if active:
		for player in run.contact_drivers():
			if player.player_index == loose_saw.player and player.health > 0.0:
				if player.store_spell(SAW):
					player.scoring.record(SAW)
				else:
					_saw_pickup = {"lane": loose_saw.to_lane, "z": maxf(loose_saw.to_z, player.road_z + 2.0),
						"owner": player.player_index}
				break
	loose_saw.clear()


func fill_road(run) -> void:
	# Les deux positions de ravitaillement sont fixées à la fin du dialogue.
	if run.phase != "driving":
		return
	if not _saw_pickup.is_empty():
		run.spawns.add_object(_saw_pickup.lane, _saw_pickup.z - run.road_z, SAW, {"spell_owner": _saw_pickup.owner})
		_saw_pickup.clear()
	for tree in trees:
		if tree.fall >= TREE_FALL_SECONDS and not tree.landed:
			tree.landed = true
			var yaw := -signf(tree.lane) * PI * 0.5
			run.spawns.add_object(tree.road_lane, tree.z - run.road_z, "fallen_fir",
				{"variant": tree.variant, "yaw": yaw, "footprint": FIR_FOOTPRINT})
			var pickup_z: float = tree.z + _rng.randf_range(8.5, 12.5) * (1.0 if _rng.randi() % 2 == 0 else -1.0)
			if pickup_z < run.road_z + 4.5:
				pickup_z = tree.z + 10.5
			var pickup_lane: float = run.lanes[_rng.randi_range(0, run.lanes.size() - 1)]
			run.spawns.add_object(pickup_lane, pickup_z - run.road_z, EAGLE)
	for index in range(drops.size() - 1, -1, -1):
		var drop := drops[index]
		if drop.age >= LOG_SECONDS:
			run.spawns.add_object(drop.to_lane, drop.to_z - run.road_z, "tree_trunk", {"yaw": drop.yaw,
				"footprint": Vector2(LOG_SIZE.x, LOG_SIZE.z) * 0.5, "contact_height": LOG_SIZE.y})
			drops.remove_at(index)
	while _next_supply_z - run.road_z < ROAD_LOOKAHEAD:
		var supply_lane: float = run.lanes[_rng.randi_range(0, run.lanes.size() - 1)]
		var pick := _supply_rng.rand_weighted(PackedFloat32Array(SUPPLIES.values()))
		run.spawns.add_object(supply_lane, _next_supply_z - run.road_z, SUPPLIES.keys()[pick])
		_next_supply_z += 61.0 + _rng.randf_range(0.0, 9.0)
	while _next_ramp_z - run.road_z < ROAD_LOOKAHEAD:
		var width_roll := _rng.randi_range(0, 99) if run._road_items else 100
		run.spawns.add_ramp(_next_ramp_z - run.road_z, _rng.randf(), width_roll)
		_next_ramp_z += 104.0 + _rng.randf_range(0.0, 16.0)


func stop_attacks() -> void:
	super.stop_attacks()
	arm = Arm.READY
	arm_extension = 0.0
	if not loose_saw.has("origin"):
		loose_saw.clear()


func begin_outro(run) -> void:
	_outro_start = Vector2(lane, run.road_z + z)
	_outro_side = signf(_target_tree.get("lane", 1.0))
	# Le dernier billon est projeté sur le talus, hors de la zone de conduite.
	if not drops.is_empty():
		drops.back().to_lane = _outro_side * (run.drivable_half_width + 4.5) / Road.LANE_WIDTH
	# Les sapins déjà sciés sont retirés avec les obstacles du combat.
	for tree in trees:
		if tree.fall >= 0.0:
			tree.landed = true
			continue
		var x: float = Road.road_x(tree.z) + tree.lane * Road.LANE_WIDTH
		var hit := tree_contact(run, x, tree.z)
		if hit < INF:
			tree.impact = hit
	# Répartir quelques sapins sur la trajectoire, même dans une clairière.
	for i in EXIT_TREES.size():
		var marker: Vector2 = EXIT_TREES[i]
		var point := exit_path(run, marker.x)
		var tree_z := point.y + marker.y
		var tree_lane := (point.x + _outro_side * 4.8 - Road.road_x(tree_z)) / Road.LANE_WIDTH
		trees.append({"id": -1 - i, "z": tree_z, "lane": tree_lane, "road_lane": tree_lane,
			"variant": i % Hazards.FIR_VARIANTS, "fall": -1.0, "landed": false, "impact": marker.x})
	scenery_end_z = _outro_start.y + 92.0
	advance_outro(run, 0.0)


# X et Z absolus. La direction passe progressivement de la route à la pente.
func exit_path(run, elapsed: float) -> Vector2:
	var turn := clampf(elapsed / CRASH_AT, 0.0, 1.0)
	var into := maxf(0.0, elapsed - CRASH_AT)
	var edge: float = run.drivable_half_width + 0.65
	var offset := lerpf(_outro_start.x * Road.LANE_WIDTH, _outro_side * edge, pow(turn, 2.8))
	offset += _outro_side * into * (2.8 * edge / CRASH_AT + 4.6 * into)
	var advance := 45.0 * turn - 13.0 * turn * turn
	# Prolonger la courbe au-delà de la crête pour franchir aussi le bord
	# du cadre fixe des animations réduites sur les grandes courbes.
	var bend := into / 1.65
	var absolute_z := _outro_start.y + advance + 7.0 * bend * (2.0 - bend)
	return Vector2(Road.road_x(absolute_z) + offset, absolute_z)


# Premier passage des chenilles au pied du tronc, indépendant des images affichées.
func tree_contact(run, x: float, tree_z: float) -> float:
	var offset := (x - Road.road_x(tree_z)) * _outro_side
	if offset < run.drivable_half_width or absf(tree_z - (_outro_start.y + 32.0)) > 15.0:
		return INF
	const STEP := 0.05
	const REACH := 7.65 # Demi-diagonale du tracteur, y compris les coins du châssis.
	for i in range(floori(1.6 / STEP), ceili(OFFSCREEN_AT / STEP)):
		var elapsed := i * STEP
		if exit_path(run, elapsed).distance_squared_to(Vector2(x, tree_z)) <= REACH * REACH:
			return elapsed
	return INF


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	_advance_road_debris(run, elapsed - _outro_elapsed)
	var point := exit_path(run, elapsed)
	lane = (point.x - Road.road_x(point.y)) / Road.LANE_WIDTH
	z = point.y - run.road_z
	crash_progress = smoothstep(CRASH_AT, CRASH_AT + 0.54, elapsed)
	if elapsed >= CRASH_AT and _outro_elapsed < CRASH_AT:
		run.scoring.record("gwen_crash")
	for index in [2, 4, 6]:
		var strike: float = EXIT_TREES[index].x
		if _outro_elapsed < strike and elapsed >= strike:
			run.scoring.record("gwen_tree_fall")
	_outro_elapsed = elapsed
	outro_focus = Vector3(point.x, 4.1, point.y)
