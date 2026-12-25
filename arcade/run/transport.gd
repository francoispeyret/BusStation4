extends "res://arcade/run/controller.gd"
## Déplacements spéciaux des deux bus, par téléportation ou par soucoupe.

var _defer_warps := false
var _pending_warps := 0


func advance_departure(dt: float) -> void:
	var run := current_run()
	run._alien_transport.advance(run, dt)
	if run._alien_transport.finished:
		run._alien_transport = null
		run.encounters.start_pending()


func request_warp() -> void:
	if _defer_warps:
		_pending_warps += 1
	else:
		warp()


func defer_warps() -> bool:
	var deferred := _defer_warps
	_defer_warps = true
	return deferred


func can_join() -> bool:
	var run := current_run()
	return run.phase == "driving" and not run.finished and run.health > 0.0


func advance_ride(dt: float) -> void:
	var run := current_run()
	var previous_z := run.road_z
	run._alien_transport.advance(run, dt)
	run.gear = mini(6, 1 + floori(run.speed / 21.0))
	run.rpm = roundi(850.0 + run.speed * 28.0) if run._alien_transport.pose.phase == "approach" else 850
	var partner = run.teammate()
	if partner != null and partner.transport.can_join():
		partner.road_z = partner._road_z_at_course(run.course_z())
		if run._alien_transport.pose.phase != "approach":
			partner.jump_height = run.jump_height
		var travel := Road.metres_at_z(run.road_z) - Road.metres_at_z(previous_z)
		EpicSpell.rebase(run.epic, travel)
		EpicSpell.rebase(partner.epic, travel)
	if not run.alien_transport_active():
		run.contacts.clear_landing_zone()
		if partner != null and partner.transport.can_join():
			partner.contacts.clear_landing_zone()
	run.motion.update_wheel_contact()
	run._update_course(run.road_z - previous_z)


func finish_warps() -> void:
	# Les deux bus et le trafic doivent avoir fini le même sous-pas avant de
	# déplacer le repère commun. Un aimant activé avant ce pas agit immédiatement.
	_defer_warps = false
	while _pending_warps > 0:
		_pending_warps -= 1
		warp()


func warp() -> void:
	var run := current_run()
	var reference := Road.z_at_distance(Road.metres_at_z(run.course_z()) + WARP_METRES)
	var previous_z := run.road_z
	var players := run.contact_drivers()
	for player in players:
		player.bonuses.record_impact("spell_warp", 0.70)
		player.motion.end_dodge()
		player.road_z = player._road_z_at_course(reference)
		EpicSpell.rebase(player.epic, WARP_METRES)
		if player.attack_spell != null and player.attack_spell.kind == AttackSpell.ULTRA_EAGLE:
			player.attack_spell.warp_flock(WARP_METRES)
		player.steer = 0.0
		player.heading = 0.0
		player.world_heading = atan(road_slope(player.road_z))
		player.motion._lane_motion = 0.0
	# Le saut de position ne rapporte ni mètres conduits ni esquives.
	run._shift_road_items(previous_z - run.road_z)
	run.contacts.prune(false)
	for player in players:
		player.contacts.clear_landing_zone()
		player.route.update_lap()
		player.route.guide_through_toll(0.0)
		player.motion.update_wheel_contact()
	if run._toll != null:
		run.route.update_toll_passage()


func can_start_ride() -> bool:
	var run := current_run()
	if run.world_driver()._alien_transport != null or run.boss != null or run._stop_sign_remaining > 0.0:
		return false
	var gate := run.toll_z_at(run.course_z())
	if gate != INF and run.course_z() <= gate + Toll.FORK_TO:
		return false
	var partner = run.teammate()
	return partner == null or partner.balloon_elapsed < 0.0


func begin_ride() -> void:
	var run := current_run()
	var driver = run.world_driver()
	var partner = driver.teammate()
	var shared: bool = partner != null and partner.transport.can_join()
	driver._alien_transport = AlienRide.new()
	driver._alien_transport.begin(driver, shared)
	run.bonuses.clear_active()
	run.bonuses.cancel_shared_propulsion()
	for player in [driver, partner] if shared else [driver]:
		player.slip = 0.0
		player.steer = 0.0
		player.jumps.reset()
		player.release_controls()
