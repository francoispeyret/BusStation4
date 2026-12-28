extends "res://arcade/run/controller.gd"
## Effets immédiats, protections et bonus dont la durée se mesure en mètres.


func reset() -> void:
	var run := current_run()
	cancel_propulsion()
	clear_active()
	run.snowplow.clear()
	run.shield_active = false
	run.spring_ready = false
	run.super_shield_charges = 0
	run.super_spring_charges = 0
	run.bumper_health = 0.0
	run.cinematic_protection = 0.0


func cancel_propulsion() -> void:
	var run := current_run()
	run.boost = 0.0
	run.rocket_remaining = 0.0
	run.rocket_grace = 0.0


## Les sorts sont stockés à part. Ici, le bonus s'applique dès le contact.
func collect(kind: String) -> bool:
	var run := current_run()
	match kind:
		"boost":
			clear_active()
			run.boost = 4.2
			run.scoring.reward(kind, 100, PICKUP_COMBO_GAIN)
		"repair":
			run.health = minf(MAX_HEALTH, run.health + 1.0)
			run.flat = false
			run.slip = 0.0
			run.scoring.reward(kind, 70, PICKUP_COMBO_GAIN)
		"ticket":
			run.scoring.reward(kind, 120, PICKUP_COMBO_GAIN)
		"shield", "super_shield", "spring", "super_spring", "shock_absorber", "ghost", "warp", "bumper":
			apply(kind)
			run.scoring.reward(kind, 50, PICKUP_COMBO_GAIN)
		"rocket":
			# Fusée déjà sur la route dans une sauvegarde antérieure.
			ignite_rocket()
			run.scoring.reward("spell_rocket", 0, PICKUP_COMBO_GAIN)
		_:
			return false
	return true


func apply(kind: String) -> void:
	var run := current_run()
	match kind:
		"shield", "super_shield":
			clear_active()
			if kind == "super_shield":
				run.super_shield_charges = 3
			run.shield_active = true
		"warp":
			run.world_driver().transport.request_warp()
		"bumper":
			run.bumper_health = 1.0
		_:
			activate(kind)


func record_impact(kind: String, duration: float) -> Dictionary:
	var run := current_run()
	var effect := {"type": kind, "start": run.time, "duration": duration,
		"x": road_x(run.road_z) + run.lane_x * LANE_WIDTH, "z": run.road_z, "height": run.jump_height, "yaw": run.world_heading}
	run.impacts.append(effect)
	return effect


func ignite_rocket() -> void:
	var run := current_run()
	clear_active()
	run.rocket_remaining = 400.0
	run.rocket_grace = 0.0


func cancel_shared_propulsion() -> void:
	var run := current_run()
	for player in [run, run.teammate()]:
		if player != null:
			player.bonuses.cancel_propulsion()


func activate(kind: String) -> void:
	var run := current_run()
	if kind in ["spring", "super_spring"]:
		if kind == "super_spring":
			run.super_spring_charges = 3
		run.spring_ready = true
		return
	clear_active()
	run.boost = 0.0
	run.shield_active = run.super_shield_charges > 0
	run.slip = 0.0
	if kind == "snowflake":
		var end_z := Road.z_at_distance(Road.metres_at_z(run.road_z) + SNOWPLOW_METRES)
		run.snowplow = {"z": run.road_z, "end_z": end_z, "lane": run.lane_x, "start": run.time,
			"duration": SNOWPLOW_SECONDS, "objects": [], "traffic": []}
	else:
		run.active_bonus = kind
		run.bonus_remaining = BONUS_METRES[kind]


func advance(travelled_metres: float) -> void:
	var run := current_run()
	run.cinematic_protection = maxf(0.0, run.cinematic_protection - travelled_metres)
	if run.active_bonus.is_empty():
		return
	run.bonus_remaining = maxf(0.0, run.bonus_remaining - travelled_metres)
	if is_zero_approx(run.bonus_remaining):
		clear_active()


func clear_active() -> void:
	var run := current_run()
	run.active_bonus = ""
	run.bonus_remaining = 0.0


func _snowplow_contains(z: float, lane: float) -> bool:
	var run := current_run()
	# Une cible centrée exactement sur un bord reste sur la voie voisine.
	return not run.snowplow.is_empty() and z >= run.snowplow.z and z <= run.snowplow.end_z \
		and absf(lane - run.snowplow.get("lane", 0.0)) < SNOWPLOW_HALF_LANES


func snowplow_at(z: float, lane: float):
	var run := current_run()
	if _snowplow_contains(z, lane):
		return run
	var partner = run.teammate()
	return partner if partner != null and partner.bonuses._snowplow_contains(z, lane) else null


func record_snowplowed(item: Dictionary, group: String, z_delta := 0.0) -> void:
	var run := current_run()
	var record := item.duplicate()
	record.z += run.road_z + z_delta
	record.cleared_at = run.time
	run.snowplow[group].append(record)


func valid() -> bool:
	var run := current_run()
	return run.cinematic_protection >= 0.0 and run.cinematic_protection <= CINEMATIC_PROTECTION_METRES \
		and _valid_charges(run.super_shield_charges, run.shield_active) \
		and _valid_charges(run.super_spring_charges, run.spring_ready) \
		and (run.active_bonus.is_empty() or BONUS_METRES.has(run.active_bonus))


static func _valid_charges(charges: int, active: bool) -> bool:
	return charges >= 0 and charges <= 3 and (charges == 0 or active)
