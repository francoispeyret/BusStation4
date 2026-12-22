extends RefCounted
## Trajectoires exprimées dans le repère de la chaussée, en mètres.

const Road := preload("res://arcade/road.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const SAW := "gwen_saw"
const EAGLE := "gwen_eagle"
const BALL := "surfer_ball"
const BALL_BOUNCES := 3
const BALL_SECONDS := 2.1
const BALL_RADIUS := 0.76
const SAW_SECONDS := 2.4
const EAGLE_SECONDS := 3.0
const SAW_RADIUS := 0.80
const SAW_HEIGHT := 0.82
const EAGLE_REACH := 200.0
const EAGLE_CONE_SLOPE := tan(deg_to_rad(20.0))
const DAMAGING_OBSTACLES := ["barrier", "pothole", "rockfall", "jackie_hotdog"]
const LIGHT_OBSTACLES := ["cone", "oil", "oil_spill", "stop_sign", "hypnosis"]

enum Group { OBSTACLE, TRAFFIC, BOSS }
enum Priority { IGNORE, SIDE, DIRECT, BOSS }

class Target:
	var group: Group
	var item: Dictionary
	var point: Vector3
	var footprint: Vector2

var kind: String
var position := Vector3.ZERO
var direction := Vector3.BACK
var age := 0.0
var finished := false
var progress: float:
	get: return age / _duration

var _origin := 0.0
var _speed := 0.0
var _side := 1.0
var _duration := 0.0
var _launch_height := 1.40


func _init(type: String, player) -> void:
	kind = type
	_origin = Road.metres_at_z(player.road_z)
	_launch_height += player.jump_height
	position = Vector3(player.lane_x * Road.LANE_WIDTH, _launch_height, player.BUS_HALF_LENGTH + 0.40)
	if kind == BALL:
		_duration = BALL_SECONDS
		_speed = maxf(40.0, player.speed / 3.6 + 25.0)
	elif kind == SAW:
		_duration = SAW_SECONDS
		_speed = maxf(48.0, player.speed / 3.6 + 25.0)
		var edge: float = player.road_half_width - SAW_RADIUS
		position.x = clampf(position.x, -edge, edge)
		_side = -1.0 if player.steer < -0.05 else 1.0
		if absf(position.x) == edge:
			_side = -signf(position.x)
		direction = Vector3(_side, 0.0, 1.0).normalized()
	else:
		_duration = EAGLE_SECONDS
		_speed = maxf(82.0, player.speed / 3.6 + 48.0)


func absolute_z() -> float:
	return Road.z_at_distance(_origin + position.z)


func advance(world, player, dt: float) -> void:
	var elapsed := minf(dt, _duration - age)
	var previous := age
	age += elapsed
	if kind == BALL:
		_advance_ball(world, player, previous)
	elif kind == SAW:
		_advance_saw(world, player, elapsed)
	else:
		_advance_eagle(world, player, elapsed)
	finished = finished or age >= _duration


func _advance_ball(world, player, previous: float) -> void:
	# La voie reste celle du lancer. Les trois arcs diminuent à chaque rebond.
	var phase := progress * BALL_BOUNCES
	var index := mini(floori(phase), BALL_BOUNCES - 1)
	var t := phase - index
	var start_height := _launch_height if index == 0 else BALL_RADIUS
	position.y = lerpf(start_height, BALL_RADIUS, t) + 4.0 * (2.5 - 0.6 * index) * t * (1.0 - t)
	var travel := _speed * (age - previous)
	# Balayer toute la distance parcourue dans le sous-pas, sur une voie de large.
	for target in _targets(world, travel + 9.0):
		if absf(target.point.x - position.x) >= Road.LANE_WIDTH * 0.5:
			continue
		var gap := target.point.z - position.z
		var reach := target.footprint.y + BALL_RADIUS
		if gap >= -reach and gap <= travel + reach:
			_strike(world, player, target)
	position.z += travel
	if floori(phase) > floori(previous / _duration * BALL_BOUNCES):
		player._event("surfer_ball_land")


func _advance_saw(world, player, dt: float) -> void:
	var edge: float = world.road_half_width - SAW_RADIUS
	var targets := _targets(world, 12.0 + _speed * dt)
	position.y = move_toward(position.y, SAW_HEIGHT, 16.0 * dt)
	while dt > 0.000001 and not finished:
		var wall := _side * edge
		var until_wall := maxf(0.0, absf(wall - position.x) / _speed)
		var step := minf(dt, until_wall)
		var next := position + Vector3(_side, 0.0, 1.0) * (_speed * step)
		_saw_segment(world, player, targets, next)
		dt -= step
		if not finished and until_wall <= step:
			position.x = wall
			_side = -_side
			direction = Vector3(_side, 0.0, 1.0).normalized()
			_burst(player, position + Vector3(-_side * SAW_RADIUS, 0.0, 0.0), 0.32)
			player._event("spell_saw_ricochet")


func _saw_segment(world, player, targets: Array[Target], next: Vector3) -> void:
	var start := Vector2(position.x, position.z)
	var end := Vector2(next.x, next.z)
	var impact_at := INF
	var boss_hit: Target
	for target in targets:
		if target.group != Group.BOSS or position.y < float(target.item.get("min_saw_height", 0.0)):
			continue
		var fraction := _intersect(start, end, target)
		if fraction < impact_at:
			impact_at = fraction
			boss_hit = target
	for target in targets:
		if target.group == Group.BOSS or not _available(target):
			continue
		var fraction := _intersect(start, end, target)
		if fraction < INF and fraction <= impact_at:
			_strike(world, player, target)
	if boss_hit != null:
		position = position.lerp(next, impact_at)
		_strike(world, player, boss_hit)
		finished = true
	else:
		position = next


static func _intersect(start: Vector2, end: Vector2, target: Target) -> float:
	var pivot := Vector2(target.point.x, target.point.z)
	var yaw: float = target.item.get("yaw", 0.0)
	var local := (start - pivot).rotated(yaw)
	var delta := (end - start).rotated(yaw)
	var enter := 0.0
	var leave := 1.0
	for axis in 2:
		var limit := target.footprint[axis] + SAW_RADIUS
		if is_zero_approx(delta[axis]):
			if absf(local[axis]) > limit:
				return INF
		else:
			var a := (-limit - local[axis]) / delta[axis]
			var b := (limit - local[axis]) / delta[axis]
			enter = maxf(enter, minf(a, b))
			leave = minf(leave, maxf(a, b))
			if enter > leave:
				return INF
	return enter


func _advance_eagle(world, player, dt: float) -> void:
	var target := _seek(player, _targets(world, EAGLE_REACH))
	var goal := position + Vector3(0.0, 0.0, 100.0)
	goal.y = 4.0
	if target != null:
		goal = target.point
		var gap := Vector2(goal.x - position.x, goal.z - position.z).length()
		goal.y += 3.4 * smoothstep(0.0, 18.0, gap)
	var next := position.move_toward(goal, _speed * dt)
	if not next.is_equal_approx(position):
		direction = (next - position).normalized()
	position = next
	if target != null and position.distance_squared_to(target.point) <= 1.0:
		_strike(world, player, target)
		finished = true


func _seek(player, targets: Array[Target]) -> Target:
	var front_z: float = Road.metres_at_z(player.road_z) - _origin + player.BUS_HALF_LENGTH
	var best: Target
	var distance := INF
	var priority := Priority.IGNORE
	for target in targets:
		var gap := position.distance_squared_to(target.point)
		if target.point.z < position.z - 1.0 or gap > EAGLE_REACH * EAGLE_REACH:
			continue
		var rank := _eagle_priority(player, front_z, target)
		if rank == Priority.IGNORE:
			continue
		if rank > priority or rank == priority and gap < distance:
			best = target
			distance = gap
			priority = rank
	return best


static func _eagle_priority(player, front_z: float, target: Target) -> Priority:
	if target.group == Group.BOSS:
		return Priority.BOSS
	var ahead := target.point.z - front_z
	if ahead <= 0.0 or (target.group == Group.OBSTACLE and player.has_passed_object(target.item)):
		return Priority.IGNORE
	# Le cône part de l’avant du bus lanceur et suit la chaussée, même en coop.
	var yaw: float = target.item.get("yaw", 0.0)
	var half_span := target.footprint.x * absf(cos(yaw)) + target.footprint.y * absf(sin(yaw))
	var offset := absf(target.point.x - player.lane_x * Road.LANE_WIDTH)
	var clearance: float = offset - player.BUS_HALF_WIDTH - half_span
	if clearance <= 0.0:
		return Priority.DIRECT
	return Priority.SIDE if clearance <= ahead * EAGLE_CONE_SLOPE else Priority.IGNORE


func _targets(world, reach: float) -> Array[Target]:
	var result: Array[Target] = []
	var start: float = absolute_z() - world.road_z
	for object: Dictionary in world.objects:
		if object.get("collected", false) or object.has("impact") or object.z < start - 9.0 or object.z > start + reach:
			continue
		var type: String = object.type
		var definition: Dictionary = Hazards.DEFINITIONS.get(type, {})
		if type in DAMAGING_OBSTACLES or (kind != EAGLE and type in LIGHT_OBSTACLES):
			var dims: Array = world.FOOTPRINTS[type]
			result.append(_target(world, Group.OBSTACLE, object, Vector2(dims[0], dims[1]), 0.45))
		elif definition.get("damage", 0.0) > 0.0 or (kind != EAGLE and type == Hazards.DELIVERY_BOX):
			var size: Vector2 = object.get("footprint", definition.footprint)
			var height: float = object.get("contact_height", definition.height)
			result.append(_target(world, Group.OBSTACLE, object, size, height * 0.55))
	var ignored: Array = world.Traffic.BUMPERS if kind == EAGLE else world.Traffic.HEAVY_VEHICLES
	for vehicle: Dictionary in world.traffic:
		if kind == BALL and vehicle.type in world.Traffic.BUMPERS:
			continue
		if vehicle.type in ignored or vehicle.has("impact") \
				or vehicle.z < start - 8.0 or vehicle.z > start + reach:
			continue
		var size: Vector3 = world.Traffic.SIZES.get(vehicle.type, world.Traffic.SIZES.car)
		result.append(_target(world, Group.TRAFFIC, vehicle, Vector2(size.x, size.z), size.y * 0.68))
	var boss = world.boss
	if kind != BALL and boss != null and boss.active and (kind == SAW or boss.invulnerability <= 0.0):
		for part: Dictionary in boss.attack_spell_targets(world, kind):
			if part.z >= start - 12.0 and part.z <= start + reach:
				result.append(_target(world, Group.BOSS, part, part.footprint, part.height))
	return result


func _target(world, group: Group, item: Dictionary, size: Vector2, height: float) -> Target:
	var target := Target.new()
	target.group = group
	target.item = item
	target.point = Vector3(item.lane * Road.LANE_WIDTH, height, Road.metres_at_z(world.road_z + item.z) - _origin)
	target.footprint = size
	return target


static func _available(target: Target) -> bool:
	if target.group == Group.TRAFFIC:
		return not target.item.has("impact")
	return not target.item.get("collected", false)


func _strike(world, player, target: Target) -> void:
	var hit := true
	match target.group:
		Group.BOSS:
			hit = world.boss.receive_attack_spell(world, player, kind, target.item.id)
		Group.TRAFFIC:
			var side := signf(target.point.x)
			if is_zero_approx(side):
				side = signf(direction.x) if not is_zero_approx(direction.x) else 1.0
			world._traffic.destroy_car(target.item, side)
		Group.OBSTACLE:
			target.item.collected = true
	_burst(player, target.point, 0.80)
	if hit and kind != BALL:
		player._event("gwen_eagle_hit" if kind == EAGLE else "spell_saw_impact")


func _burst(player, point: Vector3, strength: float) -> void:
	var z := Road.z_at_distance(_origin + point.z)
	player.impacts.append({"type": "spell_sparks", "x": Road.road_x(z) + point.x, "z": z,
		"yaw": atan(Road.road_slope(z)), "height": point.y, "strength": strength,
		"start": player.time, "duration": 0.30})
