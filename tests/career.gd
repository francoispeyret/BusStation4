extends SceneTree
## Parcours réel accueil → solo → pause → bilan → recharge, sur un profil jetable.

const Arcade := preload("res://arcade.tscn")
const Run := preload("res://arcade/run.gd")
const Career := preload("res://arcade/career.gd")
const Store := preload("res://ui/cabinet_store.gd")
const RunStore := preload("res://ui/run_store.gd")
const FRAME := 1.0 / 60.0
var failed := false
var temp := DirAccess.create_temp("bs4-career-")
var game
var card: Control
var notice: Control


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _capture(label: String) -> void:
	for i in 4:
		await process_frame
	if card.is_visible_in_tree():
		var rect := card.get_global_rect()
		_check(not rect.intersects(game.menu_layout.board.get_global_rect())
			and game.get_node("%Menu").get_global_rect().encloses(rect), "Carte hors zone · " + label)
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().size() > 0:
		# Une fenêtre masquée peut suspendre le rendu automatique sur macOS.
		RenderingServer.force_draw(false)
		var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
		_check(root.get_texture().get_image().save_png(path) == OK, "Capture · " + label)


func _press(button: String) -> void:
	game.get_node("%" + button).pressed.emit()


func _finish() -> void:
	game._pause()
	_press("EndRun")
	for i in 300:
		game._physics_process(0.1)
		if game.screen == game.Screen.RESULTS:
			break
	_check(game.screen == game.Screen.RESULTS, "Fin de course")


func _test_giant_collection(profile: Control, saves: RunStore) -> void:
	# Reconstituer une course créditée à l’époque du Canyon.
	var legacy := Run.new()
	legacy.start(118, false, 0.0, Run.LIGHT_NOON_SECONDS, profile.talent_ranks, profile.completed_quests)
	legacy.route._catalogue_size = legacy.route.CANYON_CATALOGUE
	for giant: Dictionary in Run.Giants.ALL.slice(0, legacy.route.CANYON_CATALOGUE):
		legacy.quests.see_giant(giant.id)
	_check(not legacy.quests.reached.has("all_giants"), "Le catalogue actuel demande aussi les nouvelles rencontres")
	legacy.quests.reached.all_giants = profile.complete_quest("all_giants")
	var points: int = profile.talent_points
	_check(legacy.quests.reached.all_giants == Career.Award.POINT and profile.save_progress(legacy.quests)
		and saves.save(legacy, "alpin", -1, null), "Enregistrement de la collection du Canyon")
	_press("LoadRun")
	game._load_run(saves.list_runs()[0].id)
	var earned := "Voir tous les géants · Objectif validé"
	_check(game.screen == game.Screen.PAUSED and earned in card.accessibility_description
		and game.run.quests.seen_giants == legacy.quests.seen_giants, "Collection acquise sans ajouter de rencontres")
	_press("Primary")
	_finish()
	_check(earned in card.accessibility_description and profile.talent_points == points
		and profile.seen_giant_count == legacy.route.CANYON_CATALOGUE, "Bilan de l’ancienne collection sans second gain")
	_press("Home")


