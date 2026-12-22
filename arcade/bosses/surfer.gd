extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const BIOME := "beach"
const BALL := "surfer_ball"
const INSTRUCTION := "Ramasse un ballon, puis lance le sort\nGauche = loin · Droite = près"
const BALL_RADIUS := 0.76
const ENTRANCE_SECONDS := 3.8
const OUTRO_SECONDS := 4.8
const NEAR_DISTANCE := 9.0
const FAR_DISTANCE := 44.0
const CROSSING_SECONDS := 7.0
const OFFSHORE_METRES := 2.4
const BOARD_HALF_LENGTH := 3.8
const THROW_INTERVAL := 4.0
const THROW_SECONDS := 1.25
const THROW_ROAD_REACH := 105.0
const PICKUP_LEAD := Vector2(36.0, 48.0)
const PICKUP_CLEARANCE := 9.0
const RAMP_CLEARANCE := 33.0
const RETURN_SECONDS := 0.95
const ROAD_LOOKAHEAD := 210.0
const ROAD_WAVE_GAP := Vector2(27.0, 39.0)
const ROAD_RAMP_GAP := Vector2(115.0, 175.0)
const BONUS_KINDS: Array[String] = ["shield", "bumper", "repair", "spring", "shock_absorber"]

var last_landing: Dictionary = {}
# Nombre d’OVNI mis de côté pour J1 et J2 pendant ce duel.
var reserved_aliens := Vector2i.ZERO

var _rng := RandomNumberGenerator.new()
var _road_rng := RandomNumberGenerator.new()
var _road_wave := 3
var _next_wave_z := 0.0
var _next_ramp_z := 0.0
var _hazards_since_shoulder := 0
var _throw_in := 0.0
var _throw_count := 0
var _surf_time := 0.0
var _next_projectile_id := 0
var _outro_start_z := 0.0


func _init() -> void:
	id = "surfer"
	title = "Brice d’Osgord"
	speaker = title
	dialogue = "Je m'appelle Brice, je viens d'Osgord ! Cherche pas t'as tort !\n\nNe le prend pas mal, mais je trouve que depuis tout à l'heure, tu fais complètement ton crâneur , ca me saoule ! Je te lance un défi de ballon prisonnier !"
	biome = BIOME
	instruction = INSTRUCTION
	max_health = 10
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS


func begin(run) -> void:
	super.begin(run)
	_rng.seed = run.course_seed ^ 0x134e5223
	_road_rng.seed = run.course_seed ^ 0x42c873ba
	_road_wave = 3
	_next_wave_z = run.road_z + 43.0
	_next_ramp_z = run.road_z + 78.0
	_hazards_since_shoulder = 0
	_follow(run, 3.0 + run.course_z() - run.road_z)


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var lead := lerpf(3.0, FAR_DISTANCE, smoothstep(0.0, 0.88, entrance_progress))
	_follow(run, lead + run.course_z() - run.road_z)
	fill_road(run)


func begin_combat(_run) -> void:
	_surf_time = 0.0
	_throw_in = 1.8


func _follow(run, relative_z: float, extra_offshore := 0.0) -> void:
	z = relative_z
	lane = _surf_lane(run, run.road_z + z) + extra_offshore / Road.LANE_WIDTH


static func _surf_lane(run, absolute_z: float) -> float:
	var coast: float = Terrain.tide(absolute_z) + run.road_half_width - Road.ROAD_HALF_WIDTH
	return (coast + OFFSHORE_METRES) / Road.LANE_WIDTH


func _hand_height(run) -> float:
	return Terrain.water_level(BIOME, run.road_z + z, run) + TerrainGrid.GROUND_Y + 2.8


