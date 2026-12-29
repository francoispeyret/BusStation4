extends "res://arcade/run/controller.gd"
## Collision et dépassement des objets. Chaque pilote valide son propre passage.

var _random_state := 0
var _passed_objects: Dictionary[int, bool] = {}


func _radar_margin(radar: Dictionary) -> int:
	var run := current_run()
	return int(radar.get("speed_limit", DEFAULT_RADAR_LIMIT)) - roundi(run.speed)


func radar_speed_ok(radar: Dictionary) -> bool:
	var run := current_run()
	var margin := _radar_margin(radar)
	return margin > 0 if run.boss is Michu else margin >= 0


# Les effets au contact n'utilisent pas les tirages de placement.
func _random() -> float:
	_random_state = (_random_state * 1664525 + 1013904223) & 0xffffffff
	return float(_random_state) / 4294967296.0


func check_objects(travel: float) -> void:
	var run := current_run()
	var driver = run.world_driver()
	var deferred: bool = driver.transport.defer_warps()
	var shared: Array[Dictionary] = driver._objects
	var delta := run.boss_relative_z(0.0)
	var dodges := 0
	# Un obstacle reste accessible tant que le bus peut revenir à sa hauteur.
	var depth_z := run.road_z - run.course_z()
	for object in shared:
		if run._world_driver == null:
			object.z -= travel
			# Un seul avertissement partagé, avant d'arriver à la rangée de sorts.
			if object.z <= RoadPatterns.SUPPLY_WARNING_METRES and object.has("warning"):
				if object.z > 0.0 and not run.alien_transport_active():
					run.scoring.record(object.warning)
				object.erase("warning")
		if object.type == Jackie.DISCO_BALL and run.boss is Jackie and not object.get("collected", false):
			run.boss.try_reveal_disco_ball(driver, object)
		var local_z: float = object.z + delta
		# La boule de Jackie se révèle au loin, avant les tests de collision.
		if local_z > RoadHazards.CONTACT_RANGE or run.has_passed_object(object) or object.has("impact") \
				or object.get("collected", false) or object.has("flight") or run.health <= 0.0 or run.alien_transport_active():
			continue
		var reach := RoadHazards.CONTACT_RANGE if RoadHazards.DEFINITIONS.has(object.type) else 4.5
		if local_z <= reach and run.bonuses.snowplow_at(run.road_z + local_z, object.lane) == null:
			var bus_x := road_x(run.road_z) + run.lane_x * LANE_WIDTH
			if check_contact(object, bus_x, local_z, depth_z):
				dodges += 1
	if run._world_driver == null:
		prune()
	if dodges > 0:
		run.scoring.reward("dodge", 10, 0, dodges)
	if not deferred:
		driver.transport.finish_warps()


func prune(keep_rear := true) -> void:
	var run := current_run()
	var partner = run.teammate()
	var plowing: bool = not run.snowplow.is_empty() or (partner != null and not partner.snowplow.is_empty())
	var rear_z := run.course_z() - (Road.REAR_VISIBILITY_METRES if keep_rear else 0.0)
	var kept := 0
	for index in run._objects.size():
		var object := run._objects[index]
		if run.road_z + object.z > rear_z and not object.get("collected", false):
			var plow = run.bonuses.snowplow_at(run.road_z + object.z, object.lane) if plowing else null
			if plow == null or object.has("flight"):
				if kept != index:
					run._objects[kept] = object
				kept += 1
				continue
			plow.bonuses.record_snowplowed(object, "objects", run.road_z - plow.road_z)
		_passed_objects.erase(object.id)
		if partner != null:
			partner.contacts._passed_objects.erase(object.id)
	if kept < run._objects.size():
		run._objects.resize(kept)


func mark_passed(object: Dictionary) -> void:
	var run := current_run()
	var partner = run.teammate()
	if partner != null:
		_passed_objects[object.id] = true
	object.passed = partner == null or partner.contacts._passed_objects.has(object.id)


