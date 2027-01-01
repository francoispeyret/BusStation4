extends "res://arcade/run/controller.gd"
## Manœuvres au quai, embarquement et retour en jeu du second pilote.

var _service_path := Curve2D.new()
var _service_from_z := 0.0
var _service_target_z := 0.0
var _service_target_lane := 0.0
var _service_duration := 0.0
var _arrival_rate := 0.0


func remaining_time() -> float:
	var run := current_run()
	return _service_duration - run._phase_time


func allow_respawn(seconds: float) -> void:
	var run := current_run()
	_service_duration = maxf(_service_duration, seconds)
	run.passengers.advance(run._phase_time / _service_duration)


func stop_side(number: int) -> int:
	var run := current_run()
	if run.scenic:
		return 1
	return 1 if hash(Vector2i(run.course_seed, number)) & 1 else -1


func stop_passengers(number: int) -> int:
	var run := current_run()
	return 1 + (hash(Vector2i(run.course_seed, number)) >> 1) % Passengers.GROUP_MAX


func can_request_stop() -> bool:
	var run := current_run()
	if run.phase != "driving" or run.boss != null or run.alien_transport_active() \
			or run._stop_sign_remaining > 0.0:
		return false
	var marker := run.road_lap()
	if marker <= run.served_stop_lap:
		return false
	var approach_z := run.road_z if run._teammate == null else run.course_z()
	var ahead := Road.stop_z(marker) - approach_z
	return ahead >= STOP_REQUEST_NEAR and ahead <= STOP_REQUEST_FAR


func begin_pull_in() -> void:
	var run := current_run()
	run.phase = "pulling_in"
	run.release_controls()
	run.bonuses.cancel_shared_propulsion()
	run.slip = 0.0
	var partner = run.teammate()
	if partner != null:
		partner.motion.end_dodge()
		partner.motion.reset_dynamics()
		partner.slip = 0.0
	run._phase_time = 0.0
	var marker := run.road_lap()
	_prepare_stop_path(Road.stop_z(marker), stop_side(marker) * run.stop_lane)
	var ahead := _service_path.get_baked_length()
	var entry_speed := run.speed / 3.6
	_service_duration = clampf(ahead / clampf(entry_speed * 0.78, 10.0, 25.0) + 0.65, 1.65, 10.0)
	# Les portes s’ouvrent une fois les deux bus au sol. Le ballon garde ses quatre secondes.
	for player in run.contact_drivers():
		if player.balloon_elapsed >= 0.0:
			_service_duration = maxf(_service_duration, BALLOON_SECONDS - player.balloon_elapsed + 0.1)
	for player in run.contact_drivers():
		player.jumps.land_before(_service_duration)
	_arrival_rate = entry_speed * _service_duration / ahead


func advance(dt: float) -> void:
	var run := current_run()
	run._advance_clock(dt)
	run.jumps.advance(dt)
	run._phase_time = minf(run._phase_time + dt, _service_duration)
	var t := run._phase_time / _service_duration
	match run.phase:
		"pulling_in":
			# La courbe respecte la vitesse d'entrée et s'achève à vitesse nulle.
			var rest := 1.0 - t
			var progress := smoothstep(0.0, 1.0, t) + _arrival_rate * t * rest * rest
			var rate := 6.0 * t * rest + _arrival_rate * rest * (1.0 - 3.0 * t)
			if _arrival_rate > 2.0:
				# Même après une fusée demandée très tard, le bus avance toujours vers le quai.
				progress = 1.0 - pow(rest, _arrival_rate)
				rate = _arrival_rate * pow(rest, _arrival_rate - 1.0)
			_follow_stop_path(progress, rate, dt)
			if t >= 1.0:
				run.phase = "boarding"
				run._phase_time = 0.0
				var marker := run.road_lap()
				_service_duration = run.passengers.arrive(run.course_seed, marker, stop_passengers(marker))
				run.steer = 0.0
				_reward_stop_arrival()
		"boarding":
			run.passengers.advance(t)
			if t >= 1.0:
				run.phase = "pulling_out"
				run.served_stop_lap = run.road_lap()
				run.braking = false
				var merge_lane := stop_side(run.served_stop_lap) * (run.stop_lane - Road.STOP_LANE + 1.0)
				_prepare_stop_path(run.road_z + STOP_REJOIN_METRES, merge_lane)
				run._phase_time = 0.0
				_service_duration = STOP_REJOIN_SECONDS
				_reward_stop_departure()
		"pulling_out":
			_follow_stop_path(t * t, 2.0 * t, dt)
			if t >= 1.0:
				run.cinematics.resume_driving()
				run.steer = 0.0


func _reward_stop_arrival() -> void:
	var run := current_run()
	run.health = MAX_HEALTH
	if run.scenic:
		run.event_happened.emit("stop_arrived", 0)
		return
	run.scoring.record("stop_arrived")


func _reward_stop_departure() -> void:
	var run := current_run()
	if run.scenic:
		run.event_happened.emit("stop_departed", 0)
		return
	run.scoring.reward("stop_departed", 300)


