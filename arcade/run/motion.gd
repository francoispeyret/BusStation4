extends "res://arcade/run/controller.gd"
## Pilotage, esquive, moteur et contacts des pneus avec la chaussée.

var _input := 0.0
var _yaw_rate := 0.0
var _lane_motion := 0.0
var _dodge_lanes := 0.0
var _dodge_forced := false
var _dodge_progress := 0.0
var _dodge_entry_heading := 0.0
var _recent_dodges := PackedFloat64Array()
var _slip_scale := 1.0
var _slide_direction := 1.0
var _max_depth_offset := SOLO_DEPTH_OFFSET


func reset_dynamics() -> void:
	_yaw_rate = 0.0
	current_run().suspension.reset()


func reset(start_lane: float, cinematic: bool) -> void:
	var run := current_run()
	_recent_dodges.clear()
	_slip_scale = 1.0
	_input = 0.0
	_lane_motion = 0.0
	_dodge_lanes = 0.0
	_dodge_forced = false
	_slide_direction = 1.0
	run.lane_x = start_lane
	run.depth_offset = 0.0
	run.world_heading = atan(road_slope(run.road_z))
	run.heading = 0.0
	run.steer = 0.0
	run.target_speed = INITIAL_TARGET_SPEED
	run.speed = 0.0 if cinematic else run.target_speed
	run.gear = 1 + floori(run.speed / 21.0)
	run.rpm = roundi(850 + run.speed * 28)
	run.braking = false
	run.tire_tracks.reset()
	update_wheel_contact()


func begin_slide(kind: String, side: float) -> void:
	var run := current_run()
	end_dodge()
	# "oil" est la flaque d’eau historique. L’huile ne dépend pas d’Hydrophobe.
	_slip_scale = 1.0 - 0.1 * int(run.talent_ranks.get("hydro", 0)) if kind == "oil" else 1.0
	_slide_direction = side
	run.slip = SLIP_SECONDS * _slip_scale
	if run.teammate() == null:
		run.speed *= 0.8


func request_dodge(direction: int) -> void:
	var run := current_run()
	if direction == 0:
		return
	var side := signi(-direction if run.hypnosis_distance_remaining > 0.0 and run.phase == "driving" else direction)
	if run.jump_height > 0.0 or run.phase == "crashing":
		run.jumps.request_spin(Vector3.DOWN * side)
		return
	if (run.dodging or run.phase != "driving" or run.scenic or run.finished or run.health <= 0.0
			or run.speed <= 0.0 or run.slip > 0.0 or run.balloon_elapsed >= 0.0
			or run.alien_transport_active() or run._stop_sign_remaining > 0.0):
		return
	var relative := Median.relative_metres(run, Road.metres_at_z(run.road_z), Median.REAR_CLEARANCE)
	var room := _outer_lane(run, relative) - side * run.lane_x
	if Median.divided(relative) and side * run.lane_x < 0.0:
		room = absf(run.lane_x) - Median.lane(1.0, Median.shape(relative))
	if room <= 0.0 or is_zero_approx(room):
		return
	var width := 1.0
	if run.career or run.coop_talents:
		while not _recent_dodges.is_empty() and run.time + 1e-8 >= _recent_dodges[0] + DODGE_WINDOW:
			_recent_dodges.remove_at(0)
		var rank := int(run.talent_ranks.get("dodge", 0))
		width = Talents.dodge_width(rank, _recent_dodges.size())
		# Au plancher, seules les dernières esquives retardent la récupération.
		_recent_dodges.append(run.time)
		if _recent_dodges.size() > rank:
			_recent_dodges.remove_at(0)
	begin_dodge(side * minf(width, room))


func begin_dodge(lanes_to_cross: float, forced := false) -> void:
	var run := current_run()
	_yaw_rate = 0.0
	_dodge_lanes = lanes_to_cross
	_dodge_forced = forced
	_dodge_progress = 0.0
	_dodge_entry_heading = run.heading


