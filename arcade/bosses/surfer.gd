extends "res://arcade/bosses/encounter.gd"

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const BIOME := "beach"
const BALL := "surfer_ball"
const BALL_RADIUS := 0.76
const ENTRANCE_SECONDS := 3.8
const OUTRO_SECONDS := 4.8
const FOLLOW_DISTANCE := 44.0
const OFFSHORE_METRES := 2.4
const THROW_INTERVAL := 4.0
const THROW_SECONDS := 1.25
const THROW_ROAD_REACH := 105.0
const RETURN_SECONDS := 0.95
const ROAD_LOOKAHEAD := 210.0
const BONUS_KINDS: Array[String] = ["shield", "bumper", "repair", "spring", "shock_absorber"]

var last_landing: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _throw_in := 0.0
var _throw_count := 0
var _next_projectile_id := 0
var _outro_start_z := 0.0


func _init() -> void:
	id = "surfer"
	title = "Brice d’Osgord"
	speaker = title
	dialogue = "Je m'appelle Brice, je viens d'Osgord ! Cherche pas t'as tort !\n\nNe le prend pas mal, mais je trouve que depuis tout à l'heure, tu fais complètement ton crâneur , ca me saoule ! Je te lance un défi de ballon prisonnier !"
	biome = BIOME
	instruction = "Esquive les lancers et ramasse les ballons"
	max_health = 10
	entrance_progress = 0.0
	entrance_seconds = ENTRANCE_SECONDS
	outro_seconds = OUTRO_SECONDS
	pickup_footprints[BALL] = Vector2(BALL_RADIUS, BALL_RADIUS)


func begin(run) -> void:
	super.begin(run)
	_rng.seed = run.course_seed ^ 0x134e5223
	run._wave = maxi(3, run._wave)
	run._next_wave = run.road_z + 43.0
	run._next_ramp = run.road_z + 78.0
	_follow(run, 3.0 + run.course_z() - run.road_z)


func advance_entrance(run, previous: float, elapsed: float) -> void:
	super.advance_entrance(run, previous, elapsed)
	var lead := lerpf(3.0, FOLLOW_DISTANCE, smoothstep(0.0, 0.88, entrance_progress))
	_follow(run, lead + run.course_z() - run.road_z)
	fill_road(run)


func begin_combat(_run) -> void:
	_throw_in = 1.8


func _follow(run, relative_z: float, extra_offshore := 0.0) -> void:
	z = relative_z
	var coast: float = Terrain.tide(run.road_z + z) + run.road_half_width - Road.ROAD_HALF_WIDTH
	lane = (coast + OFFSHORE_METRES + extra_offshore) / Road.LANE_WIDTH


func _hand_height(run) -> float:
	return Terrain.water_level(BIOME, run.road_z + z, run) + TerrainGrid.GROUND_Y + 2.8


func advance(run, dt: float) -> void:
	super.advance(run, dt)
	# Le repère commun reste stable quand un autre bus prend le relais en coop.
	_follow(run, FOLLOW_DISTANCE + run.course_z() - run.road_z)
	_throw_in -= dt
	if _throw_in <= 0.0:
		_throw_in += THROW_INTERVAL
		_throw(run)
	for index in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[index]
		var returning: bool = shot.returning
		var duration := RETURN_SECONDS if returning else THROW_SECONDS
		var progress := minf(1.0, float(shot.progress) + dt / duration)
		var target_height := _hand_height(run) if returning else BALL_RADIUS
		var arc := 4.2 if returning else 5.2
		shot.progress = progress
		shot.target_z = z if returning else shot.target_absolute_z - run.road_z
		shot.lane = lerpf(shot.from_lane, lane if returning else shot.target_lane, progress)
		shot.z = lerpf(shot.from_absolute_z - run.road_z, shot.target_z, progress)
		shot.height = lerpf(shot.from_height, target_height, progress) + arc * sin(PI * progress)
		if returning and progress == 1.0:
			projectiles.remove_at(index)
			_take_hit(run, 0.0)
			if not active:
				return


