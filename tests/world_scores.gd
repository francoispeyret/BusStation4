extends SceneTree
## Sans réseau par défaut. Avec -- --local-worker, tester aussi la vraie API de Wrangler.

const World := preload("res://online/world_scores.gd")
const Store := preload("res://ui/cabinet_store.gd")
const RunStore := preload("res://ui/run_store.gd")
const Session := preload("res://arcade/coop_session.gd")
const LOCAL := "http://127.0.0.1:8787"
const TOKEN := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

class OfflineWorld extends World:
	var requests: Array[Dictionary] = []

	func _send(http: HTTPRequest, url: String, payload: Dictionary) -> Error:
		requests.append({"http": http, "url": url, "body": payload})
		return OK

	func reply(data: Variant, code := 200, result := HTTPRequest.RESULT_SUCCESS, index := -1) -> void:
		requests[index].http.request_completed.emit(result, code, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())


var failed := false
var temp := DirAccess.create_temp("bs4-world-")
var game
var options
var status: Label


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr(message)


func _finish() -> void:
	for i in 90:
		game.run.step(1.0 / 60.0, 0.0, false)
	game.run.end_run()
	for i in 300:
		game.run.step(1.0 / 60.0, 0.0, false)
	game._physics_process(1.0 / 60.0)
	_check(game.screen == game.Screen.RESULTS and game.run.finished, "Arrivée en course solo")
	game.get_node("%Initials").text = "Éto"
	game.get_node("%SaveScore").pressed.emit()
	_check(game.saved and options.get_node("%Ranking").visible, "Signature locale immédiate")


func _guided_solo(world: OfflineWorld) -> void:
	game.get_node("%Guidance").button_pressed = true
	game._on_primary()
	_check(game.run.guidance_enabled and game._career_active() and world.requests.is_empty()
		and not FileAccess.file_exists(game.storage_dir.path_join("world-player.json")),
		"Le départ guidé conserve la carrière sans identifiant ni ticket mondial")
	_finish()
	_check(world.requests.is_empty() and "Guidage" in status.text and options.share_scores
		and Store.new(game.storage_dir).top_scores().size() == 1,
		"La signature guidée reste locale sans changer le choix de partage")
	game.menu.close_panel()
	game._on_primary()
	_check(game.run.guidance_enabled and world.requests.is_empty(), "Rejouer en guidage reste local")
	game._home()
	game.get_node("%Guidance").button_pressed = false


func _coop_guidance(world: OfflineWorld) -> void:
	var count := world.requests.size()
	game._home()
	game._open_coop()
	game.coop.select_mode(Session.KEYBOARD)
	for mask in [0, 1, 2, 3]:
		for i in 2:
			game.coop.session.set_guidance(i, (mask & (1 << i)) != 0)
			game.coop.session.confirm_coach(i)
			game.coop.session.set_ready(i, true)
		_check(game.scores.guidance_blocks(game.run, game.coop.session) == (mask == 3),
			"En coop, le seuil de guidage est atteint uniquement si les deux pilotes sont guidés")
		game._pause()
		game._request_finish()
		for tick in 300:
			if game.coop.session.finished:
				break
			game._physics_process(1.0 / 60.0)
		_check(game.coop.session.finished and game.scores.pending_players.size() == 2, "Les deux scores coop peuvent être signés")
		for name in ["ABC", "DEF"]:
			game.get_node("%Initials").text = name
			game._save_score()
		_check(game.saved and world.requests.size() == count and ("Guidage" in status.text) == (mask == 3),
			"Les signatures coop ne sont jamais publiées au mondial solo")
		game.menu.close_panel()
		game._on_primary()