func check_contact(object: Dictionary, bus_x: float, z: float, depth_z: float) -> bool:
	var run := current_run()
	var object_z := run.road_z + z
	var road_angle := atan(road_slope(object_z)) + float(object.get("yaw", 0.0))
	var offset := road_x(object_z) + float(object.lane) * LANE_WIDTH - bus_x
	var dx := offset * cos(road_angle) - z * sin(road_angle)
	var dz := offset * sin(road_angle) + z * cos(road_angle)
	var type: String = object.type
	var ghost := run.active_bonus == "ghost"
	if type == "ramp":
		if dz <= 0.0:
			mark_passed(object)
			var half_width := ramp_half_width(int(object.get("lane_count", 1)))
			# Au premier contact du rebond, le ballon dirige encore la trajectoire.
			if not ghost and run.jump_height == 0.0 and run.balloon_elapsed < 0.0 and dz >= -2.6 and absf(dx) <= half_width:
				run.jumps.take_off()
		return false
	if type == "radar":
		if dz <= 0.0:
			mark_passed(object)
			if (not ghost and run.jump_height <= RADAR_HEIGHT and dz >= -2.6
					and absf(dx) <= radar_half_width(int(object.get("lane_count", 1)))):
				encounter(object)
		return false
	if run.encounters.is_active() and run.boss.pickup_footprints.has(type):
		var footprint: Vector2 = run.boss.pickup_footprints[type]
		if run.jump_height == 0.0 and _touches(dx, dz, run.world_heading - road_angle, footprint.x, footprint.y):
			mark_passed(object)
			object.collected = true
			run.boss.collect(type, run)
		elif z + depth_z < -4.5:
			mark_passed(object)
		return false
	var hazard: Dictionary = RoadHazards.DEFINITIONS.get(type, {})
	var dimensions: Vector2
	var contact_height: float
	if hazard.is_empty():
		if not FOOTPRINTS.has(type):
			return false
		dimensions = Vector2(FOOTPRINTS[type][0], FOOTPRINTS[type][1])
		contact_height = CONTACT_HEIGHTS.get(type, 0.0)
	else:
		dimensions = object.get("footprint", hazard.footprint)
		contact_height = object.get("contact_height", hazard.height)
	if run.jump_height <= contact_height and _touches(dx, dz, run.world_heading - road_angle, dimensions.x, dimensions.y):
		if object.get("pickup_type", _pickup_type(type)) == "spell":
			if run.spell_queue.size() >= run.spell_capacity() or object.get("spell_owner", run.player_index) != run.player_index:
				return false
		mark_passed(object)
		# Le fantôme peut expirer entre la prise du sort de barrage et le mur.
		if ghost and not object.has("supply"):
			return false
		_record_road_impact(object, object_z)
		if not hazard.is_empty():
			_encounter_road_hazard(object, hazard)
			return false
		object.collected = type not in ["pothole", "rockfall"]
		encounter(object)
	elif z + depth_z < -(4.5 if hazard.is_empty() else RoadHazards.CONTACT_RANGE):
		mark_passed(object)
		return not ghost and not object.get("shoulder", false) \
			and (type in HAZARDS or type in RARE_HAZARDS or type == "rockfall" or type == OIL_SPILL
				or hazard.has("damage") or hazard.get("bumper", false))
	return false


func _record_road_impact(object: Dictionary, object_z: float) -> void:
	var run := current_run()
	# Le mouvement visuel ne modifie pas l’empreinte accessible au second bus.
	var side := signf(float(object.lane))
	if side == 0.0:
		side = signf(object.lane - run.lane_x)
	if side == 0.0:
		side = 1.0 if int(object.id) % 2 != 0 else -1.0
	run.impacts.append({"type": object.type, "object_id": object.id,
		"x": road_x(object_z) + object.lane * LANE_WIDTH, "z": object_z,
		"yaw": atan(road_slope(object_z)), "side": side, "speed": run.speed / 3.6,
		"start": run.time, "duration": IMPACT_DURATIONS.get(object.type, 0.60)})


