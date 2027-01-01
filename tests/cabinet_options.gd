extends SceneTree

const Options := preload("res://ui/cabinet_options.tscn")
const Store := preload("res://ui/cabinet_store.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const CoopInput := preload("res://ui/coop_driver_input.gd")
var failed := false

class RoadStub extends Node:
	var detail := -1
	var styles: Array[Dictionary] = []
	func set_detail(level: int) -> void:
		detail = level
	func set_coach_styles(choices: Dictionary) -> void:
		styles.append(choices)


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr(message)


func _tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _check_keyboard(tabs: TabContainer, directory: String) -> void:
	tabs.current_tab = 3
	var panel := tabs.get_tab_control(3)
	var devices := tabs.get_tab_bar().get_node("CommandLayouts")
	var pad_view := panel.get_node("Content/Scroll/Inset/Rows/Gamepads")
	devices.get_child(1).pressed.emit()
	_check(pad_view.is_visible_in_tree() and pad_view.get_child_count() == 27 and not panel.get_node("Content/Scroll/Inset/Rows/Grid").visible,
		"Les commandes Xbox et PlayStation s’affichent ensemble")
	devices.get_child(0).pressed.emit()
	_check(not pad_view.visible, "Retour aux touches du clavier")
	var alternate := panel.find_child("dodge_left_p2_1", true, false) as Button
	var primary := panel.find_child("drive_left_p2_0", true, false) as Button
	var reset := panel.get_node("Content/Tools/Reset") as Button
	var accelerate := panel.find_child("speed_up_0", true, false) as Button
	var expected := "W" if DisplayServer.get_name() == "headless" else OS.get_keycode_string(
		DisplayServer.keyboard_get_keycode_from_physical(KEY_W))
	_check(panel.find_child("speed_up_1", true, false) == null and accelerate.text == expected
		and Keyboard.names("speed_up") == PackedStringArray([expected]),
		"Une seule touche d’accélération de J1 suit la disposition du clavier au premier lancement")
	_check(alternate.is_visible_in_tree() and alternate.text == "Pavé 7" and primary.text == "←"
		and reset.disabled, "L’onglet affiche les deux commandes de J2")
	var power := panel.find_child("direct_2_0", true, false) as Button
	_check(power.text == "2" and panel.find_child("direct_2_p2_0", true, false).text == "8"
		and panel.find_child("direct_2_p2_1", true, false).text == "Pavé 2", "Accès direct des deux pilotes")
	power.pressed.emit()
	_tap(KEY_F)
	_check(power.text == "F" and Store.new(directory).values.keyboard.get("direct_2:0") == KEY_F,
		"Le raccourci du deuxième pouvoir est enregistré")
	reset.pressed.emit()
	_check(power.text == "2", "La réinitialisation restaure le deuxième pouvoir")
	alternate.pressed.emit()
	for key in [KEY_P, KEY_D, KEY_KP_9, KEY_1]:
		_tap(key)
		_check(alternate.text == "…" and Store.new(directory).values.keyboard.is_empty(),
			"Une touche réservée ou en conflit ne remplace aucune commande")
	_tap(KEY_ESCAPE)
	_check(alternate.text == "Pavé 7" and reset.disabled, "Échap annule l’affectation")
	alternate.pressed.emit()
	_tap(KEY_K)
	primary.pressed.emit()
	_tap(KEY_F)
	var saved := Store.new(directory).values.keyboard as Dictionary
	primary.pressed.emit()
	panel.get_node("Content/Tools/CancelBinding").pressed.emit()
	_check(primary.text == "F" and Store.new(directory).values.keyboard == saved, "Annuler une affectation conserve les touches modifiées")
	_check(alternate.text == "K" and primary.text == "F" and saved.size() == 2 and not reset.disabled,
		"Deux réaffectations consécutives sont enregistrées")
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_F
	_check(CoopInput.movement(event, 0) == -1 and CoopInput.movement(event, 1) == 0
		and CoopInput.movement(event, -1) == 0, "La nouvelle touche dirige J2 et le pilote LAN")
	Keyboard.apply({})
	_check(not event.is_action("drive_left_p2"), "Rétablissement temporaire des valeurs du projet")
	Keyboard.apply(saved)
	event.keycode = KEY_K
	_check(CoopInput.dodge_direction(event, 1) == -1 and CoopInput.dodge_direction(event, 0) == 0
		and Keyboard.names("drive_left_p2") == PackedStringArray(["F", "Pavé 4"]),
		"Les touches modifiées sont relues sans changer l’autre emplacement")
	event.keycode = KEY_KP_7
	_check(CoopInput.dodge_direction(event) == 0, "L’ancienne affectation est retirée")
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	_check(CoopInput.dodge_direction(pad) == -1, "La manette reste active")
	primary.pressed.emit()
	tabs.current_tab = 0
	_tap(KEY_T)
	_check(primary.text == "F", "Changer d’onglet arrête la saisie")
	tabs.current_tab = 3
	accelerate.pressed.emit()
	_tap(KEY_T)
	Keyboard.apply(Store.new(directory).values.keyboard)
	_check(accelerate.text == "T" and Keyboard.names("speed_up") == PackedStringArray(["T"]),
		"Le choix du joueur remplace la touche locale et reste seul après relecture")
	reset.pressed.emit()
	_check(accelerate.text == expected and Keyboard.names("speed_up") == PackedStringArray([expected]),
		"Réinitialiser retrouve uniquement la touche locale d’accélération de J1")
	_check(primary.text == "←" and alternate.text == "Pavé 7" and Store.new(directory).values.keyboard.is_empty()
		and CoopInput.dodge_direction(event, 1) == -1, "La réinitialisation restaure le clavier d’origine")
	for invalid in [{"drive_left:0": KEY_P}, {"bad": KEY_F}, {"drive_left:0": KEY_RIGHT},
			{"brake:0": -42}, {"drive_right:0": "K"}, {"brake:0": 65.5}]:
		_check(not Store.new(directory).set_value("keyboard", invalid), "Rejet d’une configuration invalide")
	tabs.current_tab = 0


func _check_render_scale(options, directory: String) -> void:
	var scale: OptionButton = options.get_node("%Scale")
	var output := root.size
	var mode := root.mode
	var canvas := root.get_stretch_transform()
	_check(scale.selected == Store.SCALES.find(1.0) and root.scaling_3d_scale == 1.0,
		"Le rendu est natif par défaut")
	for index in Store.SCALES.size():
		var factor: float = Store.SCALES[index]
		scale.item_selected.emit(index)
		_check(scale.selected == index and scale.text.begins_with("%d %%" % roundi(factor * 100)),
			"Pourcentage du rendu 3D pour %s" % factor)
		_check(is_equal_approx(root.scaling_3d_scale, factor) and options.graphics_settings().resolutionScale == factor
			and Store.new(directory).values.resolutionScale == factor, "Échelle appliquée, mesurée et relue pour %s" % factor)
		_check(root.size == output and root.mode == mode and root.get_stretch_transform() == canvas,
			"La fenêtre et le canevas 2D conservent leurs dimensions")
	var store := Store.new(directory)
	for invalid in [0, -0.5, 0.751, 1.5, 3, "0.75", true, null]:
		_check(not store.set_value("resolutionScale", invalid), "Rejet d’une résolution 3D invalide")
	scale.item_selected.emit(Store.SCALES.find(1.0))


func _check_msaa(options) -> void:
	var detail: OptionButton = options.get_node("%Detail")
	var scale: OptionButton = options.get_node("%Scale")
	var msaa: OptionButton = options.get_node("%MSAA")
	var display: Control = options.get_node("%SettingsTabs").get_tab_control(0)
	_check(display.get_global_rect().encloses(msaa.get_global_rect())
		and scale.find_next_valid_focus() == msaa and msaa.find_next_valid_focus() == options.get_node("%ShowFps"),
		"L’anticrénelage est visible et accessible par tabulation après la résolution")
	scale.grab_focus()
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_DPAD_DOWN
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	_check(root.gui_get_focus_owner() == msaa, "La croix descend de la résolution à l’anticrénelage")
	_check(msaa.item_count == 5 and msaa.selected == 0 and root.msaa_3d == Viewport.MSAA_4X,
		"Le profil Moyen utilise le MSAA 4× par défaut")
	var automatic := [Viewport.MSAA_DISABLED, Viewport.MSAA_4X, Viewport.MSAA_4X, Viewport.MSAA_8X]
	for i in automatic.size():
		detail.item_selected.emit(i)
		_check(root.msaa_3d == automatic[i] and msaa.selected == 0, "MSAA automatique pour " + Store.DETAILS[i])
	var manual := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
	for i in manual.size():
		msaa.item_selected.emit(i + 1)
		detail.item_selected.emit(0 if i % 2 else 1)
		_check(root.msaa_3d == manual[i] and msaa.selected == i + 1, "Le MSAA explicite survit au changement de détail")
	msaa.item_selected.emit(0)
	_check(root.msaa_3d == Viewport.MSAA_DISABLED and options.graphics_settings().msaaSamples == 0,
		"Revenir en Auto rétablit le profil Bas et actualise les mesures")
	msaa.item_selected.emit(2)


func _check_world_scores(options, directory: String) -> void:
	var panel: Control = options.get_node("ScoresPanel")
	var tabs: TabBar = options.get_node("%ScoreTabs")
	var table: Tree = options.get_node("%Ranking")
	var refresh: Button = options.get_node("%RefreshWorld")
	var message: Label = options.get_node("%ScoreMessage")
	var share: CheckButton = options.get_node("%ShareScores")
	var status: Label = options.get_node("%SharingStatus")
	var requests := []
	var choices := []
	options.world_requested.connect(func(metric, legacy, resumed): requests.append([metric, legacy, resumed]))
	options.sharing_changed.connect(func(enabled: bool): choices.append(enabled))
	options.setup_world(false, false)
	panel.show()
	tabs.current_tab = 1
	await process_frame
	_check(share.disabled and not share.button_pressed and refresh.disabled and requests.is_empty()
		and message.is_visible_in_tree() and message.text == "Classement mondial indisponible sur cette version.",
		"Sans service configuré, le classement mondial reste consultable sans requête")
	options.refresh_scores("Score enregistré.")
	options.setup_world(true, options.share_scores)
	options.show_sharing_status("Publication en cours…")
	await process_frame
	_check(tabs.current_tab == 0 and table.is_visible_in_tree() and is_equal_approx(table.size.x, panel.size.x)
		and share.is_visible_in_tree() and not share.disabled and share.button_pressed
		and status.is_visible_in_tree() and options.get_node("%ScoreIntro").text == "Score enregistré."
		and requests.is_empty() and choices.is_empty(), "Le partage reste facultatif et indépendant du score local")
	share.button_pressed = false
	share.button_pressed = true
	_check(options.share_scores and Store.new(directory).values.share_scores and choices == [false, true],
		"Le partage des prochaines courses est mémorisé")
	options.setup_world(true, Store.new(directory).values.share_scores)
	_check(share.button_pressed and choices == [false, true], "La relecture du choix ne déclenche aucun nouveau partage")
	tabs.grab_focus()
	_tap(KEY_RIGHT)
	await process_frame
	_check(tabs.current_tab == 1 and requests == [["score", false, false]] and refresh.disabled and message.is_visible_in_tree()
		and message.text.begins_with("Chargement") and not table.visible, "La flèche droite ouvre le classement mondial")
	tabs.current_tab = 0
	tabs.current_tab = 1
	_check(requests.size() == 1, "Une seule lecture à la fois, même en changeant d’onglet")
	options.show_world_scores([])
	_check(not refresh.disabled and not table.visible and message.visible and message.text.begins_with("Aucun"),
		"Le classement vide permet d’actualiser")
	refresh.pressed.emit()
	options.show_world_scores([], "Connexion impossible.")
	_check(requests.size() == 2 and message.text == "Connexion impossible." and not refresh.disabled
		and status.text == "Publication en cours…", "L’erreur de lecture laisse le statut d’envoi intact")
	refresh.pressed.emit()
	var rows := []
	for i in 101:
		rows.append({"name": "ABC", "score": 500 - i, "distance": 307, "coach": "lagon"})
	options.size = Vector2(560, 320)
	options.show_world_scores(rows)
	await process_frame
	await process_frame
	var first := table.get_root().get_first_child()
	_check(table.is_visible_in_tree() and not message.visible and table.get_root().get_child_count() == 100
		and first.get_text(1) == "ABC" and first.get_text(2) == "500 pts" and table.columns == 3
		and table.get_root().get_child(99).get_text(0) == "100",
		"Le top 100 respecte l’ordre reçu et affiche seulement le rang, le joueur et le score")
	_check(options.get_global_rect().encloses(table.get_global_rect()) and table.size.y > 60
		and options.get_global_rect().encloses(status.get_global_rect()) and share.is_visible_in_tree(),
		"La liste et le partage restent visibles dans un petit panneau")
	var resume: TabBar = options.get_node("%ResumeTabs")
	var metric: TabBar = options.get_node("%MetricTabs")
	var legacy: CheckBox = options.get_node("%Legacy")
	_check(options.get_global_rect().encloses(resume.get_global_rect()) and not metric.get_offset_buttons_visible()
		and not tabs.get_offset_buttons_visible(), "Tous les filtres restent lisibles dans un petit panneau")
	legacy.grab_focus()
	_tap(KEY_DOWN)
	_tap(KEY_RIGHT)
	await process_frame
	_check(resume.has_focus() and resume.current_tab == 1 and requests.back() == ["score", false, true],
		"Le clavier permet d’accéder aux courses reprises depuis le filtre des versions")
	legacy.button_pressed = true
	resume.current_tab = 0
	_check(requests.slice(-2) == [["score", true, true], ["score", true, false]],
		"Chaque combinaison de reprise et de version déclenche une requête distincte")
	options.refresh_scores()
	options.show_world_scores(rows)
	options.show_sharing_status("")
	share.button_pressed = false
	_check(table.is_visible_in_tree() and table.get_root().get_child_count() == 10 and table.get_root().get_child(0).get_text(1) == "BUS"
		and not status.visible and not Store.new(directory).values.share_scores and choices == [false, true, false],
		"Une réponse tardive respecte l’onglet local et la désactivation du partage")
	panel.hide()


func _check_coach_styles() -> void:
	var first := DirAccess.create_temp("bs4-alpin-")
	var second := DirAccess.create_temp("bs4-alpin-")
	var directory := first.get_current_dir()
	var path := directory.path_join("cabinet.json")
	for invalid in [null, {}, 1, [], [1, 2], [1, 2, 3, 4], ["4", 1, 3], [3, false, 1],
			[1, 2, 0.4], [-1, 2, 3], [30, 0, 0], [1, 10, 0], [1, 2, 10]]:
		_check(not Store._valid_style(invalid), "Choix hors catalogue refusé")
	Store.write_json(path, {"alpin_style": [29, 9, 9], "coach": "lagon", "future": 42})
	var road := RoadStub.new()
	root.add_child(road)
	var options := Options.instantiate()
	root.add_child(options)
	options.setup(road, directory, Store.new(directory))
	var last := Vector3i(29, 9, 9)
	_check(options.coach_style("alpin") == last and road.styles == [{"alpin": last}]
		and options.coach_style("lagon") == Vector3i.ZERO, "Reprise du premier hangar avant le départ")
	options.set_coach_style("alpin", last)
	options.set_coach("alpin")
	options.switch_profile(Store.new(directory))
	_check(road.styles.size() == 1, "Aucun remontage des mêmes pièces")
	var custom := Vector3i(22, 7, 5)
	options.set_coach_style("lagon", custom)
	var stale := Store.new(directory)
	_check(stale.coach_styles == {"alpin": last, "lagon": custom}
		and not stale.set_coach_style("inconnu", custom)
		and not stale.set_coach_style("lagon", Store.STYLE_COUNTS), "Choix propres à chaque bus disponible")
	options.set_coach_style("alpin", Vector3i.ZERO)
	_check(stale.set_coach_style("ecolier", last)
		and Store.new(directory).coach_styles == {"lagon": custom, "ecolier": last},
		"Une seconde session préserve le retour de L’Alpin aux pièces d’origine")
	options.switch_profile(Store.new(second.get_current_dir(), directory))
	_check(options.coach_styles.is_empty() and road.styles.back().is_empty(),
		"Les choix du premier profil restent séparés des réglages communs")
	options.set_coach_style("lagon", last)
	options.switch_profile(Store.new(directory))
	_check(road.styles.back() == {"lagon": custom, "ecolier": last}, "Toutes les livrées suivent le profil actif")
	options.switch_profile(Store.new(second.get_current_dir(), directory))
	options.coach_styles.clear()
	_check(road.styles.back() == {"lagon": last} and options.coach_style("lagon") == last
		and Store.read_json(path).future == 42, "La copie des styles laisse le profil intact")
	Store.write_json(path, {"coach_styles": {"alpin": [4, -1, 1], "lagon": [5, 6, 7], "bad": [1, 2, 3]}})
	_check(Store.new(directory).coach_styles == {"lagon": Vector3i(5, 6, 7)},
		"Les entrées invalides n’altèrent pas les autres choix")
	var fleet := Store.new(directory)
	for i in Store.COACHES.size():
		var id: String = Store.COACHES[i]
		_check(fleet.set_coach_style(id, Vector3i(i + 1, i % 10, 9 - i % 10)), "Personnalisation de " + id)
	var restored := Store.new(directory)
	_check(not restored.is_coach_unlocked("pompier") and not restored.set_value("coach", "pompier"),
		"La livrée du bus pompier ne donne ni sa clé ni le droit de le conduire")
	_check(restored.coach_styles == fleet.coach_styles and fleet.coach_styles.size() == Store.COACHES.size(),
		"Les dix-neuf bus conservent leurs propres pièces après relecture")
	options.queue_free()
	road.queue_free()


func _check_rankings() -> void:
	var temp := DirAccess.create_temp("bs4-records-")
	var directory := temp.get_current_dir()
	var store := Store.new(directory)
	store.set_value("fullscreen", false)
	for i in 12:
		store.add_score("PTS", i + 1, i + 1, 5)
	store.add_score("DST", 0, 2345, 5)
	store.add_score("MAX", 0, 10, 105)
	store.add_score("WIN", 0, 10, 5, 3723456)
	store.add_score("RUN", 0, 10, 5, 3723455)
	for i in 12:
		store.add_score("TOP", 50 + i, 50 + i, 10)
	for i in 12:
		store.add_score("CHK", 100 + i, 3000 + i, 150, 100000 + i, "lagon", true)
	Store.write_json(directory.path_join("score-checkpoint.json"), {"name": "RET", "score": 200, "distance": 1,
		"version": "0.1.0", "resumed": true})
	Store.write_json(directory.path_join("score-old.json"), {"name": "OLD", "score": 9999, "distance": 1})
	Store.write_json(directory.path_join("score-version.json"), {"name": "VER", "score": 900, "distance": 2,
		"version": "0.1.0", "difficulty": 145, "speedrun": 0})
	var options := Options.instantiate()
	root.add_child(options)
	options.setup(null, directory)
	options.refresh_scores()
	var table: Tree = options.get_node("%Ranking")
	var tabs: TabBar = options.get_node("%MetricTabs")
	var legacy: CheckBox = options.get_node("%Legacy")
	_check(table.columns == 3 and table.get_root().get_child(0).get_text(1) == "TOP"
		and not legacy.button_pressed and tabs.tab_count == 4, "La vue initiale exclut les autres versions")
	for i in 4:
		var row := table.get_root().get_child(i)
		_check((row.get_icon(1) != null) == (i < 3), "Seuls les trois premiers joueurs reçoivent une distinction")
		if i < 3:
			_check(row.get_custom_bg_color(0) == row.get_custom_bg_color(2)
				and row.get_custom_bg_color(0) != table.get_root().get_child(3).get_custom_bg_color(0),
				"Le fond du podium couvre toute la ligne")
	tabs.current_tab = 1
	_check(table.get_root().get_child(0).get_text(1) == "DST", "Un record de distance reste après la sortie du top des scores")
	tabs.current_tab = 2
	_check(table.get_root().get_child(0).get_text(2) == "105 %", "La difficulté n’est pas plafonnée à 100 %")
	tabs.current_tab = 3
	_check(table.get_root().get_child_count() == 2 and table.get_root().get_child(0).get_text(1) == "RUN"
		and table.get_root().get_child(1).get_text(2) == "01:02:03,456", "Chronos de victoire uniquement, du plus court au plus long")
	legacy.button_pressed = true
	_check(table.columns == 4 and table.get_root().get_child_count() == 2, "Un ancien score sans chrono reste hors du speedrun")
	tabs.current_tab = 0
	_check(table.get_root().get_child(0).get_text(3) == "—" and table.get_root().get_child(1).get_text(3) == "0.1.0"
		and table.get_root().get_child(2).get_text(3) == Store.game_version(), "Legacy regroupe les trois générations de fichiers")
	var resume: TabBar = options.get_node("%ResumeTabs")
	resume.current_tab = 1
	_check(table.get_root().get_child(0).get_text(1) == "RET" and table.columns == 4,
		"Les reprises de toutes versions restent indépendantes des scores sans reprise")
	legacy.button_pressed = false
	for i in 4:
		tabs.current_tab = i
		_check(table.get_root().get_child_count() == 10 and table.get_root().get_child(0).get_text(1) == "CHK",
			"Chaque statistique conserve un top 10 distinct pour les reprises")
	_check(options.save_score("NEW", 999, 3000, 5, 0, "alpin", true), "Signature d’une course reprise")
	options.refresh_scores(options.feedback, true)
	_check(resume.current_tab == 1 and table.get_root().get_child(0).get_text(1) == "NEW",
		"Une signature ouvre le tableau de la course terminée")
	options.refresh_scores()
	_check(not legacy.button_pressed and resume.current_tab == 0 and table.columns == 3
		and table.get_root().get_child(0).get_text(1) == "TOP" and table.get_root().get_child_count() == 10,
		"La réouverture retrouve le top 10 sans reprise de la version courante")
	options.queue_free()


func _exercise() -> void:
	_check_coach_styles()
	var temp := DirAccess.create_temp("bs4-cabinet-")
	if not temp:
		printerr("Impossible de créer un stockage de test.")
		quit(1)
		return
	var directory := temp.get_current_dir()
	var road := RoadStub.new()
	root.add_child(road)
	var options = Options.instantiate()
	options.size = Vector2(630, 450)
	root.add_child(options)
	options.setup(road, directory)
	_check(road.detail == 1 and options.sound_enabled, "Moyen et son actif par défaut")
	for i in Store.COACHES.size():
		_check(options.is_coach_unlocked(Store.COACHES[i]) == (i < Store.STARTER_COACH_COUNT),
			"Les quatre premiers bus sont disponibles d'office")
	_check(not options.unlock_coach("inconnu"), "Les bus inconnus ne sont jamais débloqués")
	var settings: Control = options.get_node("SettingsPanel")
	var tabs: TabContainer = options.get_node("%SettingsTabs")
	settings.show()
	await process_frame
	_check_render_scale(options, directory)
	_check_msaa(options)
	_check(tabs.get_tab_count() == 4 and tabs.get_tab_title(0) == "Affichage" and tabs.get_tab_title(1) == "Audio"
		and tabs.get_tab_title(2) == "Accessibilité" and tabs.get_tab_title(3) == "Commandes",
		"Les réglages sont classés par catégorie")
	_check_keyboard(tabs, directory)
	var fps_toggle: CheckButton = options.get_node("%ShowFps")
	_check(not fps_toggle.button_pressed and not options.show_fps, "Compteur de FPS masqué par défaut")
	var fullscreen: CheckButton = options.get_node("%Fullscreen")
	_check(fullscreen.button_pressed, "Plein écran par défaut au premier lancement")
	fullscreen.button_pressed = false
	options.get_node("%Detail").item_selected.emit(2)
	options.get_node("%FPS").item_selected.emit(0)
	fps_toggle.button_pressed = true
	_check(options.show_fps and Engine.max_fps == 30, "Le relevé des FPS conserve la limite de fréquence choisie")
	options.get_node("%Scale").item_selected.emit(Store.SCALES.find(2.0))
	tabs.current_tab = 2
	_check(options.get_node("%ReducedMotion").is_visible_in_tree() and not fullscreen.is_visible_in_tree(),
		"L’onglet Accessibilité présente les animations")
	options.get_node("%ReducedMotion").button_pressed = true
	tabs.current_tab = 1
	var volume: HSlider = options.get_node("%Volume")
	var music_volume: HSlider = options.get_node("%BossMusicVolume")
	var effects_volume: HSlider = options.get_node("%EffectsVolume")
	_check(not options.has_node("%SoundEnabled") and volume.is_visible_in_tree()
		and music_volume.is_visible_in_tree() and effects_volume.is_visible_in_tree()
		and not options.get_node("%ReducedMotion").is_visible_in_tree(), "L’onglet Audio présente les trois volumes")
	_check(volume.value == 60 and music_volume.value == 100 and effects_volume.value == 100, "Mixage par défaut conservé")
	volume.value = 45
	music_volume.value = 25
	effects_volume.value = 70
	var music_bus := AudioServer.get_bus_index(&"BossMusic")
	var effects_bus := AudioServer.get_bus_index(&"SoundEffects")
	_check(music_bus > 0 and effects_bus > 0 and AudioServer.get_bus_send(music_bus) == &"Master"
		and AudioServer.get_bus_send(effects_bus) == &"Master", "Le volume général reçoit musique et effets")
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(music_bus)), 0.25)
		and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(effects_bus)), 0.70), "Gains des catégories indépendants")
	effects_volume.value = 0
	_check(AudioServer.is_bus_mute(effects_bus) and not AudioServer.is_bus_mute(music_bus)
		and options.sound_enabled, "Les effets peuvent être coupés seuls")
	effects_volume.value = 70
	music_volume.value = 0
	_check(AudioServer.is_bus_mute(music_bus) and not AudioServer.is_bus_mute(effects_bus)
		and options.sound_enabled, "La musique peut être coupée seule")
	options.set_coach("lagon")
	options.set_coach(Store.TAXI_REWARD_COACH)
	_check(options.get_coach() == "lagon", "Le cinquième bus reste verrouillé avant la victoire")
	_check(not options.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "La présentation attend la première victoire")
	_check(options.unlock_coach(Store.TAXI_REWARD_COACH), "Première victoire prise en compte")
	_check(not options.unlock_coach(Store.TAXI_REWARD_COACH), "Le même bus n'est débloqué qu'une fois")
	_check(options.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "La première victoire programme la présentation")
	var pending := Store.new(directory)
	_check(pending.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "La présentation attend encore après relance")
	options.acknowledge_coach_reveal(Store.TAXI_REWARD_COACH)
	_check(not pending.is_coach_reveal_pending(Store.TAXI_REWARD_COACH)
		and not Store.new(directory).is_coach_reveal_pending(Store.TAXI_REWARD_COACH),
		"La fin de la présentation est enregistrée dans la progression")
	_check(not options.unlock_coach(Store.TAXI_REWARD_COACH)
		and not options.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "La présentation ne se répète pas")
	options.set_coach(Store.TAXI_REWARD_COACH)
	_check(options.get_coach() == Store.TAXI_REWARD_COACH, "Le bus gagné devient jouable")
	_check(road.detail == 2 and Engine.max_fps == 30 and root.scaling_3d_scale == 2, "Application du rendu")
	_check(root.msaa_3d == Viewport.MSAA_2X and options.graphics_settings().msaaSamples == 2,
		"Changer le détail, la fréquence et la résolution préserve le MSAA choisi")
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.45), "Volume sur le bus audio")
	volume.value = 0
	_check(not options.sound_enabled and AudioServer.is_bus_mute(0), "Le zéro coupe le son")
	effects_volume.value = 80
	_check(AudioServer.is_bus_mute(0), "Ajuster les effets laisse la coupure générale active")
	volume.value = 45
	_check(not AudioServer.is_bus_mute(0) and volume.value == 45 and music_volume.value == 0 and effects_volume.value == 80
		and AudioServer.is_bus_mute(music_bus), "Le volume général revient avec les réglages propres à chaque catégorie")
	settings.hide()
	options.refresh_scores()
	_check(options.get_node("%ScoreMessage").visible, "Indication du classement vide")
	for score in range(12):
		_check(options.save_score("Éto", score, 42.9), "Signature et stockage")
	_check(not options.save_score("A1", 100, 10), "Initiales invalides")
	_check(options.save_score("BUS", 11, 51), "Score à égalité")
	options.refresh_scores()
	var table: Tree = options.get_node("%Ranking")
	var first := table.get_root().get_first_child()
	_check(table.get_root().get_child_count() == 10 and first.get_text(1) == "BUS", "Top 10 départagé par distance")
	_check(first.get_next().get_text(1) == "ETO", "Initiales normalisées")
	await _check_world_scores(options, directory)
	_check_rankings()
	var again := Store.new(directory)
	_check(again.values.msaa == 2, "MSAA explicite conservé après relance")
	for invalid in [-2, 1, 2.5, 16, "4", false]:
		_check(not again.set_value("msaa", invalid) and again.values.msaa == 2, "Rejet d’un niveau de MSAA invalide")
	_check(again.values.show_fps, "Affichage des FPS conservé après relance")
	_check(not again.values.fullscreen, "Mode fenêtré conservé après relance")
	_check(again.values.coach == "imperiale" and again.values.reduced_motion, "Préférences après relance")
	_check(again.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not again.is_coach_unlocked(Store.COACHES[5]), "La victoire ne débloque que le cinquième bus")
	_check(again.values.detail == "high" and again.values.volume == 45 and again.values.sound, "Réglages après relance")
	_check(again.values.boss_music_volume == 0 and again.values.effects_volume == 80, "Volumes des catégories après relance")
	_check(again.top_scores().size() == 10, "Classement après relance")
	var bad := FileAccess.open(directory.path_join("score-broken.json"), FileAccess.WRITE)
	bad.store_string("incomplet")
	bad.close()
	_check(again.top_scores().size() == 10, "Score illisible ignoré")
	var legacy := FileAccess.open(directory.path_join("cabinet.json"), FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"keyboard": {"speed_up:1": KEY_T, "brake:0": KEY_F}}))
	legacy.close()
	var keys: Dictionary = Store.new(directory).values.keyboard
	_check(keys.size() == 2 and keys.get("speed_up:0") == KEY_T and keys.get("brake:0") == KEY_F,
		"L’ancien second raccourci personnalisé est repris sans effacer les autres choix")
	legacy = FileAccess.open(directory.path_join("cabinet.json"), FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"keyboard": {"brake:0": KEY_1}}))
	legacy.close()
	keys = Store.new(directory).values.keyboard
	_check(keys.get("brake:0") == KEY_1 and keys.get("direct_1:0") == KEY_B, "Ancienne touche de frein conservée")
	legacy = FileAccess.open(directory.path_join("cabinet.json"), FileAccess.WRITE)
	legacy.store_string('{"targetFps": 90, "coach": "pompier", "volume": 35, "sound": false}')
	legacy.close()
	var legacy_unlock := FileAccess.open(directory.path_join("unlock-coach-imperiale.json"), FileAccess.WRITE)
	legacy_unlock.store_string('{"coach":"imperiale"}')
	legacy_unlock.close()
	var migrated := Store.new(directory)
	_check(migrated.values.resolutionScale == 1.0, "Rendu natif sans préférence de résolution")
	_check(migrated.values.msaa == Store.MSAA_AUTO, "Les anciennes préférences utilisent le MSAA automatique")
	_check(not migrated.values.show_fps and migrated.values.targetFps == 90, "Anciennes préférences sans compteur de FPS")
	_check(migrated.values.volume == 35 and not migrated.values.sound and migrated.values.boss_music_volume == 100
		and migrated.values.effects_volume == 100, "Les anciens réglages audio gardent leur volume et leur coupure")
	_check(migrated.values.coach == "alpin" and migrated.is_coach_unlocked(Store.TAXI_REWARD_COACH),
		"L'ancien bus verrouillé revient au premier choix et le déblocage est conservé")
	_check(not migrated.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "Un ancien déblocage ne déclenche pas la présentation")
	var alien_unlock := FileAccess.open(directory.path_join("unlock-coach-belvedere.json"), FileAccess.WRITE)
	alien_unlock.store_string('{"coach":"belvedere","reveal_pending":false}')
	alien_unlock.close()
	var alien_progress := Store.new(directory)
	_check(alien_progress.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH)
		and not alien_progress.is_coach_reveal_pending(Store.ALIEN_LEGACY_REWARD_COACH)
		and alien_progress.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and alien_progress.is_coach_reveal_pending(Store.ALIEN_REWARD_COACH)
		and not alien_progress.is_coach_unlocked(Store.SPIDER_REWARD_COACH),
		"Une ancienne victoire contre l’Alien programme uniquement la nouvelle récompense")
	alien_progress.acknowledge_coach_reveal(Store.ALIEN_REWARD_COACH)
	var reloaded_alien_progress := Store.new(directory)
	_check(reloaded_alien_progress.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and not reloaded_alien_progress.is_coach_reveal_pending(Store.ALIEN_REWARD_COACH),
		"La nouvelle récompense n’est présentée qu’une fois après migration")
	var unavailable_directory := directory.path_join("dossier-absent")
	var unavailable := Store.new(unavailable_directory)
	_check(unavailable.add_score("AAA", 20, 18) and unavailable.top_scores().size() == 1, "Classement de session si écriture impossible")
	_check(unavailable.add_score("RES", 40, 20, 5, 0, "lagon", true) and unavailable.top_scores()[0].name == "AAA"
		and unavailable.top_scores("score", false, "", true)[0].name == "RES",
		"Les classements de session restent séparés quand l’écriture est impossible")
	_check(unavailable.unlock_coach(Store.TAXI_REWARD_COACH) and unavailable.is_coach_unlocked(Store.TAXI_REWARD_COACH),
		"Sans stockage, le bus gagné reste disponible en session")
	_check(unavailable.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "La présentation reste disponible en session")
	unavailable.acknowledge_coach_reveal(Store.TAXI_REWARD_COACH)
	_check(not unavailable.is_coach_reveal_pending(Store.TAXI_REWARD_COACH), "Sans stockage, la présentation est marquée vue en session")
	DirAccess.make_dir_recursive_absolute(unavailable_directory)
	var online := Store.new(unavailable_directory)
	for score in range(1, 11):
		online.add_score("BBB", score, score)
	unavailable.add_score("CCC", 0, 0)
	var persistent := Store.new(unavailable_directory).top_scores()
	_check(unavailable.top_scores()[0].score == 20 and persistent.size() == 10
		and persistent.front().score == 10 and persistent.back().score == 1,
		"Le meilleur score provisoire ne supprime pas le dixième score permanent")
	_check(not unavailable.unlock_coach(Store.TAXI_REWARD_COACH)
		and Store.new(unavailable_directory).is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not Store.new(unavailable_directory).is_coach_reveal_pending(Store.TAXI_REWARD_COACH),
		"Une nouvelle victoire réessaye d'enregistrer le déblocage et la présentation terminée")
	options.queue_free()
	road.queue_free()
	await process_frame
	if not failed:
		print("Réglages, volume, flotte et classements local et mondial vérifiés.")
	quit(1 if failed else 0)