func end_dodge() -> void:
	var run := current_run()
	if not run.dodging:
		return
	_dodge_lanes = 0.0
	_dodge_forced = false
	run.steer = 0.0
	run.heading = 0.0
	run.world_heading = atan(road_slope(run.road_z))


func roll_along_road(path: float, dt: float) -> void:
	var run := current_run()
	if path <= 0.0:
		return
	var travel := path * cos(run.world_heading)
	var bus_x := road_x(run.road_z) + run.lane_x * LANE_WIDTH + path * sin(run.world_heading)
	var previous_lane := run.lane_x
	run.road_z += travel
	var road_angle := atan(road_slope(run.road_z))
	run.heading *= exp(-2.0 * dt)
	run.world_heading = road_angle + run.heading
	limit_to_roadside(bus_x, road_angle)
	guide_median(previous_lane, dt)
	update_wheel_contact(true)
	for object in run._objects:
		object.z -= travel


func coach_contact_limit() -> Vector2:
	var run := current_run()
	return Vector2(run.drivable_half_width - BUS_HALF_WIDTH - 0.16, _max_depth_offset)


func update_speed(dt: float, powered: bool, shared_boost: bool, shoulder_limited: bool) -> void:
	var run := current_run()
	if run._stop_sign_remaining > 0.0:
		run._stop_sign_remaining = maxf(0.0, run._stop_sign_remaining - dt)
		if is_zero_approx(run._stop_sign_remaining):
			run._stop_sign_remaining = 0.0
		run.speed = minf(run.speed, run._stop_sign_entry_speed * run._stop_sign_remaining / STOP_SIGN_SECONDS)
	elif powered:
		run.speed = move_toward(run.speed, ROCKET_SPEED, 55.0 * dt)
	elif run.boost > 0.0 or shared_boost:
		run.speed = move_toward(run.speed, maxf(run.speed, maxf(BOOST_SPEED, run.target_speed)), 36.0 * dt)
	else:
		var target := run.target_speed
		if shoulder_limited:
			var relief := 10.0 * int(run.talent_ranks.get("offroad", 0))
			target = minf(run.target_speed, run.target_speed * SHOULDER_SPEED_FACTOR + relief)
		if run.braking:
			target = minf(34.0, target)
		var rate := 62.0 + 1.5 * maxf(0.0, run.speed - 165.0) if run.speed > target else 13.0
		run.speed = move_toward(run.speed, target, rate * dt)


func update_drive_engine() -> void:
	var run := current_run()
	run.gear = mini(6, 1 + floori(run.speed / 21.0))
	run.rpm = roundi(1500.0 + run.speed * 89.0 / (1.0 + (run.gear - 1) * 0.64))


static func wheel_angle(steering: float, speed_kmh: float) -> float:
	return steering * 0.28 / (1.0 + absf(speed_kmh) / 72.0)


func _turn(path: float, dt: float, angle: float, grip: float) -> float:
	if path <= 0.0:
		_yaw_rate = 0.0
		return 0.0
	# La roue intérieure se déleste. La trajectoire s’élargit sous un appui
	# soutenu, mais le contre-braquage reste disponible immédiatement.
	var lean := current_run().suspension.deflection.z * signf(angle)
	grip *= 1.0 - 0.22 * smoothstep(0.055, 0.20, lean)
	var target := path / dt / WHEELBASE * tan(angle) * grip
	var response := 32.0 if target * _yaw_rate < 0.0 else 21.0
	var previous := _yaw_rate
	_yaw_rate = lerpf(previous, target, 1.0 - exp(-response * dt))
	var yaw := target * dt + (previous - _yaw_rate) / response
	if target == 0.0 and absf(_yaw_rate) < 0.0001:
		_yaw_rate = 0.0
	return yaw


