extends "res://arcade/run/controller.gd"
## Mouvements automatiques au départ, en fin de course et pendant les cinématiques.


func launch(dt: float) -> void:
	var run := current_run()
	run._advance_clock(dt)
	run._phase_time += dt
	run.intro_progress = minf(1.0, run._phase_time / INTRO_SECONDS)
	var previous_speed := run.speed
	run.speed = run.target_speed * smoothstep(LAUNCH_WAIT, INTRO_SECONDS, run._phase_time)
	run.gear = 1 + floori(run.speed / 21.0)
	run.rpm = roundi(850 + run.speed * 28)
	run.motion.roll_along_road((previous_speed + run.speed) * 0.5 * dt / 3.6, dt)
	if run.intro_progress == 1.0:
		resume_driving()


func resume_driving() -> void:
	var run := current_run()
	run.phase = "driving"
	if not run.finished and not run.scenic:
		run.cinematic_protection = CINEMATIC_PROTECTION_METRES


static func _brake(run: Run, dt: float) -> void:
	run._advance_clock(dt)
	run._phase_time += dt
	run.jumps.advance(dt)
	run.intro_progress = minf(1.0, run.intro_progress + dt / INTRO_SECONDS)
	var previous := run.stop_progress
	run.stop_progress = minf(1.0, run._phase_time / BRAKE_SECONDS)
	if previous < 1.0:
		var rest := 1.0 - run.stop_progress
		run.speed = run._stop_speed * rest * rest
		run.rpm = roundi(run._stop_rpm * rest)
		run.gear = mini(6, 1 + floori(run.speed / 21.0))
		var path := run._stop_speed * BRAKE_SECONDS / 10.8 * (pow(1.0 - previous, 3) - pow(rest, 3))
		run.motion.roll_along_road(path, dt)


## Utilise uniquement le temps restant après le dernier sous-pas de conduite.
func advance(remaining: float) -> void:
	var run := current_run()
	if run.phase == "stopping":
		var previous_z := run.road_z
		var dt_stop := minf(remaining, OUTRO_SECONDS - run._phase_time)
		_brake(run, dt_stop)
		run.finished = run._phase_time >= OUTRO_SECONDS
		if run._world_driver == null:
			run._traffic.advance(run, dt_stop, run.road_z - previous_z, false)
	elif run.phase == "boss_intro":
		run.encounters.advance_intro(minf(remaining, 0.2))
	elif run.phase == "boss_outro":
		_brake(run, minf(remaining, run.boss.outro_seconds - run._phase_time))
		run.route.update_lap()
		if run._world_driver == null:
			run.boss.advance_outro(run, run._phase_time)
		if run._phase_time >= run.boss.outro_seconds:
			run.encounters.finish_outro()
	elif run.phase == "crashing":
		var dt_crash := minf(remaining, CRASH_SECONDS - run._phase_time)
		run._advance_clock(dt_crash)
		if run._world_driver == null:
			run._traffic.advance(run, dt_crash, 0.0, false)
		run._phase_time += dt_crash
		run.crash_progress = minf(1.0, run._phase_time / CRASH_SECONDS)
		run.jumps.advance_spin(dt_crash)
		run.finished = run.crash_progress >= 1.0


## Conduite automatique de la visite des paysages, avec arrêts aux quais.
func cruise(remaining: float) -> void:
	var run := current_run()
	while remaining > 0.00001:
		var interval := minf(remaining, 1.0 / 40.0)
		var previous_z := run.road_z
		if run.can_request_stop() and Road.stop_z(run.road_lap()) - run.road_z <= SCENIC_STOP_APPROACH:
			run.stops.begin_pull_in()
		if run.phase == "driving":
			run._advance_clock(interval)
			run.motion.update_speed(interval, false, false, false)
			run.motion.update_drive_engine()
			var path := run.speed * interval / 3.6
			run.motion.drive(path, 0.0, interval, INF, true)
			run.distance += path
			run.motion.update_wheel_contact(true)
			run.route.update_lap()
		else:
			interval = minf(interval, run.stops.remaining_time())
			run.stops.advance(interval)
		run._traffic.advance_scenic(run, interval, run.road_z - previous_z)
		remaining -= interval