func _offline(world: OfflineWorld) -> void:
	var requests := world.requests
	_check(requests.size() == 1 and requests[0].url.ends_with("/v1/runs"), "Un seul départ")
	var player: String = requests[0].body.player
	_check(player.length() == 64 and Store.new(game.storage_dir).world_player_id() == player,
		"Identifiant persistant de l’installation")
	_check(requests[0].body.coach == "lagon" and requests[0].body.version == ProjectSettings.get_setting("application/config/version"),
		"Le départ identifie le bus et la version")
	game._save_score()
	_check(requests.size() == 1, "La signature attend la réponse de départ")
	world.reply({"token": TOKEN}, 201)
	_check(requests.size() == 2 and requests[1].url.ends_with("/v1/scores") and requests[1].body == {
		"token": TOKEN, "name": "ETO", "score": game.run.score, "distance": floori(game.run.distance),
		"duration": ceili(game.run.time), "difficulty": 5, "speedrun": null},
		"Publication normalisée après la réponse tardive, sans chrono de victoire")
	options.get_node("%ScoreTabs").current_tab = 1
	_check(requests.size() == 3 and requests[-1].body.is_empty()
		and requests[-1].url.ends_with("?metric=score"), "Consultation anonyme de la version publique")
	world.reply({"improved": true}, 200, HTTPRequest.RESULT_SUCCESS, 1)
	world.reply({"scores": []}, 200, HTTPRequest.RESULT_SUCCESS, 2)
	_check(requests.size() == 4, "Relire après amélioration pendant une requête")
	var row := {"name": "ETO", "coach": "lagon", "score": 123, "distance": 45, "version": "2.0.0"}
	var table: Tree = options.get_node("%Ranking")
	world.reply({"scores": [row], "version": "2.0.0"})
	_check("record" in status.text and table.visible and table.columns == 3
		and options.get_node("%ScoreVersion").text == "v2.0.0", "La version publique peut différer de la version installée")
	for invalid in [null, {}, {"scores": [null]}, {"scores": [row.merged({"name": "ET1"}, true)]},
			{"scores": [row.merged({"score": -1}, true)]}, {"scores": [row.merged({"version": "0.1.0"}, true)]}]:
		options.get_node("%RefreshWorld").pressed.emit()
		world.reply(invalid.merged({"version": "2.0.0"}) if invalid is Dictionary else invalid)
		_check("illisible" in options.get_node("%ScoreMessage").text, "Refus des classements malformés")
	var metrics: TabBar = options.get_node("%MetricTabs")
	metrics.current_tab = 1
	metrics.current_tab = 2
	options.get_node("%Legacy").button_pressed = true
	metrics.current_tab = 3
	_check(requests[-1].url.ends_with("?metric=distance"), "Une seule requête en cours")
	world.reply({"scores": [row], "version": "2.0.0"})
	_check(not table.visible and requests[-1].url.ends_with("?metric=speedrun&legacy=1"),
		"Les changements rapides ne montrent jamais le résultat d’un ancien filtre")
	world.reply({"scores": [row], "version": "2.0.0"})
	_check("illisible" in options.get_node("%ScoreMessage").text, "Un résultat sans temps ne passe pas pour un chrono")
	options.get_node("%RefreshWorld").pressed.emit()
	world.reply({"scores": [row.merged({"speedrun": 3723456, "version": "0.1.0"}, true)], "version": "2.0.0"})
	_check(table.visible and table.columns == 4 and table.get_root().get_child(0).get_text(2) == "01:02:03,456"
		and table.get_root().get_child(0).get_text(3) == "0.1.0", "Lecture d’un chrono mondial Legacy")
	game.menu.close_panel()
	game._on_primary()
	world.reply(null, 0, HTTPRequest.RESULT_CANT_CONNECT)
	var previous_count := Store.new(game.storage_dir).top_scores().size()
	_finish()
	_check("indisponible" in status.text and Store.new(game.storage_dir).top_scores().size() == previous_count + 1,
		"Une panne de réseau ne bloque ni la simulation ni le top local")
	game.menu.close_panel()
	game._on_primary()
	game._pause()
	game.menu.open_scores()
	options.get_node("%ShareScores").button_pressed = false
	options.get_node("%ShareScores").button_pressed = true
	world.reply({"token": TOKEN}, 201)
	game.menu.close_panel()
	game._on_primary()
	var count := requests.size()
	_finish()
	_check(requests.size() == count and "locale" in status.text, "Un partage désactivé annule la session courante")
	game._home()
	game._on_primary()
	var saves := RunStore.new(game.storage_dir)
	_check(saves.save(game.run, "lagon"), "Checkpoint local sans référence mondiale")
	game._home()
	game.get_node("%LoadRun").pressed.emit()
	count = requests.size()
	world.reply({"token": TOKEN}, 201)
	game._on_primary()
	_finish()
	_check(requests.size() == count and "locale" in status.text and options.get_node("%ResumeTabs").current_tab == 1,
		"Un checkpoint local ne récupère pas un ancien ticket et ouvre le tableau avec reprise")
	game._home()
	game._start_level_test(1)
	_check(requests.size() == count, "Aucune session mondiale en Level Test")
	game._home()
	game._start_boss_debug(5)
	_check(requests.size() == count, "Aucune session mondiale en test de boss")
	game._home()
	game._on_primary()
	world.reply({"token": TOKEN}, 201)
	game.run.route._difficulty_percent = 115
	game.run.route._difficulty_percent = 105
	game.run.time = 3600.0
	game.run.scoring._speedrun_ms = 3543123
	_finish()
	var records := Store.new(game.storage_dir).top_scores("speedrun")
	_check(requests[-1].body.difficulty == 115 and requests[-1].body.speedrun == 3543123
		and records.size() == 1 and records[0].difficulty == 115 and records[0].speedrun == 3543123,
		"Le maximum et le chrono de victoire signés sont identiques en local et à l’envoi")
	world.reply({}, 429)
	_check("minute" in status.text, "Limite du serveur indiquée à la signature")


