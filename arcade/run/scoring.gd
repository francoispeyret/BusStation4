extends "res://arcade/run/controller.gd"
## Combo, points, quêtes et chronomètre des victoires.

var _boss_wins := PackedStringArray()
var _speedrun_start := 0.0
var _speedrun_ms := 0
var _bonus := 0
var _shoulder_metres := 0.0


func reset(cinematic: bool) -> void:
	var run := current_run()
	run.score = 0
	_bonus = 0
	reset_combo()
	_boss_wins.clear()
	# Le chrono part à la prise de contrôle, avec ou sans cinématique de départ.
	_speedrun_start = INTRO_SECONDS if cinematic else 0.0
	_speedrun_ms = 0


func reset_combo() -> void:
	var run := current_run()
	run.combo_hundredths = BASE_COMBO_HUNDREDTHS
	_shoulder_metres = 0.0


func inherit_records(previous: Run) -> void:
	var run := current_run()
	_boss_wins = previous.scoring._boss_wins.duplicate()
	_speedrun_ms = previous.scoring._speedrun_ms
	# Les horloges peuvent diverger pendant un arrêt ou un retour.
	_speedrun_start = previous.scoring._speedrun_start + (run.time - previous.time)


func apply_shoulder_penalty(travelled_metres: float) -> void:
	var run := current_run()
	if run.shoulder_contact <= 0.0:
		return
	_shoulder_metres += travelled_metres
	if _shoulder_metres >= SHOULDER_COMBO_METRES:
		var penalties := floori(_shoulder_metres / SHOULDER_COMBO_METRES)
		_shoulder_metres -= penalties * SHOULDER_COMBO_METRES
		reduce_combo(penalties * SHOULDER_COMBO_PENALTY)


func reward(kind: String, base_points: int, combo_gain := 0, count := 1) -> int:
	var run := current_run()
	run.combo_hundredths += combo_gain
	@warning_ignore("integer_division")
	var points := (base_points * run.combo_hundredths + 50) / 100
	record(kind, points * count)
	return points * count


func reduce_combo(penalty: int) -> void:
	var run := current_run()
	run.combo_hundredths = maxi(BASE_COMBO_HUNDREDTHS, run.combo_hundredths - penalty)


func update_score() -> void:
	var run := current_run()
	run.score = floori(run.distance) + _bonus
	if run.career:
		run.quests.record_score(run.score)
		run.quests.record_distance(floori(run.distance))


func record(kind: String, points := 0) -> void:
	var run := current_run()
	if kind == "boss_defeated" and run.boss != null:
		run.powers.defeat(run.boss.id)
		# Seul le pilote de la route chronomètre les victoires observées.
		# Les pouvoirs peuvent aussi provenir d’une ancienne sauvegarde.
		if run._world_driver == null and run.debug_boss_lap == 0 and run.boss.id in Career.BOSSES and run.boss.id not in _boss_wins:
			_boss_wins.append(run.boss.id)
			if _boss_wins.size() == Career.BOSSES.size():
				_speedrun_ms = maxi(1, roundi((run.time - _speedrun_start) * 1000.0))
	if run.career:
		match kind:
			"airstyle":
				# La rareté finale tient compte des pouvoirs encore verrouillés.
				run.quests.collect("airstyle", 1)
				if run.airstyle_rarity == "EPIC":
					run.quests.collect("epic", 1)
			"speeding":
				if run.quests.targets.speeding > 0:
					run.quests.collect("speeding", 1)
			"ticket":
				run.quests.collect("tickets", 1)
			"stop_departed":
				run.quests.collect("passengers", run.passengers.entering.size())
			"boss_defeated":
				if run.boss != null:
					run.quests.reach("boss_" + run.boss.id)
		if points < 0:
			# Les mètres parcourus juste avant une infraction peuvent franchir un palier.
			run.quests.record_score(floori(run.distance) + _bonus)
	points = maxi(points, -floori(run.distance) - _bonus)
	_bonus += points
	update_score()
	run.event_happened.emit(kind, points)


func valid_records() -> bool:
	if not is_finite(_speedrun_start) or _speedrun_ms < 0 or _boss_wins.size() > Career.BOSSES.size():
		return false
	if (_speedrun_ms > 0) != (_boss_wins.size() == Career.BOSSES.size()):
		return false
	for id in _boss_wins:
		if id not in Career.BOSSES or _boss_wins.count(id) != 1:
			return false
	return true