func _encounter_road_hazard(object: Dictionary, definition: Dictionary) -> void:
	var run := current_run()
	# Les véhicules en panne et les rebonds passent par le contrôleur de dégâts.
	if not definition.get("bumper", false) and object.type not in RoadHazards.BREAKDOWNS and object.type != RoadHazards.COW_PAT:
		run.damage.count_collision()
	if definition.get("bumper", false):
		run.damage.bump_from(object.lane, object.id)
	elif object.type in RoadHazards.BREAKDOWNS:
		Traffic.collide(run, object, definition)
	elif object.type == RoadHazards.COW_PAT:
		run.tire_tracks.soil(run.rear_wheels)
	elif object.type == RoadHazards.DELIVERY_BOX:
		object.collected = true
		run.scoring.record("delivery_box_hit")
	elif run.rocket_remaining <= 0.0 and run.rocket_grace <= 0.0 and not run.damage.blocks_damage():
		run.damage.take_damage(definition.damage)
		run.hit = 0.65
		run.scoring.record("road_hazard_hit")
		if run.health == 0.0:
			run.end_run()


func encounter(object: Dictionary) -> void:
	var run := current_run()
	var type: String = object.get("egg_reward", object.type)
	var is_spell: bool = object.get("pickup_type", _pickup_type(type)) == "spell"
	if is_spell and run.spell_queue.size() >= run.spell_capacity():
		return
	if run._road_items and run.boss == null and LOOT_WEIGHTS.has(object.type) and not object.has("supply"):
		run.world_driver().spawns.collected(type, run.road_z)
	if is_spell:
		if run.store_spell(type):
			run.scoring.reward("jump_stored" if type == "jump" else type, 0 if type == "rocket" else 50, PICKUP_COMBO_GAIN)
		return
	if type in ["cone", "stop_sign", "barrier", "pothole", "rockfall"]:
		run.damage.count_collision()
	match type:
		"hypnosis":
			run._hypnosis_end_distance = run.distance + HYPNOSIS_METRES
			if run.boss is Jackie and object.has("jackie_car_id"):
				run.boss.link_player(run, object.jackie_car_id)
		Jackie.HOTDOG:
			run.damage.hit_boss_projectile()
			return
		"stop_sign":
			run.encounters.record_infraction()
			run.motion.end_dodge()
			run._stop_sign_entry_speed = run.speed
			run._stop_sign_remaining = STOP_SIGN_SECONDS
			run.braking = true
			run.bonuses.cancel_shared_propulsion()
		"oil", OIL_SPILL:
			run.motion.begin_slide(type, -1.0 if _random() < 0.5 else 1.0)
		"barrier", "pothole", "rockfall":
			if type == "pothole" and run.active_bonus == "shock_absorber":
				return
			if run.rocket_remaining > 0.0 or run.rocket_grace > 0.0 or run.damage.blocks_damage():
				return
			run.damage.take_damage(0.5 if type == "rockfall" else 0.25)
			if type == "pothole":
				run.flat = true
			else:
				run.hit = 0.65
		"radar":
			_check_radar(object)
			return
		_:
			if run.bonuses.collect(type):
				return
	run.scoring.record(type)
	if run.health == 0:
		run.end_run()


func _check_radar(object: Dictionary) -> void:
	var run := current_run()
	if radar_speed_ok(object):
		run.scoring.reward("radar_clear", 80, 25)
		if run.boss is Michu:
			run.boss.pass_limiter(run)
	elif _radar_margin(object) == 0:
		run.scoring.record("michu_at_limit")
	else:
		run.encounters.record_infraction()
		run.scoring.reduce_combo(150)
		run.scoring.record("speeding", -100)
		run.radar_speeding.emit(object.lane, run.world_driver().road_z + object.z)


func clear_landing_zone(keep_pickups := false) -> void:
	var run := current_run()
	var driver = run.world_driver()
	var partner = run.teammate()
	var delta := run.boss_relative_z(0.0)
	driver._traffic.clear_landing_zone(delta)
	for index in range(driver._objects.size() - 1, -1, -1):
		var item: Dictionary = driver._objects[index]
		if absf(item.z + delta) < 8.0 and not (keep_pickups and is_pickup(item.type)):
			_passed_objects.erase(item.id)
			if partner != null:
				partner.contacts._passed_objects.erase(item.id)
			driver._objects.remove_at(index)
