extends SceneTree
## Course jouée à 60 Hz avec le guidage du jeu et les deux choix au péage.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Pilot := preload("res://tests/support/demo_pilot.gd")
const STAGES := ["hills", "village", "city", "snow", "hills", "snow", "desert", "village", "mesa"]
const BOSSES := ["nyc_taxi", "snowplow", "alien"]
const ULTRAS := ["ultra_ram", "ultra_rabbit", "ultra_fennec"]
var failed := false


func _initialize() -> void:
	_course(-1)
	var earned := _course(1)
	_course(1, earned)
	_finale_coop()
	if not failed:
		print("Démo · trois arrivées, deux choix au péage, reprises, trois invocations et finale coop.")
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
	var result := run.powers.earned(run.difficulty_percent)
	_check(ULTRAS.all(result.has) if side > 0 else not ULTRAS.any(result.has), "Gains selon le péage")
	_check(casts.is_empty() if unlocked.is_empty() else casts.slice(0, 3) == ULTRAS, "Invocations au rejeu · %s" % [casts])
	print("Arrivée à %d %% en %.1f s · %d points" % [run.difficulty_percent, run.time, run.score])
	return result


func _finale_coop() -> void:
	var race := Coop.new()
	race.start(42)
	var driver := race.camera_run()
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