func steering_motion(path: float, dt: float, command: float, remaining_slip: float, speed_kmh: float) -> float:
	var run := current_run()
	if run.dodging and not _dodge_forced and path <= 0.0:
		end_dodge()
	if run.dodging:
		# Chaque sous-pas propose son déplacement aux contacts, sans rattraper un écart imposé.
		var before := smoothstep(0.0, 1.0, _dodge_progress)
		_dodge_progress = minf(1.0, _dodge_progress + dt / DODGE_SECONDS)
		run.steer = _dodge_lanes * sin(TAU * _dodge_progress)
		return _dodge_lanes * LANE_WIDTH * (smoothstep(0.0, 1.0, _dodge_progress) - before)
	var previous_steer := run.steer
	var response := 14.0 if command * run.steer >= 0.0 and command != 0.0 else 22.0
	run.steer += (command - run.steer) * (1.0 - exp(-response * dt))
	if command == 0.0 and absf(run.steer) < 0.0001:
		run.steer = 0.0
	var grip := 0.74 if run.flat else 1.0
	if run.guidance_enabled and remaining_slip == 0.0:
		_yaw_rate = 0.0
		# La commande déplace le bus par rapport à la route. Le relâchement
		# garde le décalage choisi, sans avoir à contre-braquer.
		var travel := minf(PLACEMENT_SPEED * dt, path * tan(MAX_HEADING)) * grip
		var relative := Median.relative_metres(run, Road.metres_at_z(run.road_z))
		var edge := _outer_lane(run, relative) * LANE_WIDTH
		var offset := run.lane_x * LANE_WIDTH
		var target := clampf(offset + command * travel, -edge, edge)
		# Revenir progressivement sur la chaussée après une glissade ou une poussée.
		return move_toward(offset, target, travel) - offset
	var angle := wheel_angle((previous_steer + run.steer) * 0.5, speed_kmh)
	var slip_yaw := 0.0
	if remaining_slip > 0.0:
		grip = 0.55
		var slide := remaining_slip / _slip_scale
		slip_yaw = _slide_direction * 2.1 * sin(slide * 8.3) * sin(PI * slide / SLIP_SECONDS)
	var previous_heading := run.world_heading
	var road_angle := atan(road_slope(run.road_z))
	var heading := previous_heading + _turn(path, dt, angle, grip) + slip_yaw * dt
	run.world_heading = clampf(heading, road_angle - MAX_HEADING, road_angle + MAX_HEADING)
	if run.world_heading != heading:
		_yaw_rate = 0.0
	if path == 0.0:
		return 0.0
	var next_z := Road.z_at_distance(Road.metres_at_z(run.road_z) + path)
	var mid_heading := (previous_heading + run.world_heading) * 0.5
	# Le jeu avance le long du parcours tandis que la trajectoire latérale suit le cap du bus.
	return (next_z - run.road_z) * tan(mid_heading) + road_x(run.road_z) - road_x(next_z)


func drive(forward_metres: float, lateral_metres: float, dt: float, reference_z: float, align_with_road: bool) -> float:
	var run := current_run()
	var previous_z := run.road_z
	if reference_z != INF:
		run.road_z = run._road_z_at_course(reference_z)
	elif forward_metres != 0.0:
		run.road_z = Road.z_at_distance(Road.metres_at_z(run.road_z) + forward_metres)
	var previous_lane := run.lane_x
	var offset := previous_lane * LANE_WIDTH
	var road_angle := atan(road_slope(run.road_z))
	if run.dodging:
		if align_with_road or is_equal_approx(_dodge_progress, 1.0):
			end_dodge()
		else:
			var entry := _dodge_entry_heading * (1.0 - smoothstep(0.0, 0.5, _dodge_progress))
			var drift := _dodge_lanes * DODGE_YAW * sin(PI * _dodge_progress)
			run.world_heading = road_angle + clampf(entry + drift, -MAX_HEADING, MAX_HEADING)
	elif run.guidance_enabled and run.slip == 0.0:
		# Le bus se redresse en un dixième de seconde sans prolonger le déplacement.
		var target := DODGE_YAW * lateral_metres / (PLACEMENT_SPEED * dt)
		run.world_heading = road_angle + move_toward(run.heading, target, DODGE_YAW * dt / 0.1)
	if align_with_road:
		_yaw_rate = 0.0
		run.lane_x = (offset + lateral_metres) / LANE_WIDTH
		run.world_heading = road_angle
	elif limit_to_roadside(road_x(run.road_z) + offset + lateral_metres, road_angle):
		_yaw_rate = 0.0
		run.world_heading += (road_angle - run.world_heading) * (1.0 - exp(-7.0 * dt))
	run.heading = run.world_heading - road_angle
	guide_median(previous_lane, dt, INF if align_with_road else previous_z)
	_lane_motion = run.lane_x - previous_lane
	return run.road_z - previous_z


