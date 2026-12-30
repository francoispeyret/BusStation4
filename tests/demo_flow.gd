extends SceneTree
## Parcours réel du premier lancement jusqu’au bilan, avec des entrées clavier et manette.

const Store := preload("res://ui/cabinet_store.gd")
const Run := preload("res://arcade/run.gd")
const Ticket := preload("res://ui/arcade/demo_ticket.gd")
const Pilot := preload("support/demo_pilot.gd")
const Cleanup := preload("support/audio_cleanup.gd")
var failed := false
var game


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _pad(index: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = down
		game.gamepad_ui._observe_input(event)
		root.push_input(event, true)


func _launch(directory: String) -> void:
	var startup := (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	startup.storage_dir = directory
	root.add_child(startup)
	current_scene = startup
	for i in 3000:
		await process_frame
		if current_scene != startup:
			break
	game = current_scene
	game.set_physics_process(false)
	await process_frame


func _close() -> void:
	current_scene = null
	game.queue_free()
	await Cleanup.drain(self)


func _try_menu() -> void:
	var folder := DirAccess.create_temp("bs4-intro-menu-")
	var store := Store.new(folder.get_current_dir())
	store.set_value("reduced_motion", true)
	store.set_value("fullscreen", false)
	store.set_value("keyboard", {"release_spell:0": KEY_T})
	await _launch(folder.get_current_dir())
	var ticket: Ticket = game._ticket
	_check(ticket != null and not ticket.is_processing() and ticket._panel.modulate.a == 1.0,
		"Accueil visible immédiatement avec animations réduites")
	_check(ticket._keys[1].text == "T", "Commande personnalisée affichée sur le billet")
	_check(not ticket.guidance.button_pressed, "Respect du réglage précédent")
	_pad(JOY_BUTTON_DPAD_UP)
	_check(ticket._keys[0].text == "Stick G" and ticket._keys[2].text == "LT"
		and ticket.guidance.has_focus(), "La manette actualise les commandes et se déplace vers le guidage")
	_pad(JOY_BUTTON_A)
	_check(ticket.guidance.button_pressed, "Le guidage peut être activé à la manette")
	_key(KEY_ESCAPE)
	_check(game.screen == game.Screen.HOME and game._ticket == null and game.get_node("%Primary").has_focus(),
		"Échap ouvre le menu sans démarrer de course")
	await _close()
	await _launch(folder.get_current_dir())
	_check(game.screen == game.Screen.HOME and game._ticket == null and game.run.guidance_enabled,
		"Retour au cockpit avec le guidage choisi et sans revoir l’introduction")
	await _close()


func _win(right: bool) -> void:
	var r: Run = game.run
	r.start(61, true, 0.0, Run.LIGHT_NOON_SECONDS, {})
	game._reset_run_ui()
	var pilot := Pilot.new()
	pilot.fork = 1.0 if right else -1.0
	for tick in 60 * 450:
		pilot.drive(r)
		if r.finished:
			break
	game._advance_solo(1.0 / 60.0)
	_check(game.screen == game.Screen.FINALE and r.finale_difficulty == (100 if right else 80)
		and not game._can_sign_score() and not game.get_node("%Menu").visible, "Bilan reporté à la décision")
	_check(game._ticket.primary.has_focus() and game._ticket.steam.is_visible_in_tree(),
		"La poursuite est prioritaire et la boutique reste facultative")
	_key(KEY_ENTER)
	_check(game.screen == game.Screen.FINALE, "Une confirmation en fin de combat ne passe pas le billet")
	while Time.get_ticks_msec() <= game._ticket._accept_after:
		await process_frame


func _try_endless() -> void:
	var folder := DirAccess.create_temp("bs4-intro-depart-")
	var directory := folder.get_current_dir()
	await _launch(directory)
	_check(game.screen == game.Screen.WELCOME and game._ticket.primary.has_focus()
		and game._ticket.guidance.button_pressed, "Prise en main guidée au premier lancement")
	_key(KEY_ENTER)
	_check(game.screen == game.Screen.DRIVING and game.run.guidance_enabled and Store.new(directory).values.welcomed,
		"Une validation démarre directement la course guidée")
	await _win(true)
	var r: Run = game.run
	var points := r.score
	var combo := r.combo_hundredths
	var chrono := r.speedrun_ms
	_check("ultra_ram" in Store.new(directory).unlocked_powers, "Les gains sont déjà acquis au moment du choix")
	_pad(JOY_BUTTON_A)
	_check(game.screen == game.Screen.DRIVING and game.run == r and r.endless and r.score == points
		and r.combo_hundredths == combo and r.health == Run.MAX_HEALTH and r.speedrun_ms == chrono,
		"Même bus, même score, même combo et chrono figé au retour sur la route")
	game._pause()
	_check("Route infinie" in game.get_node("%Summary").text, "La pause identifie la route infinie")
	await game._save_run()
	var saves: Array = game._run_store().list_runs()
	_check(saves.size() == 1 and saves[0].endless and saves[0].lap == 9, "Sauvegarde juste après la finale")
	if saves.is_empty():
		await _close()
		return
	game._home()
	for i in 240:
		if not game.garage.revealing:
			break
		game.garage.advance(game.run, 0.1)
	game._open_run_saves()
	game._load_run(saves[0].id)
	_check(game.screen == game.Screen.PAUSED and game.run.endless and game.run.score == points,
		"Le menu reprend la bonne partie en pause")
	game._on_primary()
	game._pause()
	game._request_finish()
	for i in 360:
		if game.screen != game.Screen.DRIVING:
			break
		game._advance_solo(1.0 / 60.0)
	_check(game.screen == game.Screen.RESULTS and game._ticket == null and game._can_sign_score(),
		"La fin volontaire de la route infinie donne directement le bilan et la signature")
	game._on_primary()
	_check(game.screen == game.Screen.DRIVING and not game.run.endless, "Rejouer au premier tour")
	await _win(false)
	_key(KEY_RIGHT)
	_check(game._ticket.secondary.has_focus(), "Le bilan est accessible au clavier")
	_key(KEY_ENTER)
	_check(game.screen == game.Screen.RESULTS and not game.run.endless and game._can_sign_score(),
		"Choix du bilan dès la victoire sans passer par la boutique")
	await _close()


func _exercise() -> void:
	var id = ProjectSettings.get_setting("demo/full_game_app_id")
	ProjectSettings.set_setting("demo/full_game_app_id", 0)
	_check(Ticket.steam_url() == Ticket.STEAM_SEARCH, "Recherche Steam en l’absence de fiche")
	ProjectSettings.set_setting("demo/full_game_app_id", 123456)
	_check(Ticket.steam_url() == "https://store.steampowered.com/app/123456/", "Adresse de la fiche du jeu")
	ProjectSettings.set_setting("demo/full_game_app_id", id)
	await _try_menu()
	await _try_endless()
	if not failed:
		print("Billet d’accueil, guidage, victoire, reprise, sauvegarde et bilan vérifiés.")
	quit(1 if failed else 0)
