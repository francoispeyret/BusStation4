extends RefCounted
## Véhicules mobiles. Les Z sont relatifs au joueur et les vitesses en m/s.
const Road = preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const RoadDensity := preload("res://arcade/road_density.gd")
const RoadHazards := preload("res://arcade/road_hazards.gd")
const Jackie := preload("res://arcade/bosses/jackie.gd")
const CAR_HALF_WIDTH := 0.9
const CAR_HALF_LENGTH := 1.95
const BUS_HALF_WIDTH := 1.16
const BUS_HALF_LENGTH := 3.2
const SWERVE_SECONDS := 0.8
const CENTER_SECONDS := 1.4
const SIGNAL_LEAD_SECONDS := 1.2
const CHANGE_SECONDS := SIGNAL_LEAD_SECONDS + SWERVE_SECONDS
const RETURN_SECONDS := CHANGE_SECONDS + CENTER_SECONDS + SWERVE_SECONDS
const BLINK_PERIOD := 0.6
const WEAVE_START := 60
const WEAVE_FULL := 200
const WEAVE_PAUSE := 0.25
const BLOCKADE_CLEARANCE := 9.0
const BRAKING_DECELERATION := 8.0
const DELIVERY_SPACING := 70.0
const SPAWN_MIN := 140.0
const SPAWN_WINDOW := 40.0
const SPAWN_CLEARANCE := 8.0
const EXTRA_TRAFFIC := [
	"motorcycle", "chopper", "tractor", "convertible", "delivery_van", "work_van", "jackie_car", "garbage_truck",
]
const HEAVY_VEHICLES := ["bus", "garbage_truck"]
const ASSET_HALF_WIDTH := RoadHazards.ASSET_HALF_WIDTH
# Demi-largeur, hauteur franchissable et demi-longueur, en mètres.
const SIZES := {
	"car": Vector3(CAR_HALF_WIDTH, 1.50, CAR_HALF_LENGTH),
	"bus": Vector3(BUS_HALF_WIDTH, 3.05, BUS_HALF_LENGTH),
	"motorcycle": Vector3(0.52, 1.68, 1.14),
	"chopper": Vector3(0.48, 1.62, 1.37),
	"tractor": Vector3(ASSET_HALF_WIDTH, 3.35, 2.45),
	"convertible": Vector3(0.96, 1.24, 2.00),
	"delivery_van": Vector3(1.08, 2.53, 2.46),
	"work_van": Vector3(1.08, 2.60, 2.46),
	"jackie_car": Vector3(ASSET_HALF_WIDTH, 2.18, 2.91),
	"garbage_truck": Vector3(1.23, 2.92, 3.08),
}
const SPEEDS := {
	"car": Vector2(8.0, 14.0), "bus": Vector2(4.2, 7.0),
	"motorcycle": Vector2(17.5, 23.0), "chopper": Vector2(12.5, 16.5),
	"tractor": Vector2(2.4, 4.0), "convertible": Vector2(8.5, 14.8),
	"delivery_van": Vector2(7.5, 11.8), "work_van": Vector2(7.0, 11.0),
	"jackie_car": Vector2(10.0, 15.0), "garbage_truck": Vector2(4.0, 6.8),
}
const BUMPERS := ["motorcycle", "chopper"]
const SCENIC_FAST_VEHICLES := ["car", "convertible", "motorcycle", "chopper"]
const SCENIC_HEADWAY_SECONDS := 1.4
const SCENIC_MIN_GAP := 4.0
const PATTERN_VEHICLES := ["car", "convertible", "work_van"]
const PATTERN_APPROACH := 96.0
const PATTERN_TRAVEL := 32.0
const PATTERN_CLEARANCE := 10.0

var vehicles: Array[Dictionary] = []
# Seul le rendez-vous est absolu. La relève coop recale déjà les véhicules actifs.
var pattern_queue: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _kind_rng := RandomNumberGenerator.new()
var _next_spawn := 0.0
var _serial := 0
var _scenic_spawn_delays: Dictionary[int, float] = {-1: 0.0, 1: 0.0}


func reset(course_seed: int, start_z := 0.0) -> void:
	vehicles.clear()
	pattern_queue.clear()
	_rng.seed = course_seed ^ 0x5ba71c
	_kind_rng.seed = course_seed ^ 0x67d79b32
	_next_spawn = start_z + _rng.randf_range(22, 58)
	_serial = 0
	_scenic_spawn_delays[-1] = 0.0
	_scenic_spawn_delays[1] = 0.0