func _checkpoint(world: OfflineWorld) -> void:
	var requests := world.requests
	game._home()
	game._on_primary()
	world.reply({"token": TOKEN}, 201)
	for i in 120:
		game.run.step(1.0 / 60.0, 0.0, false)
	game._save_checkpoint()
	var checkpoint: String = requests[-1].body.get("checkpoint", "")
	_check(requests[-1].url.ends_with("/v1/checkpoints") and checkpoint.length() == 64 and checkpoint != TOKEN
		and requests[-1].body.token == TOKEN and requests[-1].body.duration == ceili(game.run.time),
		"Inscription du checkpoint sans publier de résultat")
	var count := requests.size()
	_finish()
	_check(options.get_node("%ResumeTabs").current_tab == 0 and requests.size() == count,
		"La signature sans reprise attend la sauvegarde du checkpoint")
	world.reply({"saved": true}, 201)
	_check(requests[-1].url.ends_with("/v1/scores") and requests[-1].body.token == TOKEN,
		"Le départ initial utilise son propre ticket")
	world.reply({"improved": true})
	game._home()
	game.get_node("%LoadRun").pressed.emit()
	_check(requests[-1].url.ends_with("/v1/runs") and requests[-1].body.get("checkpoint") == checkpoint,
		"Reprise du checkpoint avec un nouveau ticket")
	var next := "a".repeat(64)
	world.reply({"token": next}, 201)
	game._on_primary()
	_finish()
	_check(requests[-1].body.token == next and options.get_node("%ResumeTabs").current_tab == 1
		and Store.new(game.storage_dir).top_scores("score", false, "", true).size() == 2,
		"Record avec reprise signé et conservé séparément")
	world.reply({"improved": true})
	options.get_node("%ScoreTabs").current_tab = 1
	_check(requests[-1].url.ends_with("?metric=score&resumed=1"), "Version live avec reprise")
	options.get_node("%Legacy").button_pressed = true
	world.reply({"scores": [], "version": "2.0.0", "resumed": true})
	_check(requests[-1].url.ends_with("?metric=score&legacy=1&resumed=1"), "Toutes versions avec reprise")
	world.reply({"scores": [], "version": "2.0.0"})
	_check("illisible" in options.get_node("%ScoreMessage").text, "Un ancien serveur ne mélange pas les catégories")
	game._home()
	game.get_node("%LoadRun").pressed.emit()
	world.reply({}, 410)
	count = requests.size()
	game._on_primary()
	_finish()
	_check(requests.size() == count and "expirée" in status.text, "Un checkpoint refusé reste local, sans départ de secours")


