extends RefCounted
## L’œuf est un seul objet partagé, du lancer jusqu’à sa collecte.

const Road := preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const Toll := preload("res://arcade/toll.gd")
const HEN := "hen"
const SUPER := "super_hen"
const MEGA := "mega_hen"
const EGG := "easter_egg"
const MEGA_EGG := "mega_egg"
const EGGS := [EGG, MEGA_EGG]
const RANGE_METRES := 30.0
const AIM_RADIUS := 15.0
const SECONDS := 10.0
const COUNT := 20
const INTERVAL := SECONDS / COUNT


static func launch(player, kind: String) -> void:
	var world = player.world_driver()
	var mega := kind == MEGA
	var origin := Road.metres_at_z(player.road_z)
	var aim := origin + RANGE_METRES
	var z := Road.z_at_distance(aim)
	var lanes := _lanes(world, z)
	lanes.sort_custom(func(a, b): return absf(a - player.lane_x) < absf(b - player.lane_x))
	var first_lane := lanes[0]
	var targets: Array[int] = []
	for i in (3 if kind == SUPER else 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(world.course_seed, player.player_index, world.spawns._object_id))
		var lane := first_lane
		var landing := z
		var target := 0
		if mega:
			lane = lanes[rng.randi_range(0, lanes.size() - 1)]
		else:
			var obstacle := _nearest(world, aim, player.lane_x, targets)
			if not obstacle.is_empty():
				target = obstacle.id
				targets.append(target)
				lane = obstacle.lane
				landing = world.road_z + obstacle.z
			elif not lanes.is_empty():
				lane = lanes.front()
			else:
				# Sur deux voies, décaler le troisième œuf pour éviter la superposition.
				landing = Road.z_at_distance(aim + Road.LANE_WIDTH)
			lanes.erase(lane)
		var egg := MEGA_EGG if mega else EGG
		var reward := _reward(world, egg, rng)
		var distance := Road.metres_at_z(landing) - origin
		# Même à 300 km/h, l’œuf doit arriver avant l’avant du bus.
		var duration := minf(0.45, (distance - player.BUS_HALF_LENGTH - 1.0) / (player.speed / 3.6 + 25.0))
		world.spawns.add_object(lane, landing - world.road_z, egg, {
			"egg_reward": reward,
			"flight": {"start": world.time, "duration": duration, "target": target,
				"origin_z": player.road_z, "origin_lane": player.lane_x,
				"origin_height": player.jump_height, "thrower": player.player_index},
		})


static func _lanes(world, z: float) -> Array[float]:
	var median := Median.factor(world, z)
	var fork := Toll.fork(z - world.toll_z_at(z))
	var result: Array[float] = []
	# Une fois le terre-plein ouvert, chaque branche offre deux voies même en solo.
	var indices: Array = world.COOP_LANES if median == 1.0 else world.lanes
	for lane: int in indices:
		if lane != 0 or (median == 0.0 and fork == 0.0):
			result.append(Median.lane(lane, median))
	return result


static func _nearest(world, aim: float, lane: float, targets: Array[int]) -> Dictionary:
	var nearest := {}
	var best := AIM_RADIUS * AIM_RADIUS
	for item: Dictionary in world._objects:
		if item.get("collected", false) or item.has("impact") or item.get("shoulder", false) \
				or item.id in targets or not world.EpicSpell.is_obstacle(world, item):
			continue
		var gap := Road.metres_at_z(world.road_z + item.z) - aim
		var offset: float = (item.lane - lane) * Road.LANE_WIDTH
		var distance := gap * gap + offset * offset
		if distance < best:
			best = distance
			nearest = item
	return nearest


static func _reward(world, egg: String, rng: RandomNumberGenerator) -> String:
	var epic := rng.randi_range(1, 100) <= (25 if egg == MEGA_EGG else 5)
	# Un gain ponctuel ne débloque pas sa fiche. Le GIGA reste réservé aux huit figures.
	var choices: Array = world.EPIC_REWARDS if epic else world.AIRSTYLE_REWARDS.R
	if not epic and world.boss != null:
		choices = choices.duplicate()
		choices.erase("alien")
	return choices[rng.randi_range(0, choices.size() - 1)]


static func land(world, egg: Dictionary) -> void:
	var flight: Dictionary = egg.flight
	egg.erase("flight")
	var z: float = world.road_z + egg.z
	for item: Dictionary in world._objects:
		if flight.target != 0 and item.id != flight.target:
			continue
		if item.get("collected", false) or item.has("impact") or not world.EpicSpell.is_obstacle(world, item):
			continue
		var offset := Vector2((item.lane - egg.lane) * Road.LANE_WIDTH,
			Road.metres_at_z(world.road_z + item.z) - Road.metres_at_z(z))
		var delta := offset.rotated(item.get("yaw", 0.0)).abs() - _footprint(world, item)
		if delta.max(Vector2.ZERO).length_squared() > 0.48 * 0.48:
			continue
		item.collected = true
		world.impacts.append({"type": "spell_sparks", "spell": egg.type, "strength": 0.8,
			"x": Road.road_x(z) + egg.lane * Road.LANE_WIDTH, "z": z, "height": 0.55,
			"yaw": atan(Road.road_slope(z)), "start": world.time, "duration": 0.30})
		world.scoring.record("bike_hit")
		if egg.type == EGG:
			break


static func _footprint(world, item: Dictionary) -> Vector2:
	if item.type == "radar":
		return Vector2(world.radar_half_width(item.get("lane_count", 1)), 0.3)
	if item.type in world.RoadHazards.DEFINITIONS:
		return item.get("footprint", world.RoadHazards.DEFINITIONS[item.type].footprint)
	var size: Array = world.FOOTPRINTS[item.type]
	return Vector2(size[0], size[1])


static func valid(world, egg: Dictionary) -> bool:
	if not egg.get("id") is int or not egg.get("passed") is bool:
		return false
	for key in ["lane", "z"]:
		if not egg.get(key) is float or not is_finite(egg[key]):
			return false
	var reward = egg.get("egg_reward")
	if reward not in world.AIRSTYLE_REWARDS.R and reward not in world.EPIC_REWARDS:
		return false
	if egg.get("pickup_type") != world._pickup_type(reward):
		return false
	if not egg.has("flight"):
		return true
	if not egg.flight is Dictionary:
		return false
	var flight: Dictionary = egg.flight
	for key in ["start", "duration", "origin_z", "origin_lane", "origin_height"]:
		if not flight.get(key) is float or not is_finite(flight[key]):
			return false
	return flight.duration > 0.0 and flight.duration <= 0.45 and flight.get("target") is int \
		and flight.get("thrower") is int and flight.thrower >= 0 and flight.thrower < world.player_count