func add_vehicle(kind: String, direction: int, lane: float, z: float) -> Dictionary:
	var variants := Jackie.ROW_SIZE if kind == "jackie_car" else 3
	var speed_range: Vector2 = SPEEDS.get(kind, SPEEDS.car)
	var vehicle := _spawn_vehicle(kind, direction, lane, z, _rng.randi_range(0, variants - 1),
		_rng.randi_range(0, 7), _rng.randf_range(speed_range.x, speed_range.y))
	if kind == "delivery_van":
		vehicle.delivery_remaining = DELIVERY_SPACING
	if kind == "car" and _rng.randf() < 0.5:
		vehicle.swerve_at = _rng.randf_range(45.0, 85.0)
	return vehicle


func _spawn_vehicle(kind: String, direction: int, lane: float, z: float,
		variant: int, color: int, speed: float) -> Dictionary:
	_serial += 1
	var vehicle := {"id": _serial, "type": kind, "direction": direction, "lane": lane, "z": z,
		"variant": variant, "color_index": color, "speed": speed,
		"home_lane": lane, "swerve_at": -1.0, "swerve_time": -1.0, "indicator": 0,
		"yaw": 0.0, "roll": 0.0, "pitch": 0.0, "height": 0.0}
	vehicles.append(vehicle)
	return vehicle


func plan_pattern_vehicle(lane: float, absolute_z: float, direction: int) -> void:
	pattern_queue.append({"lane": lane, "z": absolute_z, "direction": direction})


func _activate_pattern_traffic(run, leader, drivers: Array) -> void:
	var speed: float = leader.speed / 3.6
	var approach := maxf(PATTERN_APPROACH, speed * 2.0)
	while not pattern_queue.is_empty():
		var plan := pattern_queue[0]
		if plan.z - leader.road_z > approach:
			return
		var front := Road.metres_at_z(leader.road_z)
		var target := Road.metres_at_z(plan.z)
		if target - front < maxf(34.0, speed * 1.4):
			pattern_queue.pop_front() # Ne jamais surgir au dernier moment.
			continue
		if speed <= 0.0:
			return
		var rear := front
		for player in drivers:
			rear = minf(rear, Road.metres_at_z(player.road_z))
		# Viser le milieu des deux bus, même quand le second précède le pilote du monde.
		var duration := (target - (front + rear) * 0.5) / speed
		var roll := hash(Vector3i(run.course_seed, roundi(target * 100.0), int(plan.lane)))
		var kind: String = PATTERN_VEHICLES[roll % PATTERN_VEHICLES.size()]
		var limits: Vector2 = SPEEDS[kind]
		var cruise := lerpf(limits.x, limits.y, float((roll >> 8) & 255) / 255.0)
		# Rester dans la pause de 44 m et limiter le décalage entre les deux rencontres.
		var pace := minf(cruise, minf(speed * 0.36, PATTERN_TRAVEL / duration))
		var start_z := Road.z_at_distance(target - plan.direction * pace * duration)
		if not _pattern_clear(run, plan, start_z, pace, duration, drivers):
			# Dans un motif dense, essayer aussi un départ lent à seulement
			# huit mètres de la rangée, en conservant le même délai d’approche.
			if run.difficulty_at(plan.z) < WEAVE_START:
				return
			pace = minf(pace, 8.0 / duration)
			start_z = Road.z_at_distance(target - plan.direction * pace * duration)
			if not _pattern_clear(run, plan, start_z, pace, duration, drivers):
				return
		var vehicle := _spawn_vehicle(kind, plan.direction, plan.lane, start_z - run.road_z,
			(roll >> 16) % 3, (roll >> 20) & 7, pace)
		vehicle.pattern_z = plan.z
		_plan_pattern_stop(run, vehicle)
		pattern_queue.pop_front()


func _pattern_clear(run, plan: Dictionary, start_z: float, pace: float, duration: float, drivers: Array) -> bool:
	for z: float in [start_z, plan.z]:
		if Road.is_stop_clearway(z) or run.toll_clearway_at(z) or Median.factor(run, z) > 0.0 \
				or run.bonuses.snowplow_at(z, plan.lane) != null:
			return false
	var low := minf(start_z, plan.z) - PATTERN_CLEARANCE
	var high := maxf(start_z, plan.z) + PATTERN_CLEARANCE
	for item in run.objects:
		var z: float = run.road_z + item.z
		if z < low or z > high:
			continue
		if item.get("narrow", false) and absf(z - plan.z) > 0.01:
			return false
		if absf(item.lane - plan.lane) < (item.get("lane_count", 1) + 1) * 0.5:
			return false
	for other in vehicles:
		if other.has("impact"):
			continue
		if absf(other.lane - plan.lane) < 0.85:
			var gap: float = run.road_z + other.z - start_z
			var after: float = gap + (other.direction * other.speed - plan.direction * pace) * duration
			if gap * after <= 0.0 or minf(absf(gap), absf(after)) < PATTERN_CLEARANCE:
				return false
		for player in drivers:
			var meeting := _meeting_z(other, player.road_z - run.road_z, player.speed)
			if absf(run.road_z + meeting - plan.z) < PATTERN_CLEARANCE:
				return false
	return true


