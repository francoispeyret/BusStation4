extends SceneTree
## Parcourt l'arcade avec une manette simulée sur un port secondaire.

const Run := preload("res://arcade/run.gd")
const CoopSession := preload("res://arcade/coop_session.gd")
const DEVICE := 3
const FRAME := 1.0 / 60.0

var failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr("ÉCHEC — " + message)
		failed = true


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = DEVICE
		event.button_index = button
		event.pressed = pressed
		_send(event)


func _axis(axis: JoyAxis, value: float, device := DEVICE) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	_send(event)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		_send(event)


func _check_focus_shapes(container: Node) -> void:
	for button: Button in container.find_children("*", "Button", true, false):
		if button.focus_mode == Control.FOCUS_NONE:
			continue
		var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
		if not focus:
			continue # Les cartes de talent indiquent la sélection dans le fond.
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			if not button.has_theme_stylebox(state):
				continue
			var fill := button.get_theme_stylebox(state) as StyleBoxFlat
			if not fill or not fill.draw_center or fill.bg_color.a == 0.0:
				continue
			for corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]:
				_check(focus.get_corner_radius(corner) == fill.get_corner_radius(corner) + roundi(focus.expand_margin_left),
					"Le focus doit épouser le bouton %s (%s, coin %d)" % [button.name, state, corner])


func _check_checkpoints(arcade: Node) -> void:
	var solo: Button = arcade.get_node("%LoadRun")
	var coop: Button = arcade.get_node("%LoadCoopRun")
	var primary: Button = arcade.get_node("%Primary")
	var team: Button = arcade.get_node("%Coop")
	_check(solo.disabled and coop.disabled, "Un profil neuf ne propose aucune reprise")
	for laps: Vector2i in [Vector2i.ZERO, Vector2i(0, 20), Vector2i(10, 0), Vector2i(10, 20)]:
		arcade.garage.set_checkpoints(laps.x, laps.y)
		arcade.garage.update_action()
		primary.grab_focus()
		_tap(JOY_BUTTON_DPAD_RIGHT)
		_check(solo.has_focus() if laps.x > 0 else arcade.get_node("%WorkshopButton").has_focus(),
			"La croix saute la reprise solo uniquement si elle est indisponible")
		_tap(JOY_BUTTON_DPAD_LEFT)
		_check(primary.has_focus(), "La croix revient à Jouer en solo")
		team.grab_focus()
		_tap(JOY_BUTTON_DPAD_RIGHT)
		_check(coop.has_focus() if laps.y > 0 else arcade.get_node("%HangarTab").has_focus(),
			"La croix saute la reprise coop uniquement si elle est indisponible")
		_tap(JOY_BUTTON_DPAD_LEFT)
		_check(team.has_focus(), "La croix revient à Jouer en coop")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_DPAD_UP)
	_check(solo.has_focus(), "Les deux points de reprise sont voisins")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(coop.has_focus(), "La croix descend sur la reprise coop")
	_tap(JOY_BUTTON_DPAD_LEFT)
	arcade.garage.set_checkpoints(0, 0)
	arcade.garage.update_action()