static func _merging_solo(run: Run, relative: float) -> bool:
	return run.lanes == LANES and relative + REAR_AXLE_Z + WHEELBASE > Median.LENGTH - Median.TRANSITION


static func _outer_lane(run: Run, relative: float) -> float:
	var split := Median.shape(relative)
	if _merging_solo(run, relative):
		# La voie supplémentaire du solo disparaît à hauteur de l’essieu avant.
		return Median.lane(1.0, split) + Median.shape(relative + REAR_AXLE_Z + WHEELBASE)
	return Median.road_edge(run, split) / LANE_WIDTH - 0.5


func _branch_side(previous_lane: float) -> float:
	if not is_zero_approx(previous_lane):
		return signf(previous_lane)
	if _input != 0.0:
		return signf(_input)
	return -1.0 if current_run().player_index == 0 else 1.0


func median_contact_limit(path: float, placement: float) -> float:
	var run := current_run()
	var depth := clampf(run.depth_offset + placement, 0.0, _max_depth_offset) - run.depth_offset
	var metres := Road.metres_at_z(run.road_z) + path + depth
	var relative := Median.relative_metres(run, metres, Median.REAR_CLEARANCE)
	if not Median.divided(relative):
		return 0.0
	# Au contact, les deux caisses s’alignent sur la tangente de la route.
	var slope := road_slope(Road.z_at_distance(metres))
	var inner := Median.clearance(relative, BUS_HALF_WIDTH * sqrt(1.0 + slope * slope))
	if run.guidance_enabled and run.slip == 0.0:
		inner = maxf(inner, Median.inner_lane(relative))
	return _branch_side(run.lane_x) * inner


## Le signe du décalage identifie la branche, y compris à la reprise d’une course.
func guide_median(previous_lane: float, dt: float, previous_z := INF) -> void:
	var run := current_run()
	var relative := Median.relative_metres(run, Road.metres_at_z(run.road_z), Median.REAR_CLEARANCE)
	if not Median.divided(relative):
		return
	var side := _branch_side(previous_lane)
	var offset := side * run.lane_x * LANE_WIDTH
	var angle := run.heading
	var span := BUS_HALF_WIDTH * absf(cos(angle)) + BUS_HALF_LENGTH * absf(sin(angle))
	var inner := Median.clearance(relative, span / cos(atan(road_slope(run.road_z))))
	var guided := run.guidance_enabled and run.slip == 0.0
	if guided and not run.dodging:
		# Le guidage suit le centre de la voie choisie, même au retour des voies.
		if previous_z != INF:
			var previous := relative + Road.metres_at_z(previous_z) - Road.metres_at_z(run.road_z)
			offset += Median.HALF_WIDTH * (Median.guidance(relative) - Median.guidance(previous))
		inner = maxf(inner, Median.inner_lane(relative))
	elif offset < inner:
		run.heading *= exp(-10.0 * dt)
		run.world_heading = atan(road_slope(run.road_z)) + run.heading
	# Même pendant une esquive en fusée, accompagner la fermeture de la voie supplémentaire.
	if guided and _merging_solo(run, relative):
		offset = minf(offset, _outer_lane(run, relative) * LANE_WIDTH)
	run.lane_x = side * maxf(offset, inner) / LANE_WIDTH


func limit_to_roadside(bus_x: float, road_angle: float) -> bool:
	var run := current_run()
	var angle := run.world_heading - road_angle
	var half_span := BUS_HALF_WIDTH * absf(cos(angle)) + BUS_HALF_LENGTH * absf(sin(angle))
	var edge := Median.drivable_edge(run, Median.factor(run, run.road_z))
	var limit := edge - (half_span + 0.16) / cos(road_angle)
	var offset := bus_x - road_x(run.road_z)
	run.lane_x = clampf(offset, -limit, limit) / LANE_WIDTH
	return absf(offset) > limit


