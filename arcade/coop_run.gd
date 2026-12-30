extends RefCounted
## Le déplacement longitudinal et la route sont communs. Chaque Run garde son propre bus.

const Run := preload("res://arcade/run.gd")
const BOSS_PHASES := ["boss_intro", "boss_dialogue", "boss_outro"]
const STOP_PHASES := ["pulling_in", "boarding", "pulling_out"]
const RESPAWN_DISTANCE := 56.0
const RESPAWN_SECONDS := 3.2
const RESPAWN_DOCK_SECONDS := 0.35

var players: Array[Run] = [Run.new(true, true, true), Run.new(true, true, true)]
var _driver_index := 0


func start(seed: int, cinematic := false, unlocked_powers: Array[String] = [], ranks: Variant = null) -> void:
	var player_count := players.size()
	for index in player_count:
		var player := players[index]
		player._world_driver = null
		player._teammate = null
		player.player_index = index
		player.player_count = player_count
		player.start(seed, cinematic, -1.0 if index == 0 else 1.0, Run.LIGHT_NOON_SECONDS, ranks, {}, unlocked_powers)
	link_players(0)


func link_players(driver_index: int) -> void:
	_driver_index = driver_index
	var driver := camera_run()
	var partner := players[1 - driver_index]
	driver._teammate = weakref(partner)
	partner._teammate = weakref(driver)
	partner._world_driver = weakref(driver)
	partner.passengers = driver.passengers
	partner.powers = driver.powers


func step(dt: float, inputs: Array[Vector4], spell_presses := 0, dodges := Vector2i.ZERO) -> void:
	var driver := camera_run()
	var partner := players[1 - _driver_index]
	if partner.health > 0.0 and not partner.finished and (
		driver.health <= 0.0 or driver.finished
		or (driver.phase == "driving" and not driver.alien_transport_active()
			and partner._stop_sign_remaining > 0.0 and driver._stop_sign_remaining <= 0.0)
	):
		partner._take_shared_road(driver)
		_driver_index = 1 - _driver_index
		driver = camera_run()
		partner = players[1 - _driver_index]
	var previous_phase := driver.phase
	var previous_distance := driver.distance
	var previous_time := driver.time
	if driver.boss != null and not driver.boss.active and driver.phase == "driving":
		driver.encounters.begin_outro()
	var previous_boss := driver.boss
	for player in players:
		if (spell_presses & (1 << player.player_index)) != 0:
			player.request_power(inputs[player.player_index].y > 0.0)
		player.request_dodge(dodges[player.player_index])
	var raw_driver := inputs[_driver_index]
	var raw_partner := inputs[1 - _driver_index]
	var command := _shared_command(driver, raw_driver)
	var other := _shared_command(partner, raw_partner)
	driver.driving.set_partner_input(other.x, other.z)
	driver.step(dt, command.x, command.y > 0.0 or other.y > 0.0, command.z,
		command.w > 0.0 or other.w > 0.0)
	_follow_shared_motion(driver, partner, maxf(0.0, driver.time - previous_time - driver.driving.partner_motion_time()),
		previous_phase, previous_distance, dt)
	if previous_boss != driver.boss or driver.phase in BOSS_PHASES or partner.phase in BOSS_PHASES:
		_share_boss_phase(driver, partner, previous_boss)


func camera_run() -> Run:
	return players[_driver_index]


func _shared_command(player: Run, command: Vector4) -> Vector4:
	var stop := player._read_driver_input(command.x, command.z, command.y > 0.0, command.w > 0.0)
	if player.finished or player.health <= 0.0:
		return Vector4.ZERO
	command.w = float(stop)
	if player.hypnosis_distance_remaining > 0.0:
		return Vector4(command.x, 1.0 if command.z > 0.0 else 0.0,
			1.0 if command.y > 0.0 else -command.z, command.w)
	return command


func _follow_shared_motion(driver: Run, partner: Run, remainder: float,
	previous_phase: String, previous_distance: float, dt: float) -> void:
	if (driver.phase == "boarding" and driver.health > 0.0
			and partner.health <= 0.0 and partner.phase != "respawning"):
		driver.stops.allow_respawn(RESPAWN_SECONDS + RESPAWN_DOCK_SECONDS)
		partner.stops.begin_respawn(driver, RESPAWN_DISTANCE, RESPAWN_SECONDS)
	if partner.phase == "respawning":
		partner.stops.advance_respawn(driver, remainder)
		return
	if partner.phase in ["stopping", "crashing"] or partner.finished:
		partner.step(dt, 0.0, false)
	elif remainder > 0.00001:
		partner._advance_clock(remainder)
		if not partner.alien_transport_active():
			partner.jumps.advance(remainder)
		partner.intro_progress = driver.intro_progress
		partner.world_heading = atan(Run.road_slope(driver.road_z))
		partner.heading = 0.0
		if driver.phase in STOP_PHASES or previous_phase in STOP_PHASES:
			partner.stops.follow_driver(driver, remainder)
		elif driver.phase != "starting" and driver.driving.partner_motion_time() == 0.0:
			var metres := maxf(0.0, driver.distance - previous_distance)
			partner.distance += metres
			partner.bonuses.advance(metres)
			partner.scoring.update_score()
	if partner.phase == "starting" and driver.phase == "driving":
		partner.intro_progress = 1.0
		partner.phase = "driving"
	if driver.phase == "driving" and partner.phase == "driving" and remainder > 0.00001:
		# Le partenaire suit les mêmes mètres de conduite après le départ, le quai ou le vol en OVNI.
		partner.cinematic_protection = driver.cinematic_protection
	partner.road_z = partner._road_z_at_course(driver.course_z())
	partner.speed = driver.speed
	partner.target_speed = driver.target_speed
	if partner.health > 0.0:
		partner.gear = driver.gear
		partner.rpm = driver.rpm
	partner.motion.update_wheel_contact()
	if not partner.finished and partner.health > 0.0 and remainder > 0.00001:
		partner.route.update_lap()


func _share_boss_phase(driver: Run, partner: Run, previous_boss: Run.BossEncounter = null) -> void:
	if partner.finished or partner.health <= 0.0:
		return
	match driver.phase:
		"boss_intro", "boss_dialogue":
			if partner.phase not in BOSS_PHASES:
				partner.encounters.clear_pending()
				partner.snowplow.clear()
				partner.impacts.clear()
				partner.biome = driver.boss.biome
				partner.sequence += 1
				partner.encounters.enter_intro()
				partner.scoring.record("boss_started")
			if driver.phase == "boss_dialogue":
				partner.phase = "boss_dialogue"
		"boss_outro":
			if partner.phase != "boss_outro":
				partner.encounters.enter_outro()
				if driver.boss.id != "nyc_taxi":
					partner.sequence += 1
		_:
			if previous_boss != null and driver.boss == null and partner.phase == "boss_outro":
				partner.encounters.finish_outro(previous_boss)


func continue_boss_dialogue() -> void:
	for player in players:
		player.continue_boss_dialogue()


func release_controls() -> void:
	for player in players:
		player.release_controls()


func end_run() -> void:
	var partner := players[1 - _driver_index]
	if partner.alien_transport_active():
		partner.jumps.reset()
	for player in players:
		player.end_run()


func is_finished() -> bool:
	return players[0].finished and players[1].finished


func can_continue_endless() -> bool:
	return is_finished() and camera_run().can_continue_endless()


func continue_endless() -> bool:
	return is_finished() and camera_run().continue_endless()