func _throw(run) -> void:
	_throw_count += 1
	var edge: float = run.road_half_width / Road.LANE_WIDTH
	var aim_lane := _rng.randf_range(-edge, edge)
	var aim_distance := lerpf(-3.0, THROW_ROAD_REACH, _rng.randf())
	var origin: float = run.road_z
	if _throw_count % 3 == 1:
		var target = _next_attack_target(run)
		aim_lane = clampf(target.lane_x, -edge, edge)
		aim_distance = 0.0
		origin = target.road_z
	var landing_z := Road.z_at_distance(Road.metres_at_z(origin) + run.speed * THROW_SECONDS / 3.6 + aim_distance)
	var shot := _add_ball(lane - 0.3 / Road.LANE_WIDTH, run.road_z + z - 1.5,
		_hand_height(run), run.road_z, false)
	shot.target_lane = aim_lane
	shot.target_absolute_z = landing_z
	shot.target_z = landing_z - run.road_z


func _add_ball(start_lane: float, absolute_z: float, height: float, road_z: float, returning: bool) -> Dictionary:
	_next_projectile_id += 1
	var shot := {"id": _next_projectile_id, "kind": BALL, "lane": start_lane, "z": absolute_z - road_z,
		"height": height, "progress": 0.0, "from_lane": start_lane, "from_absolute_z": absolute_z,
		"from_height": height, "returning": returning}
	projectiles.append(shot)
	return shot


func fill_road(run) -> void:
	# Les objets ont été recalés dans le même repère que le point de chute.
	for index in projectiles.size():
		var shot := projectiles[index]
		if not shot.returning and shot.progress == 1.0:
			projectiles.remove_at(index)
			_land_ball(run, shot.target_lane, shot.target_absolute_z)
			break
	if run.health > 0.0:
		run._fill_road_waves(ROAD_LOOKAHEAD, BONUS_KINDS)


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


func _landing_object(run, aim_lane: float, relative_z: float) -> Dictionary:
	var nearest := {}
	var nearest_distance := INF
	for object: Dictionary in run.objects:
		if object.get("collected", false):
			continue
		var depth: float = absf(relative_z - object.z)
		if depth > 3.0:
			continue
		var dimensions := _object_footprint(run, object)
		var lateral: float = absf(aim_lane - object.lane) * Road.LANE_WIDTH
		var distance := Vector2(lateral, depth).length_squared()
		if lateral <= dimensions.x + BALL_RADIUS and depth <= dimensions.y + BALL_RADIUS and distance < nearest_distance:
			nearest = object
			nearest_distance = distance
	return nearest


func _object_footprint(run, object: Dictionary) -> Vector2:
	match object.type:
		"ramp":
			return Vector2(run.ramp_half_width(int(object.get("lane_count", 1))), 2.0)
		"radar":
			return Vector2(run.radar_half_width(int(object.get("lane_count", 1))), 0.55)
		BALL:
			return pickup_footprints[BALL]
	var dimensions: Array = run.FOOTPRINTS.get(object.type, [0.5, 0.5])
	return Vector2(dimensions[0], dimensions[1])


func collect(kind: String, run) -> void:
	if not active or kind != BALL:
		return
	_add_ball(run.lane_x, run.road_z + 2.5, 1.7 + run.jump_height, run.world_driver().road_z, true)
	run._event("surfer_ball_pickup")


func begin_outro(run) -> void:
	_outro_start_z = run.road_z + z
	advance_outro(run, 0.0)


func advance_outro(run, elapsed: float) -> void:
	super.advance_outro(run, elapsed)
	var drift := smoothstep(0.0, 1.8, elapsed)
	var absolute_z := _outro_start_z + 9.0 * drift
	_follow(run, absolute_z - run.road_z, 2.0 * drift)
	outro_focus = Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, _hand_height(run), absolute_z)