# La rangée est déjà entièrement posée. Repérer le prochain obstacle une seule
# fois pour que la voiture puisse freiner si le joueur tarde à la dépasser.
static func _plan_pattern_stop(run, vehicle: Dictionary) -> void:
	var nearest := INF
	for item in run.objects:
		var ahead: float = (run.road_z + item.z - vehicle.pattern_z) * vehicle.direction
		if ahead <= 0.01 or ahead >= nearest or item.has("impact") or item.has("pickup_type"):
			continue
		if item.get("narrow", false) or (item.type not in ["ramp", "radar"]
				and RoadHazards.blocks_lane(item.type) and item.lane == vehicle.lane):
			nearest = ahead
	if nearest < INF:
		vehicle.stop_z = vehicle.pattern_z + vehicle.direction * (nearest - 8.0)


# Les barrages ferment aussi les accotements. Prévenir les véhicules déjà
# présents, puis les nouvelles arrivées dans _try_spawn, sans scruter la route à chaque pas.
func block_road(road_z: float, z: float) -> void:
	for vehicle in vehicles:
		if vehicle.has("impact") or vehicle.has("pattern_z"):
			continue
		var distance: float = (z - vehicle.z) * vehicle.direction
		if distance <= 0.0:
			continue
		var stop: float = road_z + vehicle.z + vehicle.direction * maxf(0.0, distance - BLOCKADE_CLEARANCE)
		if not vehicle.has("stop_z") or (stop - vehicle.stop_z) * vehicle.direction < 0.0:
			vehicle.stop_z = stop


func advance(run, dt: float, travel: float, driving: bool, spawn_traffic := true) -> void:
	var drivers: Array = run.contact_drivers()
	var road_limit: float = run.encounters.road_limit_z()
	var leader = run
	var rear_limit: float = run.course_z() - run.road_z - Road.REAR_VISIBILITY_METRES
	for player in drivers:
		if player == run:
			continue
		if player.road_z > leader.road_z:
			leader = player
		rear_limit = minf(rear_limit, player.course_z() - run.road_z - Road.REAR_VISIBILITY_METRES)
	for index in range(vehicles.size() - 1, -1, -1):
		var vehicle := vehicles[index]
		vehicle.z -= travel
		if run.boss == null and run.toll_clearway_at(run.road_z + vehicle.z):
			vehicles.remove_at(index)
			continue
		if vehicle.has("impact"):
			if vehicle.type in HEAVY_VEHICLES and not vehicle.get("destroyed", false):
				_drive_vehicle(run, vehicle, dt)
			animate_impact(vehicle, dt)
			if vehicle.get("destroyed", false) and vehicle.impact.age >= vehicle.impact.duration:
				vehicles.remove_at(index)
				continue
		else:
			_drive_vehicle(run, vehicle, dt)
		var z: float = run.road_z + vehicle.z
		if z >= road_limit or ((vehicle.has("pattern_z") or vehicle.has("weave")) and Road.is_stop_clearway(z)):
			vehicles.remove_at(index)
			continue
		var plow = run.bonuses.snowplow_at(z, vehicle.lane)
		if plow != null:
			plow.bonuses.record_snowplowed(vehicle, "traffic", run.road_z - plow.road_z)
			vehicles.remove_at(index)
			continue
		for player in drivers:
			var can_touch: bool = driving and player.phase == "driving" and not player.alien_transport_active()
			if not vehicle.has("impact") and can_touch:
				_check_player_contact(player, vehicle, run.road_z - player.road_z)
		if vehicle.z <= rear_limit or vehicle.z > leader.road_z - run.road_z + 245.0:
			vehicles.remove_at(index)
	if not spawn_traffic or not driving or leader.alien_transport_active() or leader.phase != "driving":
		return
	if not pattern_queue.is_empty():
		_activate_pattern_traffic(run, leader, drivers)
	if leader.road_z >= _next_spawn and leader.road_z + SPAWN_MIN < road_limit:
		var percent: int = run.difficulty_at(leader.road_z)
		var gap := RoadDensity.gaps(percent).y * _rng.randf_range(0.72, 1.28)
		_next_spawn = Road.z_at_distance(Road.metres_at_z(leader.road_z) + gap)
		if Road.is_stop_clearway(leader.road_z) or run.toll_clearway_at(leader.road_z):
			return
		var distance := _rng.randf_range(0.0, SPAWN_WINDOW)
		var bus := _rng.randf() < 0.22
		var direction := -1 if bus or _rng.randf() < 0.48 else 1
		var lane := direction
		if run.lanes.size() > 3:
			lane *= _rng.randi_range(1, 2)
		# Les obstacles serrés ne doivent pas faire disparaître la circulation.
		# Chercher plusieurs emplacements, toujours un seul véhicule par tirage.
		var slots := ceili(SPAWN_WINDOW / SPAWN_CLEARANCE)
		var intensity := clampf(inverse_lerp(WEAVE_START, WEAVE_FULL, percent), 0.0, 1.0)
		var attempts := roundi(lerpf(2.0, slots, intensity)) if percent >= WEAVE_START else 1
		if vehicles.is_empty():
			attempts = slots
		for i in attempts:
			var spawn_z: float = leader.road_z + SPAWN_MIN + fmod(distance + i * SPAWN_CLEARANCE, SPAWN_WINDOW)
			if spawn_z >= road_limit:
				continue
			if not _try_spawn(run, drivers, leader.lap, spawn_z, lane, direction, bus):
				continue
			# Seules les voitures ont des clignotants. Un tirage indépendant
			# sélectionne de 30 à 100 % des voitures hors motifs.
			var car := vehicles[-1]
			if percent >= WEAVE_START and car.type == "car" \
					and hash(Vector2i(run.course_seed, car.id)) % 100 < lerpf(30.0, 100.0, intensity):
				car.weave = -signf(car.lane)
				car.swerve_at = -1.0
			break


