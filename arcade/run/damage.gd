extends "res://arcade/run/controller.gd"
## Dégâts, boucliers et rebonds contre le trafic ou un obstacle.


func count_collision(vehicle := false) -> void:
	var run := current_run()
	if run.career:
		run.quests.collect("collisions", 1)
		if vehicle:
			run.quests.collect("vehicles", 1)


func hit_traffic(kind: String, side: float, breakdown: Dictionary = {}) -> void:
	var run := current_run()
	count_collision(true)
	var heavy := kind in Traffic.HEAVY_VEHICLES
	# Seuls les poids lourds en circulation traversent la protection de la fusée.
	if (run.rocket_remaining > 0.0 or run.rocket_grace > 0.0) and (not breakdown.is_empty() or not heavy):
		if breakdown.is_empty():
			run.scoring.record("car_hit")
		return
	if blocks_damage():
		return
	take_damage(breakdown.get("damage", 1.0 if heavy else 0.5))
	if heavy and run.health == 0.0:
		run.end_run()
		run.phase = "crashing"
		run.crash_side = side
		run.crash_entry_height = run.jump_height
		run.jumps.reset()
		run.speed = 0.0
		run.gear = 1
		run.rpm = 0
		run.scoring.record("bus_crash")
		return
	run.hit = 0.65
	if not breakdown.is_empty():
		run.scoring.record("road_hazard_hit")
	elif heavy:
		run.scoring.record("truck_hit" if kind == "garbage_truck" else "bus_hit")
	else:
		run.boost = 0.0
		run.scoring.record("car_hit")
	if run.health == 0:
		run.end_run()


func bump_from(obstacle_lane: float, obstacle_id: int, vehicle := false) -> void:
	var run := current_run()
	count_collision(vehicle)
	var direction := -signf(run.motion._lane_motion) if absf(run.motion._lane_motion) > 0.0001 else signf(run.lane_x - obstacle_lane)
	if direction == 0.0:
		direction = 1.0 if obstacle_id % 2 != 0 else -1.0
	var road_angle := atan(road_slope(run.road_z))
	var split := Median.factor(run, run.road_z)
	var limit := Median.road_edge(run, split) - (BUS_HALF_WIDTH + 0.16) / cos(road_angle)
	var inner := run.motion.median_contact_limit(0.0, 0.0)
	for side: float in [direction, -direction]:
		var destination := run.lane_x + side
		if inner != 0.0 and signf(inner) * destination * LANE_WIDTH < absf(inner) - 0.0001:
			continue
		if absf(destination) * LANE_WIDTH > limit or _teammate_blocks_bump(destination):
			continue
		# Le rebond impose une voie sans consommer la récupération du pilote.
		run.motion.begin_dodge(side, true)
		run.scoring.record("bumper_contact")
		return
	run.motion.end_dodge()
	run.hit = maxf(run.hit, 0.40)
	run.scoring.record("bumper_contact")


func _teammate_blocks_bump(destination: float) -> bool:
	var run := current_run()
	var partner = run.teammate()
	if partner == null or partner.health <= 0.0 or partner.finished or partner.active_bonus == "ghost" \
			or absf(run.jump_height - partner.jump_height) >= 1.10:
		return false
	var extent: Vector2 = 0.5 * (run.coach_contact_size + partner.coach_contact_size)
	return absf(destination - partner.lane_x) * LANE_WIDTH < extent.x \
		and absf(Road.metres_at_z(run.road_z) - Road.metres_at_z(partner.road_z)) < extent.y


func take_damage(hearts: float) -> void:
	var run := current_run()
	run.last_damage_to_bumper = minf(hearts, run.bumper_health)
	run.last_damage_to_hearts = minf(run.health, hearts - run.last_damage_to_bumper)
	run.bumper_health -= run.last_damage_to_bumper
	run.health -= run.last_damage_to_hearts
	if run.last_damage_to_hearts > 0.0:
		run.scoring.reset_combo()
	if run.last_damage_to_bumper > 0.0 and run.bumper_health == 0.0:
		run.scoring.record("bumper_used")


func hit_boss_projectile(damage := 0.25, event_kind := "boss_player_hit") -> void:
	var run := current_run()
	if run.health <= 0.0 or run.rocket_remaining > 0.0 or run.rocket_grace > 0.0 or blocks_damage():
		return
	take_damage(damage)
	run.hit = 0.65
	run.scoring.record(event_kind)
	if run.health == 0.0:
		run.end_run()


func blocks_damage() -> bool:
	# La protection de reprise n’est pas un bouclier pour les tirs du chasse-neige.
	return current_run().cinematic_protection > 0.0 or consume_shield()


func consume_shield() -> bool:
	var run := current_run()
	var partner = run.teammate()
	if "ultra_turtle" in run.epics or (partner != null and "ultra_turtle" in partner.epics):
		return true
	if not run.shield_active:
		return false
	var golden := run.super_shield_charges > 0
	if golden:
		run.super_shield_charges -= 1
	run.shield_active = run.super_shield_charges > 0
	run.impacts.append({
		"type": "shield_used", "golden": golden, "x": road_x(run.road_z) + run.lane_x * LANE_WIDTH, "z": run.road_z,
		"yaw": run.world_heading - run.spin_axis.y * run.spin_angle, "height": run.jump_height,
		"velocity": Vector2(sin(run.world_heading), cos(run.world_heading)) * (run.speed / 3.6),
		"start": run.time, "duration": SHIELD_BREAK_SECONDS,
	})
	run.scoring.record("shield_block" if run.shield_active else "shield_used")
	return true
