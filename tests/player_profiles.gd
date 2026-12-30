extends SceneTree
## Compatibilité avec les données de démo antérieures au retrait du sélecteur.

const Profiles := preload("res://ui/player_profiles.gd")
const Store := preload("res://ui/cabinet_store.gd")
const Runs := preload("res://ui/run_store.gd")
const Run := preload("res://arcade/run.gd")
const Career := preload("res://arcade/career.gd")
var failed := false


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _initialize() -> void:
	var fresh := DirAccess.create_temp("bs4-players-")
	var legacy := DirAccess.create_temp("bs4-legacy-")
	if not fresh or not legacy:
		quit(1)
		return
	_check_fresh(fresh.get_current_dir())
	_check_legacy(legacy.get_current_dir())
	if not failed:
		print("Sauvegardes sans profil et reprise des anciennes données locales vérifiées.")
	quit(1 if failed else 0)


func _check_fresh(directory: String) -> void:
	var store := Store.new(directory)
	_check(store.values.coach == "alpin" and store.completed_quests.is_empty() and not store.values.share_scores
		and store.top_scores().is_empty(), "Données vierges au premier départ")
	_check(store.set_value("volume", 42) and store.set_value("keyboard", {"dodge_left:0": KEY_T})
		and store.complete_quest("tickets_2") == Career.Award.POINT and store.buy_talent("capacity")
		and store.set_value("coach", "lagon") and store.add_score("PAU", 950, 880), "Enregistrement local sans fiche")
	var restart := Store.new(directory)
	_check(restart.values.volume == 42 and restart.values.keyboard.get("dodge_left:0") == KEY_T
		and restart.values.coach == "lagon" and restart.completed_quests == {"tickets_2": true}
		and restart.values.talent_ranks == {"capacity": 1} and restart.values.talent_points == 0
		and restart.top_scores().size() == 1 and restart.top_scores()[0].name == "PAU", "Données relues au démarrage")
	for file in ["player.json", "world-player.json"]:
		_check(not FileAccess.file_exists(directory.path_join(file)), "Aucun identifiant créé · " + file)
	for folder in ["profile-2", "profile-3"]:
		_check(not DirAccess.dir_exists_absolute(directory.path_join(folder)), "Aucun autre dossier créé · " + folder)


func _check_legacy(directory: String) -> void:
	var profiles := Profiles.new(directory)
	_check(profiles.create(0, "Alice", 4) and profiles.create(1, "Éloïse", 7), "Deux anciennes fiches de démo")
	var first := profiles.open_store(0)
	var second := profiles.open_store(1)
	var run := Run.new()
	run.start(21)
	_check(first.set_value("volume", 52) and first.complete_quest("tickets_2") == Career.Award.POINT
		and first.set_value("coach", "lagon") and first.add_score("NOM", 123, 80)
		and first.unlock_coach(Store.ALIEN_REWARD_COACH) and not first.unlock_coach("belvedere")
		and Runs.new(profiles.directory(0)).save(run, "lagon", -1, null), "Données du premier emplacement")
	_check(second.complete_quest("giant") == Career.Award.POINT and second.unlock_coach(Store.TAXI_REWARD_COACH)
		and second.set_value("coach", Store.TAXI_REWARD_COACH) and second.add_score("ELS", 500, 300),
		"Données distinctes du deuxième emplacement")
	var other_path := profiles.directory(1).path_join("cabinet.json")
	var original := FileAccess.get_file_as_string(other_path)
	var identity := directory.path_join(Profiles.FILENAME)
	var file := FileAccess.open(identity, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	var player := Store.new(directory)
	_check(player.values.volume == 52 and player.values.coach == "lagon" and player.completed_quests == {"tickets_2": true}
		and player.values.talent_points == 1 and player.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and not player.is_coach_unlocked(Store.TAXI_REWARD_COACH) and not player.values.share_scores
		and "alien" in player.unlocked_powers and "ultra_fennec" not in player.unlocked_powers,
		"La démo retrouve la première carrière même si la fiche est illisible")
	var scores := profiles.local_scores(player, "score", false)
	_check(scores.size() == 2 and scores[0].name == "ELS" and scores[1].name == "NOM"
		and scores[1].personal_best, "Le classement conserve les signatures de la machine")
	var saves := Runs.new(directory).list_runs()
	_check(saves.size() == 1 and Runs.new(directory).restore(saves[0].id).get("coach") == "lagon"
		and Runs.new(profiles.directory(1)).restore(saves[0].id).is_empty(), "La partie reste à son emplacement d’origine")
	_check(player.set_value("volume", 67) and player.buy_talent("capacity")
		and FileAccess.get_file_as_string(identity) == "{" and FileAccess.get_file_as_string(other_path) == original,
		"Les nouvelles sauvegardes préservent les anciennes fiches et les autres carrières")