func _try_spawn(run, drivers: Array, lap: int, spawn_z: float, lane: int, direction: int, bus: bool) -> bool:
	if Road.is_stop_clearway(spawn_z) or run.toll_clearway_at(spawn_z) or Median.factor(run, spawn_z) > 0.0 \
			or run.bonuses.snowplow_at(spawn_z, lane) != null:
		return false
	var ahead: float = spawn_z - run.road_z
	for vehicle in vehicles:
		if absf(vehicle.lane - lane) < 0.85 and absf(vehicle.z - ahead) < 35.0:
			return false
	var biome: String = run.biome_for_lap(Road.lap_at_z(spawn_z))
	var kind := "bus" if bus else _pick_vehicle(lap, biome)
	var size: Vector3 = SIZES[kind]
	var spacing := Road.LANE_WIDTH * cos(atan(Road.road_slope(spawn_z)))
	var to_blockade := INF
	for item in run.objects:
		if item.has("blockade") and (item.z - ahead) * direction > 0.0:
			to_blockade = minf(to_blockade, absf(item.z - ahead))
		if absf(item.z - ahead) >= SPAWN_CLEARANCE:
			continue
		if item.get("narrow", false):
			return false # Ne pas faire apparaître un véhicule dans la seule ouverture.
		var offset := absf(item.lane - lane)
		if RoadHazards.DEFINITIONS.has(item.type):
			var half_span := RoadHazards.lateral_half_span(item.type, item.get("yaw", 0.0))
			if offset * spacing < size.x + half_span:
				return false
		elif offset < (item.get("lane_count", 1) + 1) * 0.5:
			return false
	if to_blockade < BLOCKADE_CLEARANCE:
		return false
	var candidate := add_vehicle(kind, direction, lane, ahead)
	if to_blockade < INF:
		candidate.stop_z = spawn_z + direction * (to_blockade - BLOCKADE_CLEARANCE)
	for player in drivers:
		var offset: float = player.road_z - run.road_z
		var meeting := _meeting_z(candidate, offset, player.speed)
		# À vitesse constante, ne pas forcer une rencontre sur une branche étroite.
		if (meeting < Road.LAP_METRES and Median.factor(run, run.road_z + meeting) > 0.0) \
				or _meets_at_gate(run.objects, candidate, offset, player.speed) \
				or _near_pattern_vehicle(run.road_z + meeting):
			vehicles.pop_back()
			return false
	return true


# À allure constante, éviter aussi de programmer le croisement dans la porte.
# Un freinage ou un turbo ultérieur peut naturellement déplacer ce point.
static func _meeting_z(vehicle: Dictionary, offset: float, speed_kmh: float) -> float:
	var speed := speed_kmh / 3.6
	var closing: float = speed - vehicle.direction * vehicle.speed
	if closing <= 0.0:
		return INF
	return offset + (vehicle.z - offset) * speed / closing


static func _meets_at_gate(items: Array[Dictionary], vehicle: Dictionary, offset: float, speed_kmh: float) -> bool:
	var meeting_z := _meeting_z(vehicle, offset, speed_kmh)
	for item in items:
		if item.get("narrow", false) and absf(item.z - meeting_z) < PATTERN_CLEARANCE:
			return true
	return false


func _near_pattern_vehicle(absolute_z: float) -> bool:
	for plan in pattern_queue:
		if absf(plan.z - absolute_z) < PATTERN_CLEARANCE:
			return true
	for other in vehicles:
		if other.has("pattern_z") and absf(other.pattern_z - absolute_z) < PATTERN_CLEARANCE:
			return true
	return false