func _check_menus(arcade: Node) -> void:
	var primary: Button = arcade.get_node("%Primary")
	var coop: Button = arcade.get_node("%Coop")
	var workshop: Button = arcade.get_node("%WorkshopButton")
	var scores: Button = arcade.get_node("%Cockpit/Ranking")
	var settings_button: Button = arcade.get_node("%Settings")
	var settings: Control = arcade.get_node("%CabinetOptions/SettingsPanel")
	var benchmark: Button = arcade.get_node("%Benchmark")
	var tabs: TabContainer = arcade.get_node("%CabinetOptions/%SettingsTabs")
	var detail: OptionButton = arcade.get_node("%CabinetOptions/%Detail")
	var frame_rate: OptionButton = arcade.get_node("%CabinetOptions/%FPS")
	var popup := frame_rate.get_popup()
	var original_rect := primary.get_global_rect()
	_check_focus_shapes(arcade)
	_check(root.gui_get_focus_owner() == primary, "Départ sélectionné à l’accueil")
	_check(arcade.gamepad_ui.confirm_glyph() == "", "Aucun pictogramme manette au démarrage")

	_axis(JOY_AXIS_LEFT_Y, 0.05)
	_check(root.gui_get_focus_owner() == primary and arcade.gamepad_ui.confirm_glyph() == "",
		"La dérive du stick conserve le mode bureau et son focus")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == coop, "La croix descend de Jouer en solo à Jouer en coop")
	_check(arcade.gamepad_ui.confirm_glyph() == "A", "La première action allume l’indicateur A")
	_check(not arcade.get_node("%CabinetOptions/%CommandHints").is_visible_in_tree(),
		"Le passage à la manette conserve l’accueil sans bandeau de touches")
	_check_checkpoints(arcade)
	_tap(JOY_BUTTON_A)
	_check(arcade.coop.menu.visible, "A ouvre les modes coop")
	_check_focus_shapes(arcade.coop.menu)
	_tap(JOY_BUTTON_B)
	_check(not arcade.coop.menu.visible and root.gui_get_focus_owner() == primary,
		"B revient à l’accueil depuis les modes coop")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(root.gui_get_focus_owner() == scores, "La croix rejoint Classement sous le pare-soleil")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(arcade.get_node("%Cockpit/Objectives").has_focus(), "La croix rejoint Objectifs")
	primary.grab_focus()
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(workshop.has_focus(), "La croix rejoint Garage sur le tableau de bord")
	_tap(JOY_BUTTON_DPAD_DOWN)
	var hangar: Button = arcade.get_node("%HangarTab")
	_check(hangar.has_focus(), "La croix rejoint Hangar")
	_tap(JOY_BUTTON_A)
	arcade._travel.seek(1.0)
	var panel: Control = arcade._hangar_menu
	_check(panel.actions[0].has_focus(), "Peinture reçoit la manette à l’arrivée au hangar")
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_A)
	_check(panel.book.is_visible_in_tree() and panel.book.tabs[1].has_focus(), "Haut puis A ouvre le dossier des pouvoirs")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(panel.book.tier == 3 and panel.book.pages[3] == 1, "RB tourne la page des pouvoirs épiques")
	if panel.book._turn:
		panel.book._turn.custom_step(1.0)
	_tap(JOY_BUTTON_B)
	_check(panel.powers.has_focus(), "B referme le dossier sur le tableau des pouvoirs")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(panel.actions[0].has_focus(), "Bas rejoint la pile de peinture")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_check(arcade.get_node("%CabinetOptions").coach_style("alpin").x == 1, "La croix et A choisissent une teinte")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(panel.samples[0].has_node("GamepadPrompt"), "La manette indique la teinte visée")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(panel.actions[0].has_node("GamepadPrompt"), "L’indicateur revient sur Peinture")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(panel.rack.hooks[0].has_focus(), "La croix rejoint la première clé")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(panel.rack.page == 2, "Les flèches du tableau changent de série de clés à la manette")
	_tap(JOY_BUTTON_B)
	arcade._travel.seek(1.0)
	_check(arcade.screen == arcade.Screen.HOME, "B referme le hangar")
	hangar.grab_focus()
	_tap(JOY_BUTTON_DPAD_UP)
	_axis(JOY_AXIS_LEFT_X, 0.8)
	_check(root.gui_get_focus_owner() == settings_button, "Le stick passe de Garage à Réglages")
	_axis(JOY_AXIS_LEFT_X, 0.84)
	_check(root.gui_get_focus_owner() == settings_button, "Le stick maintenu ne répète pas à chaque événement")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await process_frame
	_check(settings_button.has_node("GamepadPrompt"), "Le bouton sélectionné affiche le focus et la validation manette")
	_check(primary.get_global_rect() == original_rect, "L’indicateur de manette laisse la mise en page en place")
	_tap(JOY_BUTTON_A)
	await create_timer(.45).timeout
	_check(settings.is_visible_in_tree() and root.gui_get_focus_owner() == tabs.get_tab_bar()
		and not settings_button.is_visible_in_tree() and arcade.get_node("%PanelBack").is_visible_in_tree(),
		"A ouvre les réglages sur la feuille et cible les onglets")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(benchmark.has_focus(), "La croix remonte des onglets à Performances")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(tabs.get_tab_bar().has_focus(), "La croix revient de Performances aux onglets")

	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(tabs.current_tab == 1 and arcade.get_node("%CabinetOptions/%Volume").is_visible_in_tree(),
		"La croix ouvre les réglages du son")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(tabs.current_tab == 2 and arcade.get_node("%CabinetOptions/%ReducedMotion").is_visible_in_tree(),
		"La croix ouvre les réglages d’accessibilité")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_tap(JOY_BUTTON_DPAD_LEFT)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == detail, "La croix descend des onglets au premier réglage d’affichage")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(popup.visible, "La croix et A ouvrent la liste de fréquences d’image")
	var selected := frame_rate.selected
	_tap(JOY_BUTTON_DPAD_UP if selected > 0 else JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(settings.visible and not popup.visible and frame_rate.selected != selected, "La croix et A changent la valeur dans la liste")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(settings.visible and not popup.visible, "B ferme la liste au premier plan")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(not settings.visible and root.gui_get_focus_owner() == settings_button, "B rend le focus au bouton Réglages")

	var more: Button = arcade.get_node("%More")
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == more and arcade.gamepad_ui.confirm_glyph() == "",
		"La tabulation reprend la navigation du bureau")
	_check(not settings_button.has_node("GamepadPrompt"), "Le focus du bureau reprend son style d’origine")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(arcade.get_node("%CinematicButton").has_focus() and arcade.get_node("%Cockpit").is_visible_in_tree()
		and not more.is_visible_in_tree() and not primary.is_visible_in_tree() and not benchmark.is_visible_in_tree(),
		"A ouvre Plus dans la cabine et sélectionne Cinématique")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(arcade.get_node("%Credits").has_focus(), "La croix descend de la cinématique aux crédits")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(arcade.get_node("%CinematicButton").has_focus(), "La croix remonte des crédits à la cinématique")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(arcade.get_node("%HelpKeys").has_focus(), "La croix rejoint l’aide")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(arcade.get_node("%Credits").has_focus(), "L’aide descend aussi vers la touche élargie des crédits")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(arcade.get_node("%MoreBack").has_focus(), "La flèche de retour suit Crédits")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(arcade.get_node("%Quit").has_focus(), "La croix passe de Retour à Quitter")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(arcade.get_node("%Updates").has_focus(), "La croix remonte de Quitter à Mises à jour")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(more.has_focus() and not arcade.get_node("%MoreBack").is_visible_in_tree()
		and not arcade.get_node("%Credits").is_visible_in_tree(),
		"B ferme les commandes secondaires et revient à Plus")
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(workshop.has_focus(), "La croix revient de Plus à Garage par Réglages")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(arcade.screen == arcade.Screen.WORKSHOP, "A ouvre l’atelier")
	arcade._travel.seek(1.0)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(arcade._workshop != null and arcade._workshop._focus == 3, "La croix passe des pneus au compresseur")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(arcade._workshop._focus == 1, "La croix passe du compresseur au moteur")
	_tap(JOY_BUTTON_A)
	var talents := arcade._workshop.get_node("Talents") as Control
	_check(talents.visible and talents.get_node("Talent0").has_focus(), "A ouvre directement les talents")
	_check_focus_shapes(arcade._workshop)
	_tap(JOY_BUTTON_B)
	_check(not talents.visible and arcade.screen == arcade.Screen.WORKSHOP, "B revient au garage")
	_tap(JOY_BUTTON_DPAD_UP)
	await process_frame
	_check(arcade.menu_layout.previous_station.has_focus(), "Haut rejoint le retour au cockpit")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(arcade.menu_layout.next_station.has_focus(), "Droite rejoint la flèche vers le hangar")
	_tap(JOY_BUTTON_A)
	arcade._travel.seek(1.0)
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(arcade.screen == arcade.Screen.HANGAR and arcade.menu_layout.previous_station.has_focus(),
		"La croix passe de la peinture à la flèche du garage")
	_tap(JOY_BUTTON_A)
	arcade._travel.seek(1.0)
	_check(arcade.screen == arcade.Screen.WORKSHOP, "La flèche du hangar revient au garage")
	_tap(JOY_BUTTON_B)
	await process_frame
	arcade._travel.seek(1.0)
	_check(arcade.screen == arcade.Screen.HOME and primary.has_focus(), "B revient à Jouer")
	scores.grab_focus()
	_key(KEY_ENTER)
	var visor := arcade.get_node("%Cockpit/Visor")
	_check(visor.is_visible_in_tree() and visor.get_node("Local").has_focus(), "Classement déroule les scores locaux")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(visor.get_node("Details").has_focus(), "Détails propose le classement complet")
	_key(KEY_ENTER)
	var scores_panel: Control = arcade.get_node("%CabinetOptions/ScoresPanel")
	_check(scores_panel.visible, "Entrée valide encore au clavier")
	await process_frame
	var scope: TabBar = scores_panel.get_node("%ScoreTabs")
	var metric: TabBar = scores_panel.get_node("%MetricTabs")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(scope.current_tab == 1, "La croix passe du local au mondial")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(metric.has_focus() and metric.current_tab == 1, "La croix rejoint et change la statistique")
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_check(scores_panel.get_node("%Legacy").button_pressed, "La manette permet d’afficher toutes les versions")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(not scores_panel.visible and root.gui_get_focus_owner() == scores, "Le retour manette fonctionne après une validation au clavier")
	_tap(JOY_BUTTON_DPAD_DOWN)
	var guidance: Button = arcade.get_node("%Guidance")
	_check(guidance.has_focus() and not guidance.button_pressed, "La croix rejoint le guidage au-dessus du sélecteur")
	_tap(JOY_BUTTON_A)
	_check(guidance.button_pressed and arcade.get_node("%CabinetOptions").guidance_enabled,
		"A active le guidage sans lancer la course")
	_tap(JOY_BUTTON_A)
	_check(not guidance.button_pressed, "A permet de revenir à la conduite manuelle")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == arcade.get_node("%Garage"), "La croix rejoint la fiche du bus entre les deux flèches")
	_tap(JOY_BUTTON_A)
	await process_frame
	_check(arcade.get_node("%HomeFleet").is_visible_in_tree(), "A affiche les vignettes du catalogue")
	_check_focus_shapes(arcade.get_node("%HomeFleet"))
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(root.gui_get_focus_owner() == arcade.get_node("%Garage"), "B rend le focus à la fiche du bus")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(root.gui_get_focus_owner() == arcade.get_node("%Next"), "La croix rejoint le sélecteur du garage")
	var mouse := InputEventMouseMotion.new()
	mouse.position = Vector2(200, 180)
	mouse.relative = Vector2(18, -5)
	mouse.screen_relative = mouse.relative
	_send(mouse)
	_check(arcade.gamepad_ui.confirm_glyph() == "", "Le mouvement de la souris rétablit aussi le mode bureau")