func _wrangler() -> void:
	var deadline := Time.get_ticks_msec() + 18000
	while status.text.begins_with("Envoi") and Time.get_ticks_msec() < deadline:
		await process_frame
	print(status.text)
	_check("Nouveau record" in status.text, "La soumission doit être acceptée par le Worker local")
	options.get_node("%ScoreTabs").current_tab = 1
	while options.get_node("%RefreshWorld").disabled and Time.get_ticks_msec() < deadline:
		await process_frame
	var table: Tree = options.get_node("%Ranking")
	var found := false
	if table.visible:
		for item in table.get_root().get_children():
			if item.get_text(1) == "ETO" and item.get_text(2) == "%d pts" % game.run.score and table.columns == 3:
				found = true
	_check(found, "Relire le score de la course depuis D1")
	options.get_node("%MetricTabs").current_tab = 2
	while options.get_node("%RefreshWorld").disabled and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(table.visible and table.get_root().get_child(0).get_text(2) == "5 %", "Relire la difficulté depuis D1")
	options.get_node("%Legacy").button_pressed = true
	while options.get_node("%RefreshWorld").disabled and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(table.visible and table.columns == 4 and table.get_root().get_child(0).get_text(3) == Store.game_version(),
		"Relire la version enregistrée depuis D1")

	game._home()
	game.get_node("%LoadRun").pressed.emit()
	_check(game.scores.resumed, "Le checkpoint enregistré dans D1 est chargé")
	game._on_primary()
	_finish()
	deadline = Time.get_ticks_msec() + 18000
	while status.text.begins_with("Envoi") and Time.get_ticks_msec() < deadline:
		await process_frame
	_check("Nouveau record" in status.text, "Nouveau record indépendant après reprise dans D1")
	options.get_node("%ScoreTabs").current_tab = 1
	while options.get_node("%RefreshWorld").disabled and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(options.get_node("%ResumeTabs").current_tab == 1 and table.visible
		and table.get_root().get_child(0).get_text(1) == "ETO", "Relire le score avec reprise depuis D1")


func _test() -> void:
	var live := "--local-worker" in OS.get_cmdline_user_args()
	_check(World.validate_url("https://bs4-classement.example.workers.dev/") == "https://bs4-classement.example.workers.dev",
		"Adresse HTTPS du Worker")
	for invalid in ["", "http://game.example", "https://user@game.example", "https://game.example/path"]:
		_check(World.validate_url(invalid).is_empty(), "Origine non sûre refusée")
	game = load("res://arcade.tscn").instantiate()
	game.storage_dir = temp.get_current_dir()
	var store := Store.new(game.storage_dir)
	store.set_value("reduced_motion", true)
	store.set_value("fullscreen", false)
	store.set_value("coach", "lagon")
	if not live:
		game._world.free()
		game._world = OfflineWorld.new()
	game._world.endpoint = LOCAL
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	options = game.get_node("%CabinetOptions")
	status = options.get_node("%SharingStatus")
	_check(options.share_scores and options.get_node("%ShareScores").button_pressed,
		"Le partage est activé pour un nouveau profil")
	if not live:
		_guided_solo(game._world)
	options.get_node("%ShareScores").button_pressed = false
	game._on_primary()
	_finish()
	_check(not options.share_scores and not FileAccess.file_exists(game.storage_dir.path_join("world-player.json")),
		"Pas d’identifiant ni de partage après désactivation")
	options.get_node("%ShareScores").button_pressed = true
	game.menu.close_panel()
	game._on_primary()
	game._pause()
	game._on_primary()
	if live:
		for i in 60:
			game.run.step(1.0 / 60.0, 0.0, false)
		game._save_checkpoint()
	_finish()
	if live:
		await _wrangler()
	else:
		_offline(game._world)
		_checkpoint(game._world)
		_coop_guidance(game._world)
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Classement mondial solo vérifié%s." % (" avec Wrangler et D1 en local" if live else " hors ligne"))
	quit(1 if failed else 0)