func attack_spell_targets(run, _kind: String) -> Array[Dictionary]:
	return [_spell_target(0, lane, z, _hand_height(run), Vector2(1.05, 2.2))]


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	# Demi-tours progressifs dans le repère commun aux deux bus.
	_surf_time += dt
	var crossing := 0.5 - 0.5 * cos(PI * _surf_time / CROSSING_SECONDS)
	var lead := lerpf(FAR_DISTANCE, NEAR_DISTANCE, crossing)
	_follow(run, run.course_z() + lead - run.road_z)
	_throw_in -= dt
	if _throw_in <= 0.0:
		_throw_in += THROW_INTERVAL
		_throw(run)
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var returning: bool = shot.returning
		var duration := RETURN_SECONDS if returning else THROW_SECONDS
		var progress := minf(1.0, float(shot.progress) + dt / duration)
		var arc := 4.2 if returning else 5.2
		shot.progress = progress
		shot.target_z = shot.target_absolute_z - run.road_z
		shot.lane = lerpf(shot.from_lane, shot.target_lane, progress)
		shot.z = lerpf(shot.from_absolute_z - run.road_z, shot.target_z, progress)
		shot.height = lerpf(shot.from_height, shot.target_height, progress) + arc * sin(PI * progress)
		if returning and progress == 1.0:
			projectiles.remove_at(index)
			if absf(shot.z - z) <= BOARD_HALF_LENGTH + BALL_RADIUS:
				_take_hit(run, 0.0)
				if not active:
					return
			else:
				last_landing = {"lane": shot.target_lane, "absolute_z": shot.target_absolute_z,
					"time": run.time, "water": true}


func _throw(run) -> void:
	_throw_count += 1
	var edge: float = run.road_half_width / Road.LANE_WIDTH
	var aim_lane := _rng.randf_range(-edge, edge)
	var distance_roll := _rng.randf()
	var travel: float = run.speed * THROW_SECONDS / 3.6
	var landing_z: float
	# Chaque série commence sur une voie dégagée, puis Brice vise un bus et enfin toute la route.
	if _throw_count % 3 == 1:
		aim_lane = clampf(roundf(aim_lane), run.lanes.front(), run.lanes.back())
		landing_z = _clear_landing_z(run, aim_lane, travel, distance_roll)
	elif _throw_count % 3 == 2:
		var target = _next_attack_target(run)
		aim_lane = clampf(target.lane_x, -edge, edge)
		landing_z = Road.z_at_distance(Road.metres_at_z(target.road_z) + travel)
	else:
		var aim_distance := lerpf(-3.0, THROW_ROAD_REACH, distance_roll)
		landing_z = Road.z_at_distance(Road.metres_at_z(run.road_z) + travel + aim_distance)
	_add_ball(run, lane - 0.3 / Road.LANE_WIDTH, run.road_z + z - 1.5, _hand_height(run),
		aim_lane, landing_z, false)


func _clear_landing_z(run, aim_lane: float, travel: float, roll: float) -> float:
	var front_z: float = run.road_z
	for player in run.contact_drivers():
		front_z = maxf(front_z, player.road_z)
	var arrival := Road.metres_at_z(front_z) + travel
	var lead := lerpf(PICKUP_LEAD.x, PICKUP_LEAD.y, roll)
	# Garder une approche libre si possible, puis privilégier une chute sans collision.
	for margin in [PICKUP_CLEARANCE, 0.0]:
		for offset in range(0, int(THROW_ROAD_REACH - lead), 4):
			var candidate := Road.z_at_distance(arrival + lead + offset)
			if _landing_object(run, aim_lane, candidate - run.road_z, margin).is_empty():
				return candidate
	return Road.z_at_distance(arrival + lead)


func _add_ball(run, start_lane: float, absolute_z: float, height: float,
		aim_lane: float, landing_z: float, returning: bool) -> void:
	_next_projectile_id += 1
	var road_z: float = run.world_driver().road_z
	var target_height := BALL_RADIUS
	if returning:
		target_height += Terrain.water_level(BIOME, landing_z, run) + TerrainGrid.GROUND_Y
	projectiles.append({"id": _next_projectile_id, "kind": BALL, "lane": start_lane, "z": absolute_z - road_z,
		"height": height, "progress": 0.0, "from_lane": start_lane, "from_absolute_z": absolute_z,
		"from_height": height, "target_lane": aim_lane, "target_absolute_z": landing_z,
		"target_z": landing_z - road_z, "target_height": target_height, "returning": returning})


func fill_road(run) -> void:
	# Les objets ont été recalés dans le même repère que le point de chute.
	for index in projectiles.size():
		var shot := projectiles[index]
		if not shot.returning and shot.progress == 1.0:
			projectiles.remove_at(index)
			_land_ball(run, shot.target_lane, shot.target_absolute_z)
			break
	if run.health > 0.0:
		_fill_beach_waves(run)


