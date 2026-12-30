extends SceneTree
## Course jouée à 60 Hz avec le guidage du jeu et les deux choix au péage.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const RunStore := preload("res://ui/run_store.gd")
const Pilot := preload("res://tests/support/demo_pilot.gd")
const STAGES := ["hills", "village", "city", "snow", "hills", "snow", "desert", "village", "mesa"]
const BOSSES := ["nyc_taxi", "snowplow", "alien"]
const ULTRAS := ["ultra_ram", "ultra_rabbit", "ultra_fennec"]
var failed := false


func _initialize() -> void:
	_course(-1)
	var earned := _course(1)
	_course(1, earned)
	_finale_coop(false)
	_finale_coop(true)
	if not failed:
		print("Démo · trois arrivées, poursuite jusqu’au tour 128, reprise solo et coop avec ou sans relais.")
	quit(1 if failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _course(side: int, unlocked: Array[String] = []) -> Array[String]:
	var run := Run.new()
	var pilot := Pilot.new()
	pilot.fork = side
	run.start(61, true, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, unlocked)
	_check(not run.continue_endless() and not run.endless and run.finale_difficulty == 0, "Pas de raccourci vers la route infinie")
	run.guidance_enabled = true
	var stages := []
	var casts := []
	var resumed := false
	var track := func(kind: String, _points: int):
		if kind.begins_with("spell_ultra_"):
			casts.append(kind.trim_prefix("spell_"))
	run.event_happened.connect(track)
	for tick in 60 * 600:
		if run.lap > stages.size():
			stages.append(run.biome)
		if not resumed and run.toll != null and run.toll.paid:
			var bytes := Snapshot.encode(run)
			var restored := Snapshot.decode(bytes)
			_check(restored != null, "Reprise après le péage")
			if restored == null:
				return []
			run = restored
			run.event_happened.connect(track)
			resumed = true
			var data: Dictionary = bytes_to_var(bytes)
			data.erase("endless")
			data.erase("finale_difficulty")
			var previous := Snapshot.decode(var_to_bytes(data))
			_check(previous != null and not previous.endless and previous.finale_difficulty == 0, "Ancienne sauvegarde solo")
			data._difficulty_percent = 100
			data._peak_difficulty = 100
			_check(Snapshot.decode(var_to_bytes(data)) == null, "Pas de 100 % anticipé au péage")
		pilot.drive(run)
		if run.finished:
			break
	_check(resumed and run.finished and run.health > 0 and run.lap == 9, "Arrivée au neuvième tour")
	_check(stages == STAGES and Run.BIOMES.size() == 6, "Itinéraire et six paysages · %s" % [stages])
	_check(run.quests.seen_giants == PackedStringArray(["ram", "rabbit", "fennec"]), "Les trois géants")
	_check(run.powers.victories == BOSSES, "Victoires · %s" % [run.powers.victories])
	_check(run.difficulty_percent == 90 + side * 10, "Difficulté de la finale")
	var result := run.earned_powers()
	_check(ULTRAS.all(result.has) if side > 0 else not ULTRAS.any(result.has), "Gains selon le péage")
	_check(casts.is_empty() if unlocked.is_empty() else casts.slice(0, 3) == ULTRAS, "Invocations au rejeu · %s" % [casts])
	print("Arrivée à %d %% en %.1f s · %d points" % [run.difficulty_percent, run.time, run.score])
	if unlocked.is_empty():
		_endless_solo(run, pilot, side)
	return result


func _record(run: Run) -> Array:
	return [run.course_seed, run.road_z, run.time, run.distance, run.score, run.combo_hundredths,
		run.speedrun_ms, run.quests.counts.duplicate(), run.powers.victories.duplicate()]


func _endless_solo(run: Run, pilot: Pilot, side: int) -> void:
	var before := _record(run)
	var expected := run.earned_powers()
	var difficulty := 90 + side * 10
	run.step(0.1, 0.0, false)
	_check(run.finished and not run.endless and run.can_continue_endless(), "La victoire attend le choix du joueur")
	run.bonuses.apply("bumper")
	run.bonuses.apply("shield")
	_check(run.continue_endless() and not run.continue_endless(), "Une seule poursuite après la victoire")
	_check(run.bumper_health == 1.0 and run.shield_active, "Le bus garde ses protections")
	_check(_record(run) == before and run.endless and not run.finished and run.lap == 9, "La poursuite conserve le trajet et les gains")
	_check(run.health == Run.MAX_HEALTH and run.boss == null and run.defeated_boss == null, "Retour sur route après la réparation")
	_check(run.spell_queue == (["ultra_ram"] if side > 0 else ["alien"]), "Cadeau selon la difficulté finale")
	_check(expected.all(run.powers.inherited.has), "Pouvoirs utilisables dans la même course")
	var temp := DirAccess.create_temp("bs4-demo-route-")
	var store := RunStore.new(temp.get_current_dir())
	run = _round_trip(run, store)
	if run == null:
		return
	_check(_record(run) == before and run.finale_difficulty == difficulty, "Reprise immédiate au tour 9")
	_check(run.release_spell(), "Lancer le cadeau au retour de la sauvegarde")
	for tick in 60 * 90:
		pilot.drive(run)
		if run.finished or (run.lap == 10 and run.lap_progress > 0.12):
			break
	_check(not run.finished and run.lap == 10 and run.distance > before[3], "Le bus repart et passe la borne suivante")
	_check(not run.objects.is_empty(), "La route est de nouveau alimentée")
	if side == 1:
		_drive_to_gate(Snapshot.decode(Snapshot.encode(run)), pilot)
	var biomes := {}
	var giants := []
	var history := run.route._lap_biomes.size()
	# Franchir les bornes et les péages suivants sans conduire 120 km à vitesse réelle.
	for level in range(10, 129):
		var marker := level + run.route._held_lap_markers.size()
		if level > 10:
			run.road_z = run._road_z_at_course(Run.Road.z_for_lap(marker) + 1.0)
			run.route.update_lap()
		_check(run.lap == level and run.boss == null and run.biome in Run.BIOMES, "Parcours infini · tour %d" % level)
		biomes[run.biome] = true
		var giant := run.giant_for_lap(marker)
		if not giant.is_empty():
			giants.append(giant.id)
		if level % Run.Toll.LAP_INTERVAL == 0:
			if level == 16:
				run = _round_trip(run, store)
				if run == null:
					return
			var lane := 1 if level <= 32 or level >= 120 else -1
			run.lane_x = lane
			run.road_z = run.toll.z + 1.0
			run.route.guide_through_toll(0.0)
			run.route.update_toll_passage()
			difficulty = clampi(difficulty + lane * 10, 10, 100)
			_check(run.toll.paid and run.difficulty_percent == difficulty and (level < 24 or run.peak_difficulty == 100),
				"Péage du tour %d" % level)
			_check(run.route.valid_difficulty(), "Niveau sauvegardable après le péage %d" % level)
			if level in [24, 112]:
				run = _round_trip(run, store)
				if run == null:
					return
		_check(run.difficulty_at(run.road_z + 1500) == difficulty, "Difficulté du prochain tronçon")
		_check(run.earned_powers() == expected and run.finale_difficulty == 90 + 10 * side, "Récompenses de la finale figées")
	_check(biomes.has_all(Run.BIOMES) and run.route._lap_biomes.size() == history, "Six paysages sans allonger l’historique")
	_check(giants.size() == 40 and giants.slice(0, 6) == ["ram", "rabbit", "fennec", "ram", "rabbit", "fennec"], "Retour des géants")
	var invalid: Dictionary = bytes_to_var(Snapshot.encode(run))
	invalid.endless = false
	invalid.finale_difficulty = 0
	_check(Snapshot.decode(var_to_bytes(invalid)) == null, "Aucun tour supplémentaire sans la finale")
	run.end_run()
	run.step(5.0, 0.0, false)
	_check(run.finished and not run.continue_endless() and run.earned_powers() == expected, "La fin de la route infinie est définitive")
	run.start(5)
	_check(not run.endless and run.finale_difficulty == 0 and run.lap == 1, "Nouveau départ indépendant")


func _drive_to_gate(run: Run, pilot: Pilot) -> void:
	if run == null:
		_check(false, "Reprise de la conduite au tour 10")
		return
	pilot.fork = -1
	for tick in 60 * 400:
		pilot.drive(run)
		if run.finished or (run.lap == 16 and run.toll != null and run.toll.paid):
			break
	_check(not run.finished and run.lap == 16 and run.difficulty_percent == 90
		and run.finale_difficulty == 100 and ULTRAS.all(run.earned_powers().has),
		"Péage franchi à gauche en conduite normale · tour %d · %d %%" % [run.lap, run.difficulty_percent])


func _round_trip(run: Run, store: RunStore) -> Run:
	_check(store.save(run, "alpin", -1, null), "Enregistrement de la course prolongée")
	var rows := store.list_runs()
	if rows.is_empty():
		_check(false, "Sauvegarde introuvable")
		return null
	var saved: Run = store.restore(rows[0].id).get("run")
	_check(rows[0].endless and saved != null and saved.endless and saved.lap == run.lap
		and saved.difficulty_percent == run.difficulty_percent and saved.earned_powers() == run.earned_powers(),
		"Reprise de la route infinie au tour %d" % run.lap)
	return saved


func _finale_coop(solo_driver: bool) -> void:
	var race := Coop.new()
	race.start(42)
	var previous: Dictionary = bytes_to_var(Snapshot.encode_coop(race))
	for state in previous.players:
		state.erase("endless")
		state.erase("finale_difficulty")
	_check(Snapshot.decode_coop(var_to_bytes(previous)) != null, "Ancienne sauvegarde coop")
	if solo_driver:
		race.players[0].health = 0
		race.players[0].end_run()
		race.step(0.1, [Vector4.ZERO, Vector4.ZERO])
	var driver := race.camera_run()
	driver.lap = Run.ALIEN_BOSS_LAP
	driver.road_z = Run.Road.z_for_lap(driver.lap) + 50.0
	driver.biome = driver.biome_for_lap(driver.lap)
	driver.route._difficulty_percent = 100
	driver.powers.defeat("nyc_taxi")
	driver.powers.defeat("snowplow")
	driver.encounters.begin(Run.BOSS_SCHEDULE[Run.ALIEN_BOSS_LAP])
	for tick in 300:
		race.step(0.1, [Vector4.ZERO, Vector4.ZERO])
		if driver.phase == "boss_dialogue":
			race.continue_boss_dialogue()
			for i in 4:
				driver.boss._take_hit(driver, 0.0)
		if race.is_finished():
			break
	_check(race.is_finished(), "Les deux bus terminent leur course après l’Alien")
	for player in race.players:
		_check(player.powers.victories == BOSSES and player.defeated_boss != null, "Victoire commune")
	var before := _record(driver)
	_check(race.can_continue_endless() and race.continue_endless() and not race.continue_endless(), "Accord pour les deux bus")
	_check(_record(driver) == before and driver.player_index == int(solo_driver), "Conserver le pilote et ses gains")
	for player in race.players:
		_check(player.endless and not player.finished and player.health == Run.MAX_HEALTH and player.lap == 9
			and player.finale_difficulty == 100 and player.spell_queue == ["ultra_ram"], "Les deux bus sont opérationnels")
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise commune après la finale")
	if copy == null:
		return
	for tick in 90:
		var casts := 3 if tick == 30 else 0
		race.step(1.0 / 60.0, [Vector4.ZERO, Vector4.ZERO], casts)
		copy.step(1.0 / 60.0, [Vector4.ZERO, Vector4.ZERO], casts)
	_check(Snapshot.encode_coop(race) == Snapshot.encode_coop(copy), "Simulation déterministe après reprise coop")
