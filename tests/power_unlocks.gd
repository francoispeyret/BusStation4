extends SceneTree

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Arcade := preload("res://arcade.tscn")
const START := ["spring", "shock_absorber", "balloon", "bumper", "magnet", "rocket", "jump", "hen"]
const FIRST_LAP := {
	11: ["shield", "bike"], 21: ["snowflake"], 31: ["alien", "warp", "double_jump"],
	41: ["surfer_ball"], 51: ["hypnosis"], 71: ["gwen_saw", "gwen_eagle"],
}
const SUPER := ["super_magnet", "super_bike", "super_eagle", "super_saw", "super_spring", "super_shield", "super_hen"]
const MEGA := ["mega_eagle", "mega_hen", "ultra_ram", "ultra_moth", "ultra_butterfly", "ultra_turtle",
	"ultra_cat", "ultra_rabbit", "ultra_fennec", "ultra_whale"]
const EAGLES := ["ultra_eagle", "giga_eagle"]
var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _test() -> void:
	_first_appearance()
	_difficulty()
	_airstyle()
	_profiles()
	_relay()
	await _replay()
	if not failed:
		print("Déblocage des 37 pouvoirs vérifié en course, à la reprise et au départ suivant.")
	quit(1 if failed else 0)


func _first_appearance() -> void:
	var run := Run.new()
	run.start(23)
	run.objects.clear()
	for kind: String in START:
		_check(run.spawns.roll_loot(100.0, [kind]) == kind, "Tour 1 · " + kind)
	for level: int in FIRST_LAP:
		var encounter: Run.BossEncounter = Run.BOSS_SCHEDULE[level - 1].new()
		var marker := Run.Road.z_for_lap(level)
		for kind: String in FIRST_LAP[level]:
			_check(not run._road_loot_unlocked(kind, level), "Victoire nécessaire · " + kind)
		run.powers.defeat(encounter.id)
		for kind: String in FIRST_LAP[level]:
			_check(not run._road_loot_unlocked(kind, level - 1) and run._road_loot_unlocked(kind, level),
				"Premier tour après le combat · " + kind)
			if kind != "hypnosis":
				_check(run.spawns.roll_loot(marker - 10.0, [kind]).is_empty()
					and run.spawns.roll_loot(marker + 10.0, [kind]) == kind, "Préchargement · " + kind)
	var seen := false
	for i in 500:
		_check(run.spawns.pattern_hazard(500.0, 50, "X") != "hypnosis", "Pas d’hypnose avant le tour 51")
		seen = seen or run.spawns.pattern_hazard(500.0, 51, "X") == "hypnosis"
	_check(seen, "Hypnose disponible dans les motifs de route")
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, run.powers.earned())
	for group in FIRST_LAP.values():
		_check(group.all(run._road_loot_unlocked), "Acquis du profil accessibles au tour 1 · %s" % [group])
	_check(run.powers.victories.is_empty(), "Les anciens combats ne comptent pas deux fois")
	var inherited := run.powers.inherited.duplicate()
	for seed_value in 100:
		run.start(seed_value, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, inherited)
		if run.objects.any(func(item): return item.type in inherited):
			return
	_check(false, "Les pouvoirs du profil doivent pouvoir apparaître dès la première portion de route")


func _difficulty() -> void:
	var run := Run.new()
	run.start(72)
	for id in Run.Career.BOSSES:
		if id != "gwen":
			run.powers.defeat(id)
	run.powers.defeat("michu")
	_check("super_shield" not in run.powers.earned(200), "Deux victoires sur Michu ne remplacent pas Gwen")
	run.powers.defeat("gwen")
	run = Snapshot.decode(Snapshot.encode(run))
	_check(run != null and run.powers.victories.size() == 8, "Reprise après huit victoires")
	if run == null:
		return
	for difficulty in [50, 51, 100, 101, 150, 151]:
		var earned := run.powers.earned(difficulty)
		for kind: String in SUPER + MEGA + EAGLES:
			var threshold := 50 if kind in SUPER else (100 if kind in MEGA else 150)
			_check((kind in earned) == (difficulty > threshold), "%s à %d %%" % [kind, difficulty])
			_check(not run._road_loot_unlocked(kind, 150), "Aucun gain de fin en cours de partie · " + kind)
	var data: Dictionary = bytes_to_var(Snapshot.encode(run))
	data.powers.victories[0] = "michu"
	_check(Snapshot.decode(var_to_bytes(data)) == null, "Refus des victoires en double")


