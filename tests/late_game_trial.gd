extends SceneTree

const Run := preload("res://arcade/run.gd")
const Trial := preload("res://arcade/late_game_trial.gd")
const FRAME := 1.0 / 60.0
var _failed := false


func _initialize() -> void:
	_test_contacts()
	for cruise: float in [40.0, 60.0, 70.0, 90.0]:
		_drive_trial(false, cruise)
		_drive_trial(true, cruise)
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _test_contacts() -> void:
	var run := Run.new()
	for impact: Array in [["car", 4.0, 0.0, 3.0], ["car", -4.0, 0.0, 2.5],
			["car", 0.0, 0.4, 2.5], ["bus", 4.0, 0.0, 2.0]]:
		run.start(23)
		run._encounter({"type": "ram"})
		var vehicle: Dictionary = run._traffic.add_vehicle(impact[0], -1, impact[2], impact[1])
		for tick in 2:
			run._traffic.advance(run, FRAME, 0.0, true, false)
		var destroyed: bool = impact[3] == 3.0
		_check(vehicle.has("impact") and run.health == impact[3],
			"Dégâts erronés au contact %s à %s m" % [impact[0], impact[1]])
		_check(run.ram_remaining == (0.0 if destroyed else Run.RAM_METRES), "Charge consommée au mauvais contact")
		_check(run.score == (10 if destroyed else 0) and run.combo_hundredths == 100,
			"Une destruction doit rapporter 10 points une seule fois sans augmenter le combo")

	run.start(23)
	run._encounter({"type": "ram"})
	run.ram_remaining = 0.1
	run.step(FRAME, 0.0, false)
	_check(run.ram_remaining == 0.0, "La charge doit expirer à la distance prévue")


func _drive_trial(use_ram: bool, cruise: float) -> void:
	var run := Run.new()
	var events: Array[String] = []
	run.event_happened.connect(func(kind: String, _points: int) -> void: events.append(kind))
	run.start_late_game_trial()
	_check(run.late_game_trial_active() and run.lap == Trial.LAP and run.biome == Trial.BIOME
		and run.boss == null and run.phase == "driving" and run.traffic.size() == 4,
		"Le test doit commencer directement au convoi, après le Chasse-neige")
	run.speed = cruise
	run.target_speed = cruise
	var origin := run.road_z
	var max_traffic := 0
	for tick in 4800:
		var z := run.road_z - origin
		var lane := 0.0
		if use_ram and ("ram_destroyed" not in events or z <= 118.0) and z < 165.0:
			lane = 1.0
		elif not use_ram and z > 26.0 and z < 125.0:
			lane = -1.0
		elif z > 390.0 and z < 447.0:
			lane = 1.0
		elif z > 505.0 and z < 562.0:
			lane = -1.0
		var look_ahead := run.speed / 3.6 * (FRAME + 0.145)
		var road_heading := atan(Run.road_slope(run.road_z + look_ahead))
		var correction := clampf((lane - run.lane_x) * 0.22, -0.32, 0.32)
		var steer := clampf(8.0 * (road_heading + correction - run.world_heading), -1.0, 1.0)
		run.step(FRAME, steer, false)
		max_traffic = maxi(max_traffic, run.traffic.size())
		if run.finished:
			break

	var description := "%.0f km/h, %s" % [cruise, "avec Bélier" if use_ram else "en esquivant"]
	_check(run.finished and run.late_game_trial_completed() and events.count("trial_finished") == 1,
		"Le parcours doit terminer une seule fois à %s" % description)
	_check(run.health == Run.MAX_HEALTH, "Le parcours doit avoir une trajectoire sans dégâts à %s (%s)" % [description, events])
	_check(events.count("ram") == int(use_ram) and events.count("ram_destroyed") == int(use_ram),
		"Prise et destruction du Bélier à %s (%s)" % [description, events])
	_check(max_traffic >= 5, "La pointe au chantier doit atteindre au moins cinq véhicules")
	run.start(23)
	_check(not run.late_game_trial_active() and not run.late_game_trial_completed() and run.lap == 1,
		"Une partie arcade standard doit retrouver son état initial")