func advance_scenic(run, dt: float, travel: float) -> void:
	for vehicle in vehicles:
		vehicle.z -= travel
	for vehicle in vehicles:
		_drive_scenic_vehicle(run.road_z, vehicle, dt)
	for index in range(vehicles.size() - 1, -1, -1):
		var z: float = vehicles[index].z
		if z < -Road.REAR_VISIBILITY_METRES or z > 245.0:
			vehicles.remove_at(index)

	if _serial == 0:
		_add_scenic_vehicle(run, -1, 112.0)
		_add_scenic_vehicle(run, 1, 48.0)
		_scenic_spawn_delays[-1] = 4.0
		_scenic_spawn_delays[1] = 8.0
		return

	for direction: int in _scenic_spawn_delays:
		_scenic_spawn_delays[direction] -= dt
		if _scenic_spawn_delays[direction] > 0.0:
			continue
		var behind := direction > 0 and _rng.randf() < 0.40
		var z := -Road.REAR_VISIBILITY_METRES + 1.0 if behind else _rng.randf_range(164.0, 195.0)
		var clear := true
		for vehicle in vehicles:
			if vehicle.direction == direction and absf(vehicle.z - z) < 38.0:
				clear = false
				break
		_scenic_spawn_delays[direction] = 2.0
		if clear:
			_add_scenic_vehicle(run, direction, z)
			_scenic_spawn_delays[direction] = _rng.randf_range(7.0, 12.0) if direction < 0 else _rng.randf_range(10.0, 16.0)


func _add_scenic_vehicle(run, direction: int, z: float) -> void:
	var marker := Road.lap_at_z(run.road_z + z)
	var biome: String = run.biome_for_lap(marker)
	var from_behind := direction > 0 and z < 0.0
	var kind := _pick_vehicle(marker, biome)
	if from_behind:
		kind = SCENIC_FAST_VEHICLES[_kind_rng.randi_range(0, SCENIC_FAST_VEHICLES.size() - 1)]
	elif _rng.randf() < 0.15:
		kind = "bus"
	# La voie du milieu permet de dépasser le car pendant son trajet et son arrêt au quai.
	var lane := -1.0 if direction < 0 else 0.0
	var vehicle := add_vehicle(kind, direction, lane, z)
	var speed_limit := 16.0 if direction < 0 else 12.0
	vehicle.speed = _rng.randf_range(16.0, 19.0) if from_behind else minf(vehicle.speed, speed_limit)
	vehicle.cruise_speed = vehicle.speed


func _drive_scenic_vehicle(road_z: float, vehicle: Dictionary, dt: float) -> void:
	var gap := INF
	var leader: Dictionary = {}
	for other in vehicles:
		if other.direction != vehicle.direction:
			continue
		var distance: float = (other.z - vehicle.z) * vehicle.direction
		if distance > 0.0 and distance < gap:
			gap = distance
			leader = other

	var desired: float = vehicle.cruise_speed
	var free_space := INF
	if not leader.is_empty():
		var length: float = SIZES[vehicle.type].z + SIZES[leader.type].z
		free_space = maxf(0.0, gap - length - SCENIC_MIN_GAP)
		var headway: float = vehicle.speed * SCENIC_HEADWAY_SECONDS
		desired = minf(desired, maxf(0.0, leader.speed + (free_space - headway) * 0.5))
	var acceleration := 2.8 if desired < vehicle.speed else 1.4
	vehicle.speed = move_toward(vehicle.speed, desired, acceleration * dt)
	var projection := cos(atan(Road.road_slope(road_z + vehicle.z)))
	var movement := minf(free_space, vehicle.speed * projection * dt)
	vehicle.z += movement * vehicle.direction


func _pick_vehicle(lap: int, biome := "") -> String:
	var roll := _kind_rng.randi_range(0, 15)
	if roll >= EXTRA_TRAFFIC.size():
		return "car"
	var kind: String = EXTRA_TRAFFIC[roll]
	if (kind == "jackie_car" and lap < 50) or (kind == "garbage_truck" and biome not in RoadHazards.URBAN):
		return "car"
	return kind


func clear_landing_zone(delta := 0.0) -> void:
	for index in range(vehicles.size() - 1, -1, -1):
		if absf(vehicles[index].z + delta) < 20.0:
			vehicles.remove_at(index)


func _check_player_contact(run, vehicle: Dictionary, delta := 0.0) -> void:
	var contact_key: Variant = "contact" if run.teammate() == null else run.player_index
	if not _touches_player(run, vehicle, vehicle.z + delta):
		vehicle.erase(contact_key)
		return
	# Réarmer le contact à la séparation, y compris si le bonus Fantôme expire.
	if vehicle.has(contact_key) or run.active_bonus == "ghost":
		vehicle[contact_key] = true
		return
	if vehicle.type in BUMPERS:
		vehicle[contact_key] = true
		run.damage.bump_from(vehicle.lane, vehicle.id, true)
		return
	collide(run, vehicle)