func _airstyle() -> void:
	var run := Run.new()
	run.start(15)
	run.jumps.grant_airstyle(4)
	var lucky := run.airstyle_reward
	_check(lucky in Run.ULTRA_SPELLS and run.spell_queue == [lucky] and not run._road_loot_unlocked(lucky),
		"Le tirage à 5 % donne un ULTRA même sans déblocage")
	run = Snapshot.decode(Snapshot.encode(run))
	_check(run != null and run.release_spell() and run.powers.earned().is_empty(),
		"L’ULTRA reçu se lance après reprise sans entrer dans les acquis du profil")
	if run == null:
		return
	for figures in [6, 8]:
		run.jumps.grant_airstyle(figures)
		_check(run.airstyle_rarity == "R" and run.airstyle_reward == "rocket", "Repli sur le seul rare accessible")
	var seen := {}
	for i in 1200:
		run.spells.clear()
		run.impacts.clear()
		run.jumps.grant_airstyle(4)
		_check(run.airstyle_reward in START or run.airstyle_reward in Run.ULTRA_SPELLS,
			"Seuls les ULTRA échappent au filtre des pouvoirs du départ")
		seen[run.airstyle_reward] = true
	_check(seen.has_all(Run.ULTRA_SPELLS) and run.powers.inherited.is_empty(), "Les neuf ULTRA restent accessibles par chance")
	for figures in [5, 6, 8]:
		run.start(15)
		run.jumps.grant_airstyle(figures)
		_check(run.airstyle_reward in Run.ULTRA_SPELLS, "Une figure de plus conserve la chance d’ULTRA sans donner le GIGA")
	run.start(15, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, ["ultra_cat"])
	run.jumps.grant_airstyle(8)
	_check(run.airstyle_reward == "ultra_cat" and Snapshot.decode(Snapshot.encode(run)) != null,
		"Avant le GIGA, huit figures donnent un ULTRA débloqué, y compris à la reprise")
	run.start(15, false, 0.0, Run.LIGHT_NOON_SECONDS, {}, {}, ["ultra_eagle", "giga_eagle"])
	run.jumps.grant_airstyle(6)
	_check(run.airstyle_reward == "ultra_eagle", "ULTRA aigle après le dernier seuil")
	run.jumps.grant_airstyle(8)
	_check(run.airstyle_reward == "giga_eagle", "Priorité au GIGA après le dernier seuil")


func _profiles() -> void:
	var temp := DirAccess.create_temp("bs4-powers-")
	var other := DirAccess.create_temp("bs4-powers-")
	var path := temp.get_current_dir()
	var first := Store.new(path)
	var concurrent := Store.new(path)
	_check(first.complete_quest("boss_snowplow") == Run.Career.Award.POINT, "Ancienne victoire")
	first.unlock_coach(Store.TAXI_REWARD_COACH)
	_check(first.unlock_powers(["super_bike"]) and concurrent.unlock_powers(["surfer_ball"]),
		"Écriture depuis deux sessions")
	var loaded := Store.new(path)
	_check(loaded.values.talent_points == 1 and loaded.unlocked_powers.size() == 5
		and ["snowflake", "bike", "shield", "super_bike", "surfer_ball"].all(loaded.unlocked_powers.has),
		"Conserver les gains, les quêtes et les bus précédents")
	_check(Store.new(other.get_current_dir(), path).unlocked_powers.is_empty(), "Profil indépendant des réglages partagés")
	_check(not loaded.unlock_powers(["invalid"]) and not loaded.unlock_powers(["bike", "bike"]), "Validation des pouvoirs")
	var file := path.path_join("cabinet.json")
	var data: Dictionary = Store.read_json(file)
	data.unlocked_powers.append_array(["inconnu", "surf", 42, "super_bike"])
	Store.write_json(file, data)
	_check(Store.new(path).unlocked_powers == loaded.unlocked_powers, "Ignorer les entrées invalides isolément")
	FileAccess.open(file, FileAccess.WRITE).store_string("[]")
	_check(not loaded.unlock_powers(["warp"]) and "warp" in loaded.unlocked_powers, "Garder le gain en mémoire")
	Store.write_json(file, data)
	_check(loaded.unlock_powers(["warp"]) and "warp" in Store.new(path).unlocked_powers,
		"Réessayer l’écriture après une erreur temporaire")