func _check_driving(arcade: Node) -> void:
	var controls = arcade.get_node("%DriverControls")
	var run: Run = arcade.run
	arcade.get_node("%CabinetOptions/%ReducedMotion").button_pressed = true
	arcade.get_node("%Primary").grab_focus()
	_tap(JOY_BUTTON_A)
	_check(arcade.screen == arcade.Screen.DRIVING and run.phase == "driving", "A lance la conduite")
	_tap(JOY_BUTTON_START)
	_check(arcade.screen == arcade.Screen.PAUSED and root.gui_get_focus_owner() == arcade.get_node("%Primary"),
		"Start ouvre la pause et sélectionne Reprendre")
	_check_focus_shapes(arcade.get_node("%Menu"))
	for id in ["Settings", "HelpKeys", "EndRun", "Quit"]:
		_tap(JOY_BUTTON_DPAD_DOWN)
		_check(arcade.get_node("%" + id).has_focus(), "La croix rejoint %s en pause" % id)
	_tap(JOY_BUTTON_START)
	_check(arcade.screen == arcade.Screen.DRIVING, "Start reprend la course")
	for direction in [-1, 1]:
		_tap(JOY_BUTTON_LEFT_SHOULDER if direction < 0 else JOY_BUTTON_RIGHT_SHOULDER)
		for tick in roundi(Run.DODGE_SECONDS / FRAME):
			arcade._physics_process(FRAME)
		_check(is_equal_approx(run.lane_x, -0.5 if direction < 0 else 0.0) and not run.dodging,
			"L1 puis R1 déplacent le bus de 0,5 voie sans talent et le ramènent au centre.")

	var initial_speed := run.target_speed
	_axis(JOY_AXIS_LEFT_X, -0.6)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.65)
	var steering: float = controls.steering()
	var advance: float = controls.depth_input()
	_check(steering > -1.0 and steering < 0.0 and advance > 0.0 and advance < 1.0, "Stick et gâchette analogiques")
	var initial_heading := run.world_heading
	for tick in 24:
		arcade._physics_process(FRAME)
	_check(run.depth_offset == Run.SOLO_DEPTH_OFFSET and run.target_speed > initial_speed and run.world_heading < initial_heading,
		"Le stick braque le bus pendant que la gâchette augmente la consigne en solo")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_LEFT_Y, -0.7)
	_check(controls.depth_input() > 0.0, "Le stick gauche commande aussi la profondeur")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.6)
	var retreat: float = controls.depth_input()
	_check(retreat < 0.0 and retreat > -1.0 and not controls.braking(), "L2 commande le placement vers l’arrière")
	_check(controls.consume_stop_request(), "Un nouvel appui sur L2 demande la desserte")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.75)
	_check(not controls.consume_stop_request(), "Maintenir L2 ne demande pas un deuxième arrêt")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.6)
	_check(controls.consume_stop_request(), "Relâcher puis réappuyer sur L2 redemande la desserte")
	var target := run.target_speed
	for tick in 48:
		if run.depth_offset == 0.0:
			break
		arcade._physics_process(FRAME)
	arcade._physics_process(FRAME)
	_check(run.depth_offset == 0.0 and run.target_speed < target, "L2 réduit la consigne en butée arrière")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_check(is_zero_approx(controls.steering()) and is_zero_approx(controls.depth_input()), "Le relâchement recentre les commandes")