static func collide(run, vehicle: Dictionary, breakdown: Dictionary = {}) -> void:
	var offset: float = (vehicle.lane - run.lane_x) * Road.LANE_WIDTH
	var side := signf(offset) if absf(offset) > 0.2 else signf(vehicle.lane)
	if side == 0.0:
		side = 1.0 if int(vehicle.id) % 2 else -1.0
	var kind: String = RoadHazards.BREAKDOWNS.get(vehicle.type, vehicle.type)
	run.damage.hit_traffic(kind, side, breakdown)
	if kind not in HEAVY_VEHICLES:
		_throw_car(vehicle, side, run.speed, absf(offset))
	elif run.phase == "crashing":
		vehicle.speed = 0.0
	else:
		_deflect_heavy_vehicle(vehicle, kind, side, run.speed, absf(offset))


static func _braking_distance(speed: float) -> float:
	return speed * speed / (2.0 * BRAKING_DECELERATION)


func _drive_vehicle(run, vehicle: Dictionary, dt: float) -> void:
	var z: float = run.road_z + vehicle.z
	var tangent := atan(Road.road_slope(z))
	if vehicle.has("stop_z"):
		var remaining := maxf(0.0, (vehicle.stop_z - z) * vehicle.direction)
		# Le trafic libre peut encore changer de voie avant la distance de freinage.
		if vehicle.has("pattern_z") or remaining <= _braking_distance(vehicle.speed) + 1.0:
			vehicle.speed = minf(vehicle.speed, sqrt(2.0 * BRAKING_DECELERATION * remaining))
			vehicle.z += vehicle.direction * minf(remaining, vehicle.speed * cos(tangent) * dt)
			vehicle.indicator = 0
			vehicle.yaw = 0.0
			_follow_median(run, vehicle, z, tangent)
			return
	var velocity: float = vehicle.direction * vehicle.speed
	if vehicle.type == "delivery_van":
		_drive_delivery_van(run, vehicle, z, velocity * dt)
	else:
		vehicle.z += velocity * cos(tangent) * dt
	if _follow_median(run, vehicle, z, tangent):
		return
	if vehicle.has("weave"):
		_drive_weave(run, vehicle, tangent, dt)
		return
	if vehicle.swerve_time >= 0.0:
		vehicle.swerve_time += dt
	elif vehicle.swerve_at >= 0.0:
		# Anticiper l'annonce pour conserver la distance prévue au début du déport.
		var closing_speed := maxf(0.0, run.speed / 3.6 - velocity)
		var gap_at_move: float = vehicle.z - closing_speed * SIGNAL_LEAD_SECONDS
		if gap_at_move > vehicle.swerve_at:
			return
		vehicle.swerve_at = -1.0
		if gap_at_move > maxf(16.0, closing_speed * 0.95) and _center_is_clear(vehicle, run.objects):
			vehicle.swerve_time = 0.0
	if vehicle.swerve_time < 0.0:
		return
	# L'annonce du retour occupe la fin du séjour sur la voie centrale.
	var return_signal_at := SWERVE_SECONDS + CENTER_SECONDS
	var back: bool = vehicle.swerve_time >= return_signal_at
	var leg_time: float = vehicle.swerve_time - return_signal_at if back else vehicle.swerve_time
	var from_lane: float = 0.0 if back else vehicle.home_lane
	var to_lane: float = vehicle.home_lane if back else 0.0
	if _change_lane(vehicle, tangent, from_lane, to_lane, leg_time) and back:
		vehicle.swerve_time = -1.0


# home_lane reste la voie de référence. Le déport de la branche n’est appliqué
# qu’à la position physique, commune à l’affichage et aux contacts.
static func _follow_median(run, vehicle: Dictionary, previous_z: float, tangent: float) -> bool:
	if vehicle.has("impact"):
		return false
	var z: float = run.road_z + vehicle.z
	var maneuver := CHANGE_SECONDS if vehicle.has("weave") else RETURN_SECONDS
	var approach: float = Median.TRANSITION + vehicle.speed * maneuver
	var progress := Median.relative_metres(run, Road.metres_at_z(z), approach)
	if progress == -INF:
		return false
	if vehicle.direction < 0:
		progress = Median.LENGTH - progress
	if progress < -approach or progress > Median.LENGTH + Median.TRANSITION:
		return false
	# Terminer la manœuvre déjà annoncée avant de rabattre une voiture
	# restée au centre vers la branche de son sens de circulation.
	if progress < 0.0 and vehicle.swerve_time >= 0.0:
		return false
	var before: float = vehicle.lane
	if vehicle.home_lane == 0.0 and progress < 0.0:
		vehicle.lane = vehicle.direction * smoothstep(-Median.TRANSITION, 0.0, progress)
	else:
		if vehicle.home_lane == 0.0:
			vehicle.home_lane = float(vehicle.direction)
		vehicle.lane = Median.lane(vehicle.home_lane, Median.shape(progress))
	var travel := z - previous_z
	vehicle.yaw = 0.0
	if vehicle.lane != before and absf(travel) > 0.00001:
		vehicle.yaw = atan(tan(tangent) + (vehicle.lane - before) * Road.LANE_WIDTH / travel) - tangent
	vehicle.indicator = 0
	vehicle.swerve_time = -1.0
	return true


