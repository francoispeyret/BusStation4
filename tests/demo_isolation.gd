extends SceneTree
## Contrôle le paquet de démo, les scores locaux et la compatibilité des deux postes en LAN.

const Arcade := preload("res://arcade.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Lan := preload("res://arcade/coop_lan.gd")

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func _check_resources() -> void:
	_check(OS.get_user_data_dir().get_file() == "Bus Station 4 Demo", "Dossier de données propre à la démo")
	_check(not ProjectSettings.has_setting("leaderboard/url"), "Aucun service de classement")
	_check(not InputMap.has_action("toggle_debug_panel"), "Aucun raccourci de débogage")
	for page in ["clavier", "heberger", "manettes", "rejoindre"]:
		_check(ResourceLoader.exists("res://assets/coop/%s.webp" % page), "Affiche coop · " + page)
	for coach in Store.COACHES:
		_check(ResourceLoader.exists("res://view/styles/%s.res" % coach), "Style du bus · " + coach)
	if FileAccess.file_exists("res://export_presets.cfg"):
		return
	# Dans le PCK, contrôler aussi le retrait effectif des fichiers exclus.
	for path in ["online/world_scores.gd", "updates/game_updater.gd", "ui/arcade/debug_selector.gd",
			"view/trailer.gd", "audio/trailer.ogg", "audio/boss/michu-battle.wav", "assets/michu-boss-portrait.png"]:
		_check(not ResourceLoader.exists("res://" + path), "Exclusion du paquet · " + path)
	var giants := []
	for file in ResourceLoader.list_directory("res://assets/giants"):
		if file.ends_with(".glb"):
			giants.append(file.get_basename())
	giants.sort()
	_check(giants == ["fennec", "rabbit", "ram"], "Uniquement les trois modèles de géants")


func _check_menu(game) -> void:
	_check(game.find_children("*", "HTTPRequest", true, false).is_empty(), "Aucun client HTTP au lancement")
	for name in ["Updates", "UpdatePanel", "LevelTestPanel", "BossDebugSelect", "GiantDebugSelect", "Trailer"]:
		_check(not game.has_node("%" + name), "Pas de commande cachée · " + name)
	_check("DÉMO" in game.get_node("%HomeVersion").text, "Version de démonstration visible")
	game.get_node("%More").pressed.emit()
	_check(not game.get_node("%Cockpit")._parts.Updates.visible, "Touche de mise à jour retirée")
	for file in game.menu.CREDIT_FILES:
		_check(FileAccess.file_exists("res://credits/%s.txt" % file), "Crédits fournis · " + file)
	game.get_node("%Credits").pressed.emit()
	_check("Moteur Godot" in game.get_node("%CreditsText").text, "Crédits accessibles")
	game.get_node("%PanelBack").pressed.emit()
	_check(game.get_node("%Credits").has_focus(), "Retour aux crédits à la manette")
	game.get_node("%MoreBack").pressed.emit()


func _check_scores(game) -> void:
	var options = game.get_node("%CabinetOptions")
	game.get_node("%Primary").pressed.emit()
	_check(game.screen == game.Screen.DRIVING, "Départ du garage")
	var sound = game.get_node("Audio")
	for event in [["boss_drift", "nyc_taxi", "_taxi_boss_loop"], ["snowplow_intro", "snowplow", "_snowplow_boss_loop"],
			["alien_boss_started", "alien", "_alien_boss_loop"]]:
		sound.effect(event[0], event[1])
		_check(sound.boss_music.playing and sound.boss_music.stream == sound.get(event[2]), "Musique · " + event[1])
	game.run.score = 1234
	game.run.finished = true
	sound.finish_run()
	game._results()
	game.get_node("%Initials").text = "LIA"
	game.get_node("%SaveScore").pressed.emit()
	var rows: Array = options.local_scores()
	_check(game.saved and rows.size() == 1 and rows[0].name == "LIA" and rows[0].score == 1234,
		"Signature du résultat dans le classement local")
	_check(not FileAccess.file_exists(game.storage_dir.path_join("world-player.json")), "Pas de profil en ligne")
	game.get_node("%PanelBack").pressed.emit()
	game.get_node("%Home").pressed.emit()
	var cockpit = game.get_node("%Cockpit")
	cockpit.get_node("Ranking").pressed.emit()
	_check(cockpit.visor._rows == rows and cockpit.visor.get_node("Details").has_focus(), "Aperçu local du classement")
	cockpit.visor.get_node("Details").pressed.emit()
	var metrics = options.get_node("%MetricTabs")
	_check(metrics.tab_count == 4 and metrics.has_focus() and "3 boss" in metrics.get_tab_title(3),
		"Détail du classement local et chrono des trois boss")


func _check_lan() -> void:
	var host := Lan.new()
	var guest := Lan.new()
	root.add_child(host)
	root.add_child(guest)
	var refusals := []
	guest.peer_lost.connect(refusals.append)
	guest._receive({"protocol": 75, "host": true, "version": Store.game_version()})
	_check(not guest.connected() and refusals.size() == 1, "Refus du jeu complet, même à version identique")
	_check(host.host(0) == OK and guest.join("127.0.0.1", host.listening_port()) == OK, "Connexion locale")
	var limit := Time.get_ticks_msec() + 3000
	while not (host.connected() and guest.connected()) and Time.get_ticks_msec() < limit:
		await process_frame
	_check(host.connected() and guest.connected(), "Deux démos peuvent jouer en LAN")
	guest.close()
	host.close()
	guest.queue_free()
	host.queue_free()


func _run() -> void:
	_check_resources()
	var temp := DirAccess.create_temp("bs4-demo-isolation-")
	var store := Store.new(temp.get_current_dir())
	store.set_value("sound", false)
	store.set_value("fullscreen", false)
	store.set_value("reduced_motion", true)
	var game = Arcade.instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	_check_menu(game)
	_check_scores(game)
	game.queue_free()
	await _check_lan()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Démo vérifiée · ressources, menus, musiques, classement local, compatibilité LAN")
	quit(1 if failed else 0)
