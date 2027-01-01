extends "res://arcade/run/controller.gd"
## Sous-pas de conduite. Les deux placements sont résolus avant les contacts de la route.

var _partner_steering := 0.0
var _partner_depth := 0.0
var _partner_motion_time := 0.0
var _coach_contact := CoopContact.new()


func reset_contact() -> void:
	_coach_contact.reset()


func set_partner_input(steering: float, depth: float) -> void:
	_partner_steering = steering
	_partner_depth = depth
	_partner_motion_time = 0.0


func partner_motion_time() -> float:
	return _partner_motion_time


func advance(dt: float, depth_command: float) -> void:
	var run := current_run()
	run._advance_clock(dt)
	if run.alien_transport_active():
		run.transport.advance_ride(dt)
		return

	_decay_timers(run, dt)
	var partner: Run = run.teammate()
	if partner != null and (partner.health <= 0.0 or partner.phase != "driving"):
		_coach_contact.reset()
		partner = null
	var command := Vector2(run.motion._input, depth_command).limit_length()
	var other := _partner_command(partner)
	var placement := Vector2(0.0, command.y * PLACEMENT_SPEED * dt)
	var second := Vector2(0.0, other.y * PLACEMENT_SPEED * dt)
	var adjustment := _depth_adjustment(run, depth_command, placement.y)
	if partner != null:
		var extra := _depth_adjustment(partner, _partner_depth, second.y)
		# Deux appuis opposés se compensent. Deux appuis identiques ne se cumulent pas.
		adjustment = clampf(adjustment + extra, minf(0.0, minf(adjustment, extra)),
			maxf(0.0, maxf(adjustment, extra)))
	var maximum := MAX_TARGET_SPEED + 5.0 * int(run.talent_ranks.get("speed", 0))
	run.target_speed = clampf(run.target_speed + adjustment * TARGET_SPEED_RATE * dt, 0.0, maximum)

	var forced_braking := run._stop_sign_remaining > 0.0
	var previous_speed := run.speed
	var previous_heading := run.world_heading
	var partner_heading := partner.world_heading if partner != null else 0.0
	var path := _shared_path(run, partner, dt, forced_braking)
	placement.x = run.motion.steering_motion(path, dt, command.x, run.slip, run.speed)
	var contact := {}
	if partner != null and not partner.alien_transport_active():
		second.x = partner.motion.steering_motion(path, dt, other.x, maxf(0.0, partner.slip - dt), run.speed)
		if absf(run.jump_height - partner.jump_height) < 1.10:
			contact = _coach_contact.resolve(run, partner, placement, second, command, other, dt, path)
		else:
			_coach_contact.reset()
	elif partner != null:
		_coach_contact.reset()

	var touching := not contact.is_empty()
	if touching:
		placement = contact.first
		second = contact.second
	var travel := _move(run, dt, path, placement, touching, forced_braking, previous_speed, previous_heading)
	if partner != null:
		# Le second bus teste déjà les objets dans le nouveau repère du pilote.
		for object in run._objects:
			object.z -= travel
		travel = 0.0
		_follow_driver(partner, run, dt, path, second, touching, forced_braking, partner_heading)
		_partner_motion_time += dt
		if touching and contact.spark:
			_record_coop_bump(contact, partner)

	if run._world_driver == null and run.boss != null and not run.encounters.advance_combat(dt, command, other):
		return
	_finish_motion(run, travel, forced_braking, dt)


func _partner_command(partner: Run) -> Vector2:
	if partner == null:
		return Vector2.ZERO
	var steering := clampf(_partner_steering, -1.0, 1.0) if is_finite(_partner_steering) else 0.0
	partner.motion.set_input(-steering if partner.hypnosis_distance_remaining > 0.0 else steering)
	return Vector2(partner.motion._input, _partner_depth).limit_length()


static func _decay_timers(run: Run, dt: float) -> void:
	run.boost = maxf(0.0, run.boost - dt)
	run.slip = maxf(0.0, run.slip - dt)
	run.rocket_grace = maxf(0.0, run.rocket_grace - dt)