func update_wheel_contact(rolling := false) -> void:
	var run := current_run()
	run.shoulder_contact = 0.0
	var s := sin(run.world_heading)
	var c := cos(run.world_heading)
	var bus_x := road_x(run.road_z) + run.lane_x * LANE_WIDTH
	# Les quatre pneus partagent le même tronçon, chacun à sa propre abscisse.
	var centre := Road.metres_at_z(run.road_z)
	var median_start := centre - Median.relative_metres(run, centre, Median.REAR_CLEARANCE)
	var lift := run.suspension.inside_lift()
	for wheel in run.rear_wheels:
		wheel.x = bus_x + wheel.side * BUS_HALF_WIDTH * c + REAR_AXLE_Z * s
		wheel.z = run.road_z - wheel.side * BUS_HALF_WIDTH * s + REAR_AXLE_Z * c
		var rear := _tire_contact(wheel.x, wheel.z, median_start)
		var front := _tire_contact(wheel.x + WHEELBASE * s, wheel.z + WHEELBASE * c, median_start)
		# Mémoriser le survol de la bordure même quand les roues se lèvent.
		# La retombée au même endroit ne donne pas une seconde impulsion.
		var overlap := Vector2(front, rear)
		var previous: Vector2 = wheel.get("edge_overlap", overlap)
		wheel.edge_overlap = overlap
		if run.jump_height > 0.0 or lift * wheel.side > 0.0:
			wheel.contact = 0.0
			continue
		if rolling and run.phase == "driving":
			var hit := (overlap - previous).max(Vector2.ZERO)
			if hit != Vector2.ZERO:
				run.suspension.cross_edge(wheel.side, hit.x, hit.y)
		wheel.contact = rear
		run.shoulder_contact += rear + front
	run.shoulder_contact *= 0.25
	run.tire_tracks.update(run.rear_wheels, rolling, run.jump_height == 0.0)


func _tire_contact(x: float, z: float, median_start: float) -> float:
	var run := current_run()
	var offset := absf(x - road_x(z))
	var gate := run.toll
	var plaza := Toll.fork(z - gate.z) if gate != null else 0.0
	var beyond := offset - run.road_half_width
	if plaza > 0.0:
		beyond = maxf(beyond - Toll.WIDENING * plaza, Toll.INNER_EDGE * plaza - offset)
	elif median_start != INF:
		var relative := Road.metres_at_z(z) - median_start
		var split := Median.shape(relative)
		beyond = offset - Median.road_edge(run, split)
		# Ne pas pénaliser les roues qui passent sur la pointe pendant le choix et le guidage.
		if relative >= Median.TRANSITION and split > 0.0:
			beyond = maxf(beyond, Median.INNER_EDGE * split - offset)
	return clampf(0.5 + beyond / TIRE_WIDTH, 0.0, 1.0)


func set_input(steering: float) -> void:
	var run := current_run()
	_input = signf(_dodge_lanes) if run.dodging and not _dodge_forced else steering


func valid() -> bool:
	var run := current_run()
	if not is_finite(_yaw_rate) or absf(_yaw_rate) > 10.0:
		return false
	for wheel in run.rear_wheels:
		var overlap = wheel.get("edge_overlap", Vector2.ZERO)
		if not overlap is Vector2 or not overlap.is_finite() or overlap != overlap.clamp(Vector2.ZERO, Vector2.ONE):
			return false
	if not is_finite(_slip_scale) or _slip_scale < 0.7 or _slip_scale > 1.0:
		return false
	if _recent_dodges.size() > run.talent_ranks.get("dodge", 0):
		return false
	var previous_dodge := 0.0
	for dodge_time in _recent_dodges:
		if not is_finite(dodge_time) or dodge_time < previous_dodge or dodge_time > run.time:
			return false
		previous_dodge = dodge_time
	return true