static func _change_lane(vehicle: Dictionary, tangent: float, from_lane: float, to_lane: float, leg_time: float) -> bool:
	var u := clampf((leg_time - SIGNAL_LEAD_SECONDS) / SWERVE_SECONDS, 0.0, 1.0)
	var flash_on := u < 1.0 and fmod(leg_time, BLINK_PERIOD) < BLINK_PERIOD * 0.5
	vehicle.indicator = int(signf(to_lane - from_lane)) * vehicle.direction if flash_on else 0
	vehicle.lane = lerpf(from_lane, to_lane, smoothstep(0.0, 1.0, u))
	var lateral := (to_lane - from_lane) * Road.LANE_WIDTH * 6.0 * u * (1.0 - u) / SWERVE_SECONDS
	vehicle.yaw = atan2(vehicle.direction * lateral * cos(tangent), maxf(1.0, vehicle.speed))
	return u >= 1.0


# Balayer les voies une par une. Chaque manœuvre est annoncée puis menée
# à son terme, même si le bus change d’allure ou si le pilote coop est relevé.
func _drive_weave(run, car: Dictionary, tangent: float, dt: float) -> void:
	var waiting: bool = car.swerve_time < 0.0
	car.swerve_time += dt
	if car.swerve_time < 0.0:
		return
	if waiting:
		if absf(car.lane + car.weave) > run.lanes.back():
			car.weave = -car.weave
		if not _can_weave(run, car, car.lane + car.weave):
			car.swerve_time = -WEAVE_PAUSE
			return
	if _change_lane(car, tangent, car.home_lane, car.home_lane + car.weave, car.swerve_time):
		car.home_lane = car.lane
		car.swerve_time = -WEAVE_PAUSE


func _can_weave(run, car: Dictionary, lane: float) -> bool:
	var velocity: float = car.speed * car.direction
	for player in run.contact_drivers():
		var closing: float = player.speed / 3.6 - velocity
		if run.road_z + car.z - player.road_z < maxf(16.0, closing * (SIGNAL_LEAD_SECONDS + SWERVE_SECONDS * 0.5)):
			return false
	var horizon := CHANGE_SECONDS
	var end_z := Road.z_at_distance(Road.metres_at_z(run.road_z + car.z) + velocity * horizon)
	if car.has("stop_z") and (car.stop_z - end_z) * car.direction <= _braking_distance(car.speed):
		return false
	if Road.is_stop_clearway(end_z) or run.toll_clearway_at(end_z):
		return false
	for item in run.objects:
		if absf(run.road_z + item.z - end_z) > CAR_HALF_LENGTH + 3.0 + car.speed * SWERVE_SECONDS * 0.5:
			continue
		if absf(item.lane - lane) < (item.get("lane_count", 1) + 1) * 0.5 \
				and not item.has("pickup_type") and RoadHazards.blocks_lane(item.type):
			return false
	for other in vehicles:
		if other.id == car.id or other.has("impact"):
			continue
		var gap: float = other.z - car.z
		var speed: float = other.direction * other.speed - velocity
		var start := gap + speed * SIGNAL_LEAD_SECONDS
		var end := gap + speed * horizon
		if start * end <= 0.0 or minf(absf(start), absf(end)) < SPAWN_CLEARANCE:
			return false
	return true


func _drive_delivery_van(run, vehicle: Dictionary, z: float, movement: float) -> void:
	var start := Road.metres_at_z(z)
	vehicle.z = Road.z_at_distance(start + movement) - run.road_z
	var travelled := absf(movement)
	var direction: int = vehicle.direction
	var remaining: float = vehicle.delivery_remaining
	var box: Vector2 = RoadHazards.DEFINITIONS[RoadHazards.DELIVERY_BOX].footprint
	while remaining <= travelled:
		var drop := start + direction * (remaining - SIZES.delivery_van.z - box.y - 0.15)
		var drop_z: float = Road.z_at_distance(drop) - run.road_z
		# Le carton inoffensif peut tomber entre deux bornes, même près d’un quai.
		var lane := Median.lane(vehicle.home_lane, Median.factor(run, run.road_z + drop_z))
		run.spawns.add_object(lane, drop_z, RoadHazards.DELIVERY_BOX, {}, true)
		remaining += DELIVERY_SPACING
	vehicle.delivery_remaining = remaining - travelled