# Seule la part de commande exercée en butée modifie la consigne de vitesse.
static func _depth_adjustment(run: Run, command: float, requested: float) -> float:
	if requested == 0.0:
		return 0.0
	var travelled := clampf(run.depth_offset + requested, 0.0, run.motion._max_depth_offset) - run.depth_offset
	return command * (1.0 - clampf(travelled / requested, 0.0, 1.0))


static func _shared_path(run: Run, partner: Run, dt: float, forced_braking: bool) -> float:
	var shoulder := run.shoulder_contact > 0.0 or (partner != null
		and not partner.alien_transport_active() and partner.shoulder_contact > 0.0)
	var rocket := not forced_braking and (run.rocket_remaining > 0.0 or (partner != null and partner.rocket_remaining > 0.0))
	var boost := partner != null and partner.boost > dt
	var previous_speed := run.speed
	run.motion.update_speed(dt, rocket, boost, shoulder)
	var limit := run.route.toll_speed_limit()
	run.speed = minf(run.speed, limit)
	run.motion.update_drive_engine()
	var path_speed := previous_speed if rocket else run.speed
	if forced_braking:
		path_speed = (previous_speed + run.speed) * 0.5
	return minf(path_speed, limit) * dt / 3.6


static func _move(run: Run, dt: float, path: float, placement: Vector2, touching: bool,
		forced_braking: bool, previous_speed: float, previous_heading: float, reference_z := INF) -> float:
	var previous_depth := run.depth_offset
	run.depth_offset = clampf(previous_depth + placement.y, 0.0, run.motion._max_depth_offset)
	var depth_travel := run.depth_offset - previous_depth
	var travel := run.motion.drive(path + depth_travel, placement.x, dt, reference_z, touching)
	run.route.guide_through_toll(dt)
	run.distance += path
	run.bonuses.advance(path)
	if run.rocket_remaining > 0.0 and not forced_braking:
		run.rocket_remaining = maxf(0.0, run.rocket_remaining - path)
		if run.rocket_remaining < 1e-8:
			run.rocket_remaining = 0.0
			run.rocket_grace = 2.0
	run.jumps.advance(dt)
	run.suspension.advance(dt, previous_speed, previous_heading)
	run.motion.update_wheel_contact(true)
	run.scoring.apply_shoulder_penalty(path)
	return travel


static func _follow_driver(partner: Run, driver: Run, dt: float, path: float, placement: Vector2,
		touching: bool, driver_braking: bool, previous_heading: float) -> void:
	var previous_speed := partner.speed
	partner.braking = driver.braking
	partner._advance_clock(dt)
	_decay_timers(partner, dt)
	var forced_braking := partner._stop_sign_remaining > 0.0
	if forced_braking:
		# Décompter le STOP personnel avant de copier la vitesse commune.
		partner.motion.update_speed(dt, false, false, false)
	partner.speed = driver.speed
	partner.target_speed = driver.target_speed
	partner.motion.update_drive_engine()
	var travel := _move(partner, dt, path, placement, touching, forced_braking or driver_braking,
		previous_speed, previous_heading, driver.course_z())
	_finish_motion(partner, travel, forced_braking, dt)


static func _finish_motion(run: Run, travel: float, forced_braking: bool, dt: float) -> void:
	run._update_course(travel)
	if forced_braking and run._stop_sign_remaining == 0.0:
		run.encounters.start_pending()
	if run._alien_transport != null and not run.alien_transport_active():
		run.transport.advance_departure(dt)


func _record_coop_bump(contact: Dictionary, partner) -> void:
	var run := current_run()
	var point: Vector2 = contact.point
	var z := Road.z_at_distance(Road.metres_at_z(run.course_z()) + point.y)
	run.impacts.append({
		"type": "coop_bump", "x": road_x(z) + point.x, "z": z, "yaw": atan(road_slope(z)),
		"height": 0.5 * (run.jump_height + partner.jump_height), "strength": contact.strength,
		"start": run.time, "duration": CoopContact.BUMP_SECONDS,
	})
	if not contact.sound.is_empty():
		run.scoring.record(contact.sound)