func _exercise() -> void:
	var directory := temp.get_current_dir()
	var store := Store.new(directory)
	store.set_value("sound", false)
	store.set_value("fullscreen", false)
	root.size = Vector2i(1280, 720)
	game = Arcade.instantiate()
	game.storage_dir = directory
	root.add_child(game)
	game.set_physics_process(false)
	card = game.get_node("%Menu/CareerCard")
	notice = game.get_node("%HUD/QuestNotice")
	var profile := game.get_node("%CabinetOptions") as Control
	var badge := game.get_node("%TalentBadge") as Label
	var saves := RunStore.new(directory)
	await process_frame
	_check(not badge.visible and not card.visible and not notice.visible, "Accueil sans gains")
	_press("Primary")
	game.run.phase = "driving"
	game.run.objects.clear()
	game.run.quests.collect("passengers", 7)
	for i in 9:
		game.run.contacts.encounter({"type": "ticket"})
	game.run.speed = Run.INITIAL_TARGET_SPEED
	game.run.distance = 935.0
	game.run.scoring._bonus = 8965
	game._physics_process(FRAME)
	game._pause()
	_check(card.visible and ("0 / %d" % Career.ids().size()) in card.accessibility_name and "9 / 10" in card.accessibility_description
		and "7 / 10" in card.accessibility_description, "Premiers paliers en pause")
	_check("Longueur d’un saut · 0 / 50 m" in card.accessibility_description
		and "Véhicules percutés en une course · 0 / 5" in card.accessibility_description,
		"Les nouveaux records sont visibles avant la première réussite")
	var catalogue := preload("res://ui/career_ui.gd")
	_check(catalogue.boss_catalogue().boss_surfer[1] == "Tour 40" and catalogue.boss_catalogue(true).boss_surfer[1] == "Tour 60",
		"La pause respecte le calendrier de la sauvegarde")
	await _capture("01-objectifs")
	root.size = Vector2i(660, 720)
	await _capture("pause-portrait")
	root.size = Vector2i(1280, 720)
	_press("Settings")
	await process_frame
	await process_frame
	_check(not card.visible, "La carte laisse place aux réglages")
	game.menu.set_panel(null)
	_check(saves.save(game.run, "alpin", -1, null), "Enregistrement à neuf tickets")
	var slot: String = saves.list_runs()[0].id
	_press("Primary")
	game.run.spawns.add_object(game.run.lane_x, 0.1, "ticket")
	for i in 34:
		game._physics_process(FRAME)
	_check(profile.talent_points == 2 and badge.text == "2" and badge.visible
		and Store.new(directory).completed_quests.size() == 2, "Deux validations immédiates, profil et badge")
	_check(notice.is_visible_in_tree() and "10 tickets" in notice.accessibility_name
		and "+1 point" in notice.accessibility_name, "Premier ticket de notification")
	await _capture("02-notification")
	game._pause()
	var elapsed: float = notice._elapsed
	game._physics_process(1.0)
	_check(notice._elapsed == elapsed and not notice.is_visible_in_tree(), "Notification figée en pause")
	_check("10 / 50" in card.accessibility_description and "/ 25 000" in card.accessibility_description,
		"Les jauges poursuivent la série en cours")
	await _capture("03-reussites")
	_press("Primary")
	for i in 17:
		game._physics_process(0.18)
	_check("10 000 points" in notice.accessibility_name, "Deuxième notification après la première")
	for i in 18:
		game._physics_process(0.18)
	_check(not notice.visible, "File de notifications épuisée")
	game.run.quests.see_giant("cat")
	game.run.scoring.record("speeding", -100)
	game.run.quests.collect("airstyle", 12)
	game.run.quests.collect("epic", 3)
	game._physics_process(FRAME)
	var saved := Store.new(directory)
	_check("cat" in saved.seen_giants and saved.quest_bests.get("speeding") == 1
		and saved.quest_bests.get("airstyle") == 12 and saved.quest_bests.get("epic") == 3, "Cumul écrit avant la fin de course")
	# Deux nouveaux seuils d’un coup, toujours dans la première course.
	game.run.distance = floorf(game.run.distance)
	game.run.scoring._bonus = 50000 - floori(game.run.distance)
	game._physics_process(FRAME)
	_check(profile.talent_points == 4 and profile.completed_quests.has_all(
		["score_10000", "score_25000", "score_50000", "tickets_10"]), "Chaque palier gagne un point")
	_check("25 000 points" in notice.accessibility_name, "Les paliers sont annoncés dans l’ordre")
	notice.advance(3.5, false, 22.0)
	_check("50 000 points" in notice.accessibility_name, "Annonce du dernier palier")
	game._pause()
	_check("50 000 / 100 000" in card.accessibility_description and "4 points gagnés" in card.accessibility_description,
		"Le prochain palier est proposé dès la même course")
	await _capture("03-paliers")
	_press("Primary")
	_finish()
	_check("Bilan" in card.accessibility_name and "4 points gagnés" in card.accessibility_description
		and "3 paliers" in card.accessibility_description, "Récapitulatif des objectifs")
	await _capture("04-bilan")
	_press("Home")
	_check(profile.buy_talent("capacity") and badge.text == "3", "Dépense au Garage")
	_press("LoadRun")
	game._load_run(slot)
	_check(game.screen == game.Screen.PAUSED and game.run.quests.counts.tickets == 9
		and game.run.quests.targets.tickets == 50 and game.run.talent_ranks.is_empty()
		and game.run.quests.counts.airstyle == 12 and game.run.quests.counts.epic == 3
		and game.run.quests.counts.speeding == 1 and "cat" in game.run.quests.seen_giants,
		"Compteurs et rangs de la sauvegarde, prochaine cible du profil")
	_press("Primary")
	game.run.contacts.encounter({"type": "ticket"})
	game._physics_process(FRAME)
	_check(profile.talent_points == 3 and not notice.visible and game.run.quests.reached.is_empty(),
		"Pas de double gain après rechargement")
	_finish()
	_press("Primary")
	_check(game.run.quests.counts.tickets == 0 and game.run.quests.targets.tickets == 50
		and game.run.quests.counts.airstyle == 12 and game.run.quests.counts.epic == 3
		and game.run.quests.counts.speeding == 1 and "cat" in game.run.quests.seen_giants
		and game.run.quests.targets.score == 100000 and game.run.talent_ranks.capacity == 1, "Nouvelle course avec paliers et achat")
	game._pause()
	await _capture("05-course-suivante")
	_press("Primary")
	# Se placer dans la zone du premier géant sans trafic, puis agir au clavier.
	game.run.phase = "driving"
	game.run.speed = Run.INITIAL_TARGET_SPEED
	game.run.objects.clear()
	game.run.spawns._next_road_item_z = INF
	game.run._traffic._next_spawn = INF
	game.run.road_z = Run.Road.z_at_distance(Run.Giants.center_metres(Run.Giants.FIRST_LAP) - 42.0)
	game.run.world_heading = atan(Run.road_slope(game.run.road_z))
	game._physics_process(FRAME)
	_check("Maintiens" not in game.get_node("%Effect").text, "Pas de consigne devant le géant")
	Input.action_press("speed_down_p2")
	for i in 36:
		game._physics_process(0.1)
	Input.action_release("speed_down_p2")
	_check(profile.completed_quests.has("giant") and "Repartir" not in game.get_node("%Effect").text
		and not notice.visible, "L’arrêt devant le géant est crédité sans notification")
	await _capture("06-geant")
	_finish()
	_press("Home")
	_test_giant_collection(profile, saves)

	# Placer la limite entre deux validations de la même image.
	for id in Career.ids():
		if profile.completed_quests.size() == Career.max_points() - 1:
			break
		if id not in ["tickets_50", "tickets_100", "tickets_200"]:
			profile.complete_quest(id)
	_press("Primary")
	game.run.quests.collect("tickets", 100)
	game._physics_process(FRAME)
	_check(profile.completed_quests.size() == Career.max_points() + 1 and profile.talent_points == Career.max_points() - 1
		and game.run.quests.reached.tickets_50 == Career.Award.POINT
		and game.run.quests.reached.tickets_100 == Career.Award.BONUS, "Seul le 38e objectif paie")
	notice.advance(3.5, true, 22.0)
	_check("Défi bonus" in notice.accessibility_name and notice.modulate.a == 1.0, "Défi bonus et animations réduites")
	_finish()
	_press("Home")
	for id in Career.ids():
		profile.complete_quest(id)
	_press("Primary")
	game._pause()
	var total := Career.ids().size()
	_check(("%d / %d" % [total, total]) in card.accessibility_name and "Carrière complète" in card.accessibility_description
		and profile.talent_points == Career.max_points() - 1, "100 % sans 39e point")
	await _capture("07-carriere-complete")
	_press("Primary")
	_finish()
	_press("Home")
	game._start_level_test(0)
	game._pause()
	_check(not card.visible and not notice.visible and not game.run.career, "Level Test indépendant")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Carrière solo vérifiée, notifications, sauvegarde, achat, plafond et objectifs bonus.")
	quit(1 if failed else 0)