func _center_is_clear(car: Dictionary, items: Array[Dictionary]) -> bool:
	var horizon := RETURN_SECONDS
	var end_z: float = car.z + car.speed * car.direction * horizon
	for item in items:
		if item.get("narrow", false) and item.z >= minf(car.z, end_z) - 8.0 and item.z <= maxf(car.z, end_z) + 8.0:
			return false
	for other in vehicles:
		if other.id == car.id or other.has("impact"):
			continue
		var gap: float = other.z - car.z
		var relative_speed: float = other.direction * other.speed - car.direction * car.speed
		var after := gap + relative_speed * horizon
		if gap * after <= 0.0 or minf(absf(gap), absf(after)) < 12.0:
			return false
	return true


func _touches_player(run, vehicle: Dictionary, local_z: float) -> bool:
	if absf(local_z) > 8.0:
		return false
	var size: Vector3 = SIZES.get(vehicle.type, SIZES.car)
	if run.jump_height > size.y:
		return false
	var z: float = run.road_z + local_z
	# Un rectangle a les mêmes axes dans les deux sens de circulation.
	var angle: float = atan(Road.road_slope(z)) + vehicle.yaw
	var x: float = Road.road_x(z) - Road.road_x(run.road_z) + (vehicle.lane - run.lane_x) * Road.LANE_WIDTH
	var dx: float = x * cos(angle) - local_z * sin(angle)
	var dz: float = x * sin(angle) + local_z * cos(angle)
	return run._touches(dx, dz, run.world_heading - angle, size.x, size.z)


func destroy_car(vehicle: Dictionary, side: float) -> void:
	_throw_car(vehicle, side, 135.0, 0.0)
	vehicle.destroyed = true


static func _throw_car(vehicle: Dictionary, side: float, speed_kmh: float, offset: float) -> void:
	vehicle.indicator = 0
	# Un frottement lent écarte à peine les carrosseries. Une fusée projette à plus de 50 m.
	var speed_ratio := clampf(speed_kmh / 300.0, 0.0, 1.0)
	var force := pow(speed_ratio, 1.8)
	var duration := 0.45 + 1.35 * speed_ratio
	var size: Vector3 = SIZES.get(vehicle.type, SIZES.car)
	var push := maxf(BUS_HALF_WIDTH + size.x - offset, 0.15 + 58.0 * force)
	var velocity: float = vehicle.get("direction", 1) * vehicle.get("speed", 0.0)
	var forward := lerpf(velocity, speed_kmh / 3.6, smoothstep(25.0, 110.0, speed_kmh))
	vehicle.impact = {"age": 0.0, "duration": duration, "lane": vehicle.lane, "yaw": vehicle.get("yaw", 0.0),
		"side": side, "range": push, "lift": 0.08 + 6.8 * force,
		"spin": side * (0.06 + TAU * 1.4 * force), "tilt": side * (0.08 + 2.0 * force),
		"forward": forward * duration}


static func _deflect_heavy_vehicle(vehicle: Dictionary, kind: String, side: float, speed_kmh: float, offset: float) -> void:
	# Le véhicule recule le temps de dégager le passage puis repart dans son sens.
	const DURATION := 0.55
	var size: Vector3 = SIZES[kind]
	var push := maxf(0.9, BUS_HALF_WIDTH + size.x + 1.5 - offset)
	vehicle.impact = {"age": 0.0, "duration": DURATION, "lane": vehicle.lane, "yaw": vehicle.get("yaw", 0.0),
		"side": side, "range": push, "lift": 0.0, "spin": 0.0, "tilt": side * 0.14,
		"forward": (speed_kmh / 3.6 + vehicle.get("speed", 0.0)) * DURATION * 0.86}


static func animate_impact(vehicle: Dictionary, dt: float) -> void:
	var impact: Dictionary = vehicle.impact
	var before: float = impact.age / impact.duration
	if before >= 1.0:
		return
	impact.age = minf(impact.age + dt, impact.duration)
	var t: float = impact.age / impact.duration
	var ease := 1.0 - (1.0 - t) * (1.0 - t)
	var arc := 4.0 * t * (1.0 - t)
	vehicle.lane = impact.lane + impact.side * impact.range * ease / Road.LANE_WIDTH
	vehicle.z += impact.forward * (ease - before * (2.0 - before))
	vehicle.height = impact.lift * arc
	vehicle.yaw = impact.yaw + impact.spin * ease
	vehicle.roll = impact.tilt * arc
	vehicle.pitch = -0.22 * impact.tilt * sin(TAU * t)