func _fill_beach_waves(run) -> void:
	var horizon: float = run.road_z + ROAD_LOOKAHEAD
	var gap := ROAD_WAVE_GAP if run._road_items else Vector2(38.0, 50.0)
	while _next_wave_z < horizon:
		var previous_wave := _next_wave_z
		_add_beach_wave(run, previous_wave - run.road_z)
		_next_wave_z += _road_rng.randf_range(gap.x, gap.y)
		if _next_ramp_z <= _next_wave_z - 12.0:
			var ramp_z := maxf(_next_ramp_z, previous_wave + 12.0)
			var width_roll := hash(Vector2i(run.course_seed ^ 0x341e52a7, _road_wave)) % 100 if run._road_items else 100
			run._add_ramp(ramp_z - run.road_z, _road_rng.randf(), width_roll)
			_next_ramp_z = ramp_z + _road_rng.randf_range(ROAD_RAMP_GAP.x, ROAD_RAMP_GAP.y)
		_road_wave += 1


func _add_beach_wave(run, relative_z: float) -> void:
	var lanes: Array = run.lanes
	var safe_lane: int = lanes[_road_rng.randi_range(0, lanes.size() - 1)]
	var other_lanes := lanes.duplicate()
	other_lanes.erase(safe_lane)
	var hazard_lane: int = other_lanes[_road_rng.randi_range(0, other_lanes.size() - 1)]
	var kind: String = run.HAZARDS[_road_rng.randi_range(0, run.HAZARDS.size() - 1)]
	var slot := _road_wave % 9 if run._road_items else -1
	var rare_roll := hash(Vector2i(run.course_seed ^ 0x4c957f2d, _road_wave)) % int(run.RARE_HAZARD_ROLLS)
	var width := 1
	if slot == 4:
		width = _road_rng.randi_range(1, lanes.size())
		safe_lane = _add_beach_radar(run, relative_z, hazard_lane, safe_lane, width)
	elif slot == 7:
		_add_beach_hazard(run, hazard_lane, relative_z, "rockfall")
	elif slot >= 0 and rare_roll < run.RARE_HAZARDS.size():
		run._add_object(hazard_lane, relative_z, run.RARE_HAZARDS[rare_roll])
	elif slot >= 0 and rare_roll == run.RARE_HAZARDS.size():
		_add_beach_hazard(run, hazard_lane, relative_z, run.OIL_SPILL)
	else:
		_add_beach_hazard(run, hazard_lane, relative_z, kind)
	if width == lanes.size():
		return
	if width == 1 and _road_rng.randf() < 0.72:
		other_lanes.erase(hazard_lane)
		var secondary: String = run.HAZARDS[_road_rng.randi_range(0, run.HAZARDS.size() - 1)]
		_add_beach_hazard(run, other_lanes.front(), relative_z, secondary)
	run._add_road_loot(safe_lane, relative_z, BONUS_KINDS)


func _add_beach_radar(run, relative_z: float, hazard_lane: int, safe_lane: int, width: int) -> int:
	var lanes: Array = run.lanes
	var center: float
	if lanes.size() == 3 and width == 2:
		# Deux voies contiguës laissent une voie libre au bord de la chaussée.
		if safe_lane == 0:
			safe_lane = -hazard_lane
		center = -0.5 * safe_lane
	else:
		var first := clampi(hazard_lane - floori((width - 1) / 2.0), lanes.front(), lanes.back() + 1 - width)
		center = first + (width - 1) * 0.5
		if width < lanes.size() and safe_lane >= first and safe_lane < first + width:
			safe_lane = first - 1 if first > lanes.front() else first + width
	var limit: int = run.RADAR_LIMITS[_road_rng.randi_range(0, run.RADAR_LIMITS.size() - 1)]
	run._add_object(center, relative_z, "radar", {"lane_count": width, "speed_limit": limit})
	return safe_lane


func _add_beach_hazard(run, lane: float, relative_z: float, kind: String) -> void:
	if run._add_object(lane, relative_z, kind) and run._road_items:
		_hazards_since_shoulder += 1
		if _hazards_since_shoulder == 4:
			_hazards_since_shoulder = 0
			var side := 1.0 if hash(Vector2i(run.course_seed, _road_wave)) & 1 else -1.0
			run._add_shoulder_hazard(side, relative_z, kind)