func _check_signing(arcade: Node) -> void:
	arcade._results()
	await process_frame
	_check_focus_shapes(arcade.get_node("%Menu"))
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(arcade.get_node("%CommandsButton").has_focus(), "La croix rejoint les commandes du bilan")
	_tap(JOY_BUTTON_A)
	await process_frame
	var dodge := arcade.get_node("%CabinetOptions/%CommandHints/Dodge")
	_check(dodge.is_visible_in_tree() and dodge.get_node("Key1").text == "LB" and dodge.get_node("Key2").text == "RB",
		"Les commandes du bilan affichent les touches d’esquive de la manette.")
	_tap(JOY_BUTTON_B)
	await process_frame
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_UP)
	_check(arcade.get_node("%Primary").has_focus(), "La croix revient à Rejouer")
	var initials: LineEdit = arcade.get_node("%Initials")
	var sign_button: Button = arcade.get_node("%SaveScore")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(root.gui_get_focus_owner() == initials, "La croix rejoint les initiales après une course")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_A)
	_check(initials.text == "BBA" and root.gui_get_focus_owner() == sign_button,
		"Les initiales se composent à la croix avant la confirmation")
	_tap(JOY_BUTTON_A)
	_check(arcade.saved and arcade.get_node("%CabinetOptions/ScoresPanel").visible, "La manette peut signer et ouvrir le classement")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(not arcade.get_node("%CabinetOptions/ScoresPanel").visible and root.gui_get_focus_owner() == arcade.get_node("%Primary"),
		"Fermer le classement après la signature revient au bouton Rejouer")


