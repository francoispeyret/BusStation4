extends SceneTree
## Trois joueurs sur une même machine, y compris après un redémarrage du jeu.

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
	_check_profiles(fresh.get_current_dir())
	_check_legacy(legacy.get_current_dir())
	if not failed:
		print("Profils, reprise des anciennes sauvegardes et isolation des progressions vérifiés.")
	quit(1 if failed else 0)


func _check_profiles(root_dir: String) -> void:
	var profiles := Profiles.new(root_dir)
	for slot in 3:
		_check(profiles.get_profile(slot).is_empty() and profiles.open_store(slot) == null, "Emplacement libre")
	_check(not profiles.create(-1, "A", 0) and not profiles.create(3, "B", 0)
		and not profiles.create(0, " ", 0) and not profiles.create(0, "a".repeat(17), 0)
		and not profiles.create(0, "A", -1) and not profiles.create(0, "A", Profiles.AVATAR_COUNT)
		and not profiles.update(0, "A", 1)
		and not profiles.feedback.is_empty(), "Rejet des emplacements, noms et avatars invalides")
	_check(profiles.create(1, "  Éloïse  ", 7) and not profiles.create(1, "Autre", 5)
		and profiles.get_profile(1) == {"name": "Éloïse", "avatar": 7}, "Fiche persistante sans remplacement")
	var second := profiles.open_store(1)
	_check(second.complete_quest("giant") == Career.Award.POINT and second.buy_talent("capacity")
		and second.unlock_coach(Store.TAXI_REWARD_COACH) and second.set_value("coach", Store.TAXI_REWARD_COACH)
		and second.add_score("ELS", 500, 300) and not second.values.share_scores, "Progression locale du profil 2")
	_check(not profiles.update(1, " ", 0) and not profiles.update(1, "A", Profiles.AVATAR_COUNT)
		and profiles.get_profile(1) == {"name": "Éloïse", "avatar": 7}, "Une modification invalide préserve le profil")
	_check(profiles.update(1, "  Élo  ", 11), "Changement du nom et du portrait")
	# Le premier réglage de la machine est enregistré alors que le profil 1 n’existe pas.
	_check(second.set_value("volume", 42) and second.set_value("keyboard", {"dodge_left:0": KEY_T})
		and not profiles.has_legacy_progress(), "Les réglages seuls ne créent aucune progression à la racine")
	_check(profiles.create(0, "Paul", 4) and profiles.create(2, "Sacha", 1), "Trois emplacements disponibles")
	var first := profiles.open_store(0)
	_check(first.values.volume == 42 and first.values.keyboard.get("dodge_left:0") == KEY_T
		and first.values.coach == "alpin" and not first.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not first.values.share_scores and first.top_scores().is_empty() and first.completed_quests.is_empty()
		and first.values.talent_ranks.is_empty(), "Aucune donnée de joueur transmise au profil 1")
	_check(first.complete_quest("tickets_2") == Career.Award.POINT
		and first.set_value("coach", "lagon") and first.add_score("PAU", 950, 880), "Progression du profil 1")
	var third := profiles.open_store(2)
	_check(third.values.talent_points == 0 and third.completed_quests.is_empty()
		and third.top_scores().is_empty() and third.set_value("volume", 55), "Le troisième joueur débute à zéro")
	var restart := Profiles.new(root_dir)
	first = restart.open_store(0)
	second = restart.open_store(1)
	_check(first.values.volume == 55 and first.values.talent_points == 1 and first.values.coach == "lagon"
		and first.completed_quests == {"tickets_2": true} and not first.values.share_scores
		and first.top_scores().size() == 1 and first.top_scores()[0].name == "PAU", "Profil 1 après relance")
	_check(restart.get_profile(1) == {"name": "Élo", "avatar": 11}
		and second.values.volume == 55 and second.values.talent_ranks == {"capacity": 1}
		and second.values.talent_points == 0 and not second.values.share_scores and second.completed_quests == {"giant": true}
		and second.is_coach_reveal_pending(Store.TAXI_REWARD_COACH) and second.values.coach == Store.TAXI_REWARD_COACH
		and second.top_scores().size() == 1 and second.top_scores()[0].name == "ELS", "Profil 2 après relance")
	for slot in Profiles.COUNT:
		_check(not FileAccess.file_exists(restart.directory(slot).path_join("world-player.json")),
			"Aucun identifiant de classement mondial dans le profil %d" % (slot + 1))
	var path := restart.directory(2).path_join(Profiles.FILENAME)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{")
	file.close()
	_check(restart.get_profile(2).get("invalid", false) and restart.open_store(2) == null
		and not restart.create(2, "Autre", 0) and not restart.update(2, "Autre", 1)
		and FileAccess.get_file_as_string(path) == "{",
		"Une fiche corrompue est signalée sans effacer l’original")


func _check_legacy(root_dir: String) -> void:
	var old := Store.new(root_dir)
	var profiles := Profiles.new(root_dir)
	_check(old.set_value("volume", 52) and not profiles.has_legacy_progress(),
		"Une installation avec les réglages par défaut n’a pas encore de carrière")
	_check(old.complete_quest("tickets_2") == Career.Award.POINT and profiles.has_legacy_progress(),
		"Détection d’une carrière antérieure")
	var run := Run.new()
	run.start(21)
	_check(old.set_value("coach", "lagon") and old.add_score("NOM", 123, 80)
		and old.unlock_coach(Store.ALIEN_REWARD_COACH) and not old.unlock_coach("belvedere")
		and Runs.new(root_dir).save(run, "lagon", -1, null), "Partie sauvegardée avant les profils")
	var startup := Store.new("", root_dir)
	_check(startup.values.volume == 52 and startup.values.coach == "alpin" and not startup.values.share_scores
		and startup.completed_quests.is_empty() and startup.top_scores().is_empty()
		and not startup.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and old.is_coach_unlocked(Store.ALIEN_REWARD_COACH), "Au démarrage, seuls les réglages partagés sont actifs")
	_check(profiles.create(2, "Test", 3) and Runs.new(profiles.directory(2)).list_runs().is_empty()
		and profiles.open_store(2).top_scores().is_empty(), "Créer ailleurs préserve le premier emplacement")
	_check(profiles.create(0, "Alice", 0) and not profiles.has_legacy_progress(), "Reprise sur le premier profil")
	var player := profiles.open_store(0)
	var runs := Runs.new(profiles.directory(0)).list_runs()
	_check(player.values.coach == "lagon" and player.completed_quests.has("tickets_2") and player.values.talent_points == 1
		and player.is_coach_unlocked(Store.ALIEN_REWARD_COACH) and not player.values.share_scores
		and "alien" in player.unlocked_powers and "ultra_fennec" not in player.unlocked_powers
		and player.top_scores().size() == 1 and runs.size() == 1 and Runs.new(profiles.directory(2)).restore(runs[0].id).is_empty(),
		"Les scores, la carrière et la course d’origine appartiennent au seul profil 1")