func _land_ball(run, aim_lane: float, absolute_z: float) -> void:
	last_landing = {"lane": aim_lane, "absolute_z": absolute_z, "time": run.time}
	run._event("surfer_ball_land")
	var road_angle := atan(Road.road_slope(absolute_z))
	var ball_x := Road.road_x(absolute_z) + aim_lane * Road.LANE_WIDTH
	var nearest_player = null
	var nearest_distance := INF
	for player in run.contact_drivers():
		if player.health <= 0.0 or player.jump_height > BALL_RADIUS * 2.0:
			continue
		var dx: float = ball_x - Road.road_x(player.road_z) - player.lane_x * Road.LANE_WIDTH
		var dz: float = absolute_z - player.road_z
		var lateral := dx * cos(road_angle) - dz * sin(road_angle)
		var longitudinal := dx * sin(road_angle) + dz * cos(road_angle)
		var distance := Vector2(dx, dz).length_squared()
		if distance < nearest_distance and player._touches(lateral, longitudinal,
				player.world_heading - road_angle, BALL_RADIUS, BALL_RADIUS):
			nearest_player = player
			nearest_distance = distance
	if nearest_player != null:
		nearest_player._hit_boss_projectile(0.25, "surfer_ball_player_hit")
		return
	var relative_z: float = absolute_z - run.road_z
	var object := _landing_object(run, aim_lane, relative_z)
	if object.is_empty():
		run._add_object(aim_lane, relative_z, BALL)
	else:
		object.collected = true


func _landing_object(run, aim_lane: float, relative_z: float, margin := 0.0) -> Dictionary:
	var nearest := {}
	var nearest_distance := INF
	for object: Dictionary in run.objects:
		if object.get("collected", false):
			continue
		var depth: float = absf(relative_z - object.z)
		# Au choix de la cible, laisser au bus le temps de retomber après un tremplin.
		var clearance := margin
		if margin > 0.0 and object.type == "ramp" and object.z < relative_z:
			clearance = RAMP_CLEARANCE
		if depth > 3.0 + clearance:
			continue
		var dimensions := _object_footprint(run, object)
		var lateral: float = absf(aim_lane - object.lane) * Road.LANE_WIDTH
		var distance := Vector2(lateral, depth).length_squared()
		if lateral <= dimensions.x + BALL_RADIUS and depth <= dimensions.y + BALL_RADIUS + clearance \
				and distance < nearest_distance:
			nearest = object
			nearest_distance = distance
	return nearest


func _object_footprint(run, object: Dictionary) -> Vector2:
	match object.type:
		"ramp":
			return Vector2(run.ramp_half_width(int(object.get("lane_count", 1))), 2.0)
		"radar":
			return Vector2(run.radar_half_width(int(object.get("lane_count", 1))), 0.55)
	var dimensions: Array = run.FOOTPRINTS.get(object.type, [0.5, 0.5])
	return Vector2(dimensions[0], dimensions[1])


func return_ball(run) -> void:
	# Les centres des deux accotements visent les deux extrémités du parcours.
	# On anticipe l'avancée de la route, puis le point de chute reste fixe.
	var edge: float = run.drivable_half_width - 0.5 * Road.LANE_WIDTH
	var aim := clampf(inverse_lerp(-edge, edge, run.lane_x * Road.LANE_WIDTH), 0.0, 1.0)
	var course_at_impact := Road.z_at_distance(Road.metres_at_z(run.course_z()) + run.speed * RETURN_SECONDS / 3.6)
	var landing_z := course_at_impact + lerpf(FAR_DISTANCE, NEAR_DISTANCE, aim)
	_add_ball(run, run.lane_x, run.road_z + 2.5, 1.7 + run.jump_height,
		_surf_lane(run, landing_z), landing_z, true)


func begin_outro(run) -> void:
	_outro_start_z = run.road_z + z
	advance_outro(run, 0.0)


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	var drift := smoothstep(0.0, 1.8, elapsed)
	var absolute_z := _outro_start_z + 9.0 * drift
	_follow(run, absolute_z - run.road_z, 2.0 * drift)
	outro_focus = Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, _hand_height(run), absolute_z)