func _relay() -> void:
	var race := Coop.new()
	race.start(42, false, ["warp"])
	race.players[1].powers.defeat("snowplow")
	race.players[1].contacts.encounter({"type": "stop_sign"})
	race.step(1.0 / 60.0, [Vector4.ZERO, Vector4.ZERO])
	race = Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(race != null and race.camera_run() == race.players[1] and race.players[0].powers == race.players[1].powers
		and race.players[0]._road_loot_unlocked("warp") and race.players[1].powers.earned() == ["snowflake"],
		"Après relais et reprise, seuls les nouveaux pouvoirs sont gagnés par les deux pilotes")
	var legacy: Dictionary = bytes_to_var(Snapshot.encode_coop(race))
	var driver: Dictionary = legacy.players[legacy.driver]
	driver.erase("powers")
	driver.lap = 71
	driver._boss_lap_biomes[9] = Run.Michu.BIOME
	driver._objects.append({"type": "super_shield", "z": 15.0})
	driver.spell_queue.append("super_bike")
	var restored := Snapshot.decode_coop(var_to_bytes(legacy))
	_check(restored != null and restored.camera_run().powers.victories.size() == 8
		and restored.camera_run().speedrun_ms == 0
		and "super_bike" in restored.camera_run().spell_queue
		and not restored.camera_run().objects.any(func(item): return item.type == "super_shield"),
		"Ancienne coop · retrouver Michu et préserver les pouvoirs déjà gagnés sur le toit")


func _replay() -> void:
	var temp := DirAccess.create_temp("bs4-power-replay-")
	var game := Arcade.instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	game.set_physics_process(false)
	var options = game.get_node("%CabinetOptions")
	_check(options.power_collections() == {"all_rare": Vector2i(1, 8), "all_epic": Vector2i(0, 11)},
		"La fusée est déjà acquise, les épiques sont verrouillés")
	game._on_primary()
	var run: Run = game.run
	run.phase = "driving"
	for definition: Script in Run.debug_bosses().values():
		run.boss = definition.new()
		run.scoring.record("boss_defeated")
	run.boss = null
	run.route._difficulty_percent = 155
	var saved := Store.new(game.storage_dir)
	_check(saved.unlocked_powers.size() == 10 and not run._road_loot_unlocked("giga_eagle"),
		"Acquis immédiats sans anticiper la fin de course")
	run.end_run()
	for i in 50:
		game._physics_process(0.1)
		if run.finished:
			break
	_check(run.finished and Store.new(game.storage_dir).unlocked_powers.size() == 29, "Les trois paliers sont enregistrés")
	var final := Store.new(game.storage_dir)
	_check(final.completed_quests.has_all(["all_rare", "all_epic"]) and final.values.talent_points == 10,
		"Les huit boss et les deux collections sont crédités au bilan")
	game._on_primary()
	_check(options.talent_points == 10, "Pas de double gain pour les collections")
	_check(run.lap == 1 and run.powers.victories.is_empty() and run.powers.inherited.size() == 29,
		"Rejouer au tour 1 avec les pouvoirs du profil, sans les victoires de la course précédente")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