func follow_driver(driver, dt: float) -> void:
	var run := current_run()
	if driver.phase == "boarding" and run.phase != "boarding":
		_reward_stop_arrival()
	if driver.served_stop_lap > run.served_stop_lap:
		run.served_stop_lap = driver.served_stop_lap
		_reward_stop_departure()
	run.phase = driver.phase
	run.braking = driver.braking
	var side := stop_side(driver.road_lap())
	var lane_at_stop: float = driver.lane_x - side * 0.85
	run.lane_x = lerpf(run.lane_x, lane_at_stop, 1.0 - exp(-3.0 * dt))
	var metres := maxf(0.0, Road.metres_at_z(driver.course_z()) - Road.metres_at_z(run.course_z()))
	run.depth_offset = driver.depth_offset
	run.distance += metres
	run.bonuses.advance(metres)
	run.scoring.update_score()


func begin_respawn(driver, approach_distance: float, duration: float) -> void:
	var run := current_run()
	var side: float = driver.stop_side(driver.road_lap())
	run.road_z = driver.road_z - approach_distance
	run.lane_x = driver.lane_x - side * 1.8
	run.world_heading = atan(road_slope(run.road_z))
	run.heading = 0.0
	run.steer = 0.0
	run.time = driver.time
	run.lap = driver.lap
	run.lap_progress = driver.lap_progress
	run.biome = driver.biome
	run.depth_offset = driver.depth_offset
	run.target_speed = driver.target_speed
	run.intro_progress = 1.0
	run.stop_progress = 0.0
	run.crash_progress = 0.0
	run.crash_entry_height = 0.0
	run.reset_coach()
	run.phase = "respawning"
	run.release_controls()
	_service_duration = duration
	_prepare_stop_path(driver.road_z, driver.lane_x - side)
	run.scoring.record("coach_respawning")


func advance_respawn(driver, dt: float) -> void:
	var run := current_run()
	var t := clampf(driver._phase_time / _service_duration, 0.0, 1.0)
	run.time = driver.time
	_follow_stop_path(smoothstep(0.0, 1.0, t), 6.0 * t * (1.0 - t), dt, false)
	if t < 1.0:
		return
	run.health = MAX_HEALTH
	run.served_stop_lap = driver.road_lap()
	run.phase = "boarding"
	run.release_controls()
	run.scoring.record("coach_revived")


## Courbe dans le plan (Z local, X monde). La vitesse suit sa longueur réelle,
## même si le bus arrive en travers depuis l'accotement opposé.
func _prepare_stop_path(target_z: float, target_lane: float) -> void:
	var run := current_run()
	_service_from_z = run.road_z
	_service_target_z = target_z
	_service_target_lane = target_lane
	_service_path.clear_points()
	_service_path.bake_interval = 0.20
	var span := target_z - run.road_z
	var segments := ceili(span / 5.0)
	for i in range(segments + 1):
		var u := float(i) / segments
		var z := run.road_z + u * span
		var offset := lerpf(run.lane_x, target_lane, smoothstep(0.0, 1.0, u)) * LANE_WIDTH
		var tangent := road_slope(z) + (target_lane - run.lane_x) * LANE_WIDTH * 6.0 * u * (1.0 - u) / span
		if i == 0:
			tangent = tan(run.world_heading)
		var handle := Vector2(1.0, tangent) * (span / (3.0 * segments))
		_service_path.add_point(Vector2(u * span, road_x(z) + offset), -handle, handle)


func _follow_stop_path(progress: float, rate: float, dt: float, count_trip := true) -> void:
	var run := current_run()
	var previous_z := run.road_z
	var previous_x := road_x(run.road_z) + run.lane_x * LANE_WIDTH
	var length := _service_path.get_baked_length()
	var pose := _service_path.sample_baked_with_rotation(progress * length)
	run.road_z = _service_from_z + pose.origin.x
	run.lane_x = (pose.origin.y - road_x(run.road_z)) / LANE_WIDTH
	run.world_heading = pose.get_rotation()
	if progress >= 1.0:
		run.road_z = _service_target_z
		run.lane_x = _service_target_lane
		run.world_heading = atan(road_slope(run.road_z))
	run.heading = run.world_heading - atan(road_slope(run.road_z))
	run.steer = move_toward(run.steer, clampf(run.heading / MAX_HEADING, -1.0, 1.0), 6.0 * dt)
	run.speed = rate * length / _service_duration * 3.6
	run.gear = mini(6, 1 + floori(run.speed / 21.0))
	run.rpm = roundi(850.0 + run.speed * 80.0 / (1.0 + (run.gear - 1) * 0.64))
	if not count_trip:
		run.motion.update_wheel_contact()
		return
	var dx := road_x(run.road_z) + run.lane_x * LANE_WIDTH - previous_x
	var dz := run.road_z - previous_z
	var travelled_metres := sqrt(dx * dx + dz * dz)
	run.distance += travelled_metres
	run.bonuses.advance(travelled_metres)
	run.motion.update_wheel_contact(true)
	run._update_course(dz)


func valid_path() -> bool:
	return _service_path.point_count >= 2 and is_finite(_service_duration) and _service_duration > 0.0
