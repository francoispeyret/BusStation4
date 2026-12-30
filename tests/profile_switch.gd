extends SceneTree
## La démo conserve les progrès locaux sans demander ni afficher d’identité.

const Store := preload("res://ui/cabinet_store.gd")
const RunStore := preload("res://ui/run_store.gd")

var failed := false
var game


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("ÉCHEC — " + message)


func _launch(directory: String) -> void:
	game = preload("res://arcade.tscn").instantiate()
	game.storage_dir = directory
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	_check(game.screen == game.Screen.HOME and game.get_node("%Primary").has_focus()
		and not game.has_node("%ProfileMenu") and not game.has_node("%ProfilePicker")
		and not game.get_node("%Cockpit").has_node("Mirror") and not game.has_node("%DebugPanel"),
		"Le départ en solo a le focus sans profil ni commande de débogage")


func _check_lobby() -> void:
	game.get_node("%Coop").pressed.emit()
	await process_frame
	var lobby = game.coop.menu
	var cabin = game.get_node("%Cockpit")
	_check(lobby.is_visible_in_tree() and lobby.on_paper and cabin.is_visible_in_tree()
		and cabin._parts.RankingSheet.visible and cabin._document == lobby
		and not game.get_node("%More").is_visible_in_tree(),
		"La feuille du salon coop occupe le pare-soleil sans afficher les boutons de l’accueil")
	_check(lobby.oversampling_with_scale == CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED
		and lobby._content.oversampling_with_scale != CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED,
		"Le salon coop hérite de la résolution de la feuille pendant son ouverture")
	_check(lobby._mode_buttons[0].has_focus(), "Le clavier partagé est sélectionné à l’ouverture du salon")
	game.coop.select_mode(game.coop.session.KEYBOARD)
	for i in 2:
		_check(lobby._catalogue._player_panels[i]._picker.text == "Joueur %d" % (i + 1),
			"La coop distingue les deux pilotes sans utiliser les anciennes identités")
	game.coop.back()
	game.coop.back()


func _exercise() -> void:
	var temp := DirAccess.create_temp("bs4-profile-switch-")
	var directory := temp.get_current_dir()
	var store := Store.new(directory)
	store.set_value("sound", false)
	store.set_value("fullscreen", false)
	store.set_value("reduced_motion", true)
	await _launch(directory)
	_check(game.garage.preview_coach == "alpin" and not game.get_node("%TalentBadge").visible,
		"Premier départ avec le bus par défaut")
	var options = game.get_node("%CabinetOptions")
	var guidance: Button = game.get_node("%Guidance")
	guidance.button_pressed = true
	var style := Vector3i(16, 2, 4)
	options.set_coach_style("lagon", style)
	game.get_node("%Next").pressed.emit()
	_check(game.get_node("%Cockpit")._preview._style == style, "Le tableau de bord montre la livrée du Combi")
	game.get_node("%Garage").pressed.emit()
	_check(game.get_node("%HomeFleet/Grid/Bus1/Preview")._style == style
		and game.get_node("%HomeFleet/Grid/Bus0/Preview")._style == Vector3i.ZERO,
		"Chaque miniature du catalogue utilise les pièces du bon bus")
	game.menu.close_panel()
	options.unlock_coach(Store.TAXI_REWARD_COACH)
	options.acknowledge_coach_reveal(Store.TAXI_REWARD_COACH)
	options.complete_quest("tickets_2")
	options.complete_quest("giant")
	_check(options.buy_talent("capacity") and options.save_score("LIA", 4242, 42.0), "Achat et record locaux")
	game.get_node("%Primary").pressed.emit()
	_check(game.run.guidance_enabled and not guidance.is_visible_in_tree(),
		"Le guidage reste actif au départ après un changement de bus")
	game._pause()
	await game._save_run()
	var saves := RunStore.new(directory).list_runs()
	_check(saves.size() == 1 and not FileAccess.file_exists(directory.path_join("player.json")),
		"Une partie peut être enregistrée sans créer de fiche")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)

	# Une fiche existante ne doit plus guider l’accès aux données, y compris en coop.
	var identity := directory.path_join("player.json")
	_check(Store.write_json(identity, {"name": "Lia", "avatar": 5}), "Ancienne fiche de démo")
	var original := FileAccess.get_file_as_string(identity)
	await _launch(directory)
	await _check_lobby()
	options = game.get_node("%CabinetOptions")
	guidance = game.get_node("%Guidance")
	var badge: Label = game.get_node("%TalentBadge")
	_check(guidance.button_pressed, "Le jeu retrouve le guidage")
	_check(game.get_node("%Cockpit")._preview._style == style and game.get_node("%Road")._stage._style == style,
		"Le jeu retrouve la livrée sur le tableau de bord et sur la route")
	guidance.button_pressed = false
	_check(game.garage.preview_coach == "lagon" and options.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not game.garage.revealing and not options.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and options.completed_quests == {"tickets_2": true, "giant": true} and options.talent_ranks == {"capacity": 1}
		and badge.visible and badge.text == "1", "Le bus, les objectifs et les talents survivent à la relance")
	game.get_node("%WorkshopButton").pressed.emit()
	var workshop: Control = game._workshop
	_check(workshop.visible and workshop._points.text == "1 point disponible"
		and workshop.profile.completed_quests.size() == 2, "Le garage retrouve la carrière")
	workshop.exit_arrow.pressed.emit()
	game.get_node("%Cockpit/Ranking").pressed.emit()
	game.get_node("%Cockpit/Visor/Details").pressed.emit()
	var ranking: Tree = options.get_node("%Ranking")
	_check(ranking.is_visible_in_tree() and ranking.get_root().get_child_count() == 1
		and ranking.get_root().get_child(0).get_text(1) == "LIA"
		and not options.has_node("%ShareScores") and not options.has_node("%RefreshWorld"),
		"Les scores signés restent visibles dans le classement local")
	game.menu.close_panel()
	game.get_node("%LoadRun").pressed.emit()
	var rows: VBoxContainer = game.get_node("%RunSaves").rows
	if rows.get_child_count() == 1:
		rows.get_child(0).pressed.emit()
	_check(game.screen == game.Screen.PAUSED and game._race_coach == "lagon", "Reprise depuis le premier emplacement")
	_check(game.get_node("%Road")._stage._style == style, "La course sauvegardée retrouve les pièces du pilote")
	_check(game.run.guidance_enabled, "La reprise respecte le guidage de la course sauvegardée")
	game._home()
	_check(not guidance.button_pressed, "La reprise conserve le réglage de guidage du menu")
	options.unlock_coach(Store.ALIEN_REWARD_COACH)
	game._home()
	_check(game.garage.revealing and game.garage.preview_coach == Store.ALIEN_REWARD_COACH
		and game.get_node("%LoadRun").disabled and game.get_node("%LoadCoopRun").disabled
		and not game.has_node("%ProfileMenu"), "La remise des clés garde ses commandes sans avatar")
	_check(FileAccess.get_file_as_string(identity) == original, "L’ancienne fiche reste intacte")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Accueil direct, salon coop, garage, scores et reprise locale vérifiés.")
	quit(1 if failed else 0)