func _check_coop_driving(arcade: Node) -> void:
	arcade._home()
	arcade._open_coop()
	arcade.coop.select_mode(CoopSession.GAMEPADS)
	# Les événements injectés ne créent pas de périphériques SDL.
	arcade.coop.pads.assign([DEVICE, DEVICE + 1])
	arcade.coop.update_pads()
	var session: CoopSession = arcade.coop.session
	for player in 2:
		session.confirm_coach(player)
		session.set_ready(player, true)
	if session.race == null:
		_check(false, "Deux manettes et deux joueurs prêts lancent la course")
		return
	var p1: Run = session.race.players[0]
	var p2: Run = session.race.players[1]
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	arcade._physics_process(FRAME)
	_check(p1.dodging and not p2.dodging, "R1 ne fait déraper que le bus de la manette attribuée.")
	for frame in roundi(Run.DODGE_SECONDS / FRAME):
		arcade._physics_process(FRAME)
	var before := Vector2(p1.lane_x, p2.lane_x)
	_axis(JOY_AXIS_LEFT_X, -0.65)
	_axis(JOY_AXIS_LEFT_X, 0.65, DEVICE + 1)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.75, DEVICE + 1)
	for frame in 40:
		arcade._physics_process(FRAME)
	_check(p1.lane_x < before.x and p2.lane_x > before.y, "Les deux sticks pilotent chacun leur bus")
	_check(p1.speed == p2.speed and p1.target_speed < Run.INITIAL_TARGET_SPEED,
		"La gâchette de la seconde manette ralentit les deux bus")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_X, 0.0, DEVICE + 1)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0, DEVICE + 1)
	_tap(JOY_BUTTON_START)
	arcade.get_node("%Settings").pressed.emit()
	_check(session.paused and arcade.get_node("%CabinetOptions/SettingsPanel").is_visible_in_tree()
		and not arcade.get_node("%Benchmark").is_visible_in_tree(), "Les réglages en coop excluent le test de performances")
	_tap(JOY_BUTTON_B)
	arcade._home()


func _test() -> void:
	var arcade := preload("res://arcade.tscn").instantiate()
	var temp := OS.get_temp_dir().path_join("bs4-gamepad-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade.storage_dir = temp
	root.add_child(arcade)
	await process_frame
	arcade.set_physics_process(false)
	var gamepad_script: GDScript = arcade.gamepad_ui.get_script()
	_check(gamepad_script.is_playstation("DualSense Wireless Controller", "", {}), "DualSense reconnue par son nom")
	_check(gamepad_script.is_playstation("Wireless Controller", "", {"vendor_id": 0x054c}), "Manette Sony reconnue par son identifiant")
	_check(not gamepad_script.is_playstation("Xbox Wireless Controller", "", {"vendor_id": 0x045e}), "Xbox garde l’indicateur A")
	await _check_menus(arcade)
	_check_driving(arcade)
	await _check_signing(arcade)
	_check_coop_driving(arcade)
	arcade.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	if not failed:
		print("Manette vérifiée dans les menus, les réglages, la pause et la conduite.")
	quit(1 if failed else 0)
