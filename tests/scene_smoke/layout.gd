extends "controls.gd"

const Combo := preload("res://ui/combo.gd")


func _check_buttons(menu: Control, window_size: Vector2i, names: Array) -> void:
	var buttons: Array[Button] = []
	for node_name in names:
		var button: Button = menu.get_node("%" + node_name)
		if button.icon != null:
			_check(button.icon is DPITexture, "L’icône de %s s’adapte à la résolution de l’écran" % node_name)
		var rect := button.get_global_rect()
		_check(button.is_visible_in_tree() and not button.disabled and rect.has_area() and menu.get_global_rect().encloses(rect),
			"%s utilisable dans la fenêtre de %s" % [node_name, window_size])
		_check(not button.text.is_empty() or not button.accessibility_name.is_empty(), "%s a un libellé accessible" % node_name)
		for other in buttons:
			_check(not rect.intersects(other.get_global_rect()), "%s et %s se chevauchent à %s" % [node_name, other.name, window_size])
		buttons.append(button)
	var initial := _tree.root.gui_get_focus_owner()
	var focused := initial
	var visited: Array[Control] = []
	while focused != null and menu.is_ancestor_of(focused) and focused not in visited:
		visited.append(focused)
		_key(KEY_TAB, true)
		_key(KEY_TAB, false)
		focused = _tree.root.gui_get_focus_owner()
	_check(focused == initial, "La tabulation revient au bouton initial à %s" % window_size)
	for button in buttons:
		_check(button in visited, "Tabulation jusqu’à %s à %s" % [button.name, window_size])


func _check_home_controls(menu: Control, window_size: Vector2i) -> void:
	var workshop: Button = menu.get_node("%WorkshopButton")
	for node_name in ["HomeTitle", "Coach", "CoachIndex", "HomeVersion"]:
		var control: Control = menu.get_node("%" + node_name)
		_check(control.is_visible_in_tree() and menu.get_global_rect().encloses(control.get_global_rect()),
			"%s lisible dans la fenêtre de %s" % [node_name, window_size])
		_check(not workshop.get_global_rect().intersects(control.get_global_rect()),
			"Garage laisse %s lisible à %s" % [node_name, window_size])
	var version: Label = menu.get_node("%HomeVersion")
	_check(version.text == "v%s" % ProjectSettings.get_setting("application/config/version"), "Version installée sur l’accueil")
	_check(not version.get_global_rect().intersects(menu.get_node("%Sound").get_global_rect()) and
		not version.get_global_rect().intersects(menu.get_node("%Quit").get_global_rect()),
		"Version lisible à %s" % window_size)
	_check(not menu.has_node("Layout/Footer"), "Accueil sans bandeau de touches à %s" % window_size)
	var primary: Button = menu.get_node("%Primary")
	var more: Button = menu.get_node("%More")
	_check(primary.text == "Jouer en solo" and menu.get_node("%Coop").text == "Jouer à deux" and more.text == "Plus",
		"L’accueil distingue les deux départs et les actions secondaires")
	_check(_tree.root.gui_get_focus_owner() == primary, "Le départ reçoit le focus initial à %s" % window_size)
	var coop := menu.get_node("%Coop") as Button
	var coop_row := coop.get_parent_control()
	var gap := coop_row.position.y - primary.get_parent_control().get_rect().end.y
	_check(coop.size.is_equal_approx(primary.size)
		and menu.get_node("%LoadCoopRun").get_rect().is_equal_approx(menu.get_node("%LoadRun").get_rect()),
		"Les deux départs et leurs disquettes sont alignés à %s" % window_size)
	_check(workshop.position.is_equal_approx(coop_row.position + Vector2(0, coop_row.size.y + gap))
		and workshop.size.is_equal_approx(coop_row.size), "Garage est aligné sous Jouer à deux à %s" % window_size)
	var main := ["Primary", "LoadRun", "Coop", "LoadCoopRun", "WorkshopButton", "Scores", "Settings", "More"]
	var extra := ["MoreBack", "HelpKeys", "Updates", "Benchmark", "Credits", "CinematicButton"]
	var common := ["Guidance", "Previous", "Garage", "Next", "Sound", "Quit"]
	_check_buttons(menu, window_size, main + common)
	var guidance: Button = menu.get_node("%Guidance")
	var inactive := guidance.icon
	_check(guidance.get_global_rect().end.x < menu.get_node("%Previous").global_position.x
		and not guidance.button_pressed, "Antenne à gauche de la sélection du bus à %s" % window_size)
	_click(guidance)
	_check(guidance.button_pressed and guidance.icon != inactive and guidance.icon is DPITexture
		and guidance.accessibility_name == "Guidage activé", "L’antenne change d’état au clic à %s" % window_size)
	_click(guidance)
	_check(not guidance.button_pressed and guidance.icon == inactive, "Le second clic désactive le guidage")
	for node_name in extra:
		_check(not menu.get_node("%" + node_name).is_visible_in_tree(), "%s attend l’ouverture de Plus" % node_name)
	more.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await _tree.process_frame
	for node_name in main:
		_check(not menu.get_node("%" + node_name).is_visible_in_tree(), "Plus masque %s" % node_name)
	_check(menu.get_node("%HomeTitle").is_visible_in_tree() and version.is_visible_in_tree()
		and menu.get_node("%Fleet").is_visible_in_tree(), "Plus conserve le logo, la version et le choix du bus")
	_check_buttons(menu, window_size, extra + common)
	menu.get_node("%MoreBack").pressed.emit()
	await _tree.process_frame
	_check(primary.is_visible_in_tree() and _tree.root.gui_get_focus_owner() == more, "Retour de Plus au bouton d’origine")


func check_resize(menu: Control) -> void:
	_tree.root.mode = Window.MODE_WINDOWED
	var layout := menu.get_node("Layout")
	var panel: Control = menu.get_node("%MenuPanel")
	var pages: Control = panel.get_node("Content/Pages")
	var board: Control = layout.get_node("Board")
	var settings: Button = menu.get_node("%Settings")
	var tabs: TabContainer = menu.get_node("%CabinetOptions/%SettingsTabs")
	var back: Button = menu.get_node("%PanelBack")
	for window_size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720)]:
		_tree.root.size = window_size
		await _tree.process_frame
		var output := _tree.root.get_stretch_transform() * menu.get_global_rect()
		_check(output.is_equal_approx(Rect2(Vector2.ZERO, window_size)), "L’accueil couvre la fenêtre de %s" % window_size)
		var scale := _tree.root.get_stretch_transform().get_scale()
		_check(is_equal_approx(scale.x, scale.y), "Proportions conservées à %s" % window_size)
		var expected_width := menu.size.x if layout.portrait else menu.size.x * 0.31
		_check(absf(board.get_global_rect().size.x - expected_width) <= 1.0, "Largeur du menu à %s" % window_size)
		await _check_home_controls(menu, window_size)
		var settings_position := settings.global_position
		settings.pressed.emit()
		await _tree.process_frame
		_check(board.get_global_rect().position.is_zero_approx(),
			"Le menu reste en haut sans bandeau sous les réglages à %s" % window_size)
		var board_end := board.get_global_rect().end
		var origin := Vector2(0, board_end.y) if layout.portrait else Vector2(board_end.x, 0)
		var end := menu.get_global_rect().end
		_check(panel.is_visible_in_tree() and panel.get_global_rect().is_equal_approx(Rect2(origin, end - origin)),
			"Le panneau occupe toute la zone d’aperçu à %s" % window_size)
		_check(tabs.get_global_rect().is_equal_approx(pages.get_global_rect())
			and tabs.get_current_tab_control().get_global_rect().has_area(),
			"Les onglets et leurs réglages disposent de toute la zone de contenu à %s" % window_size)
		_check(settings.button_pressed and settings.is_visible_in_tree() and not menu.get_node("%Fleet").is_visible_in_tree()
			and menu.get_node("%WorkshopButton").is_visible_in_tree() and settings.global_position.is_equal_approx(settings_position)
			and panel.get_global_rect().encloses(back.get_global_rect()), "La navigation et le retour restent accessibles à %s" % window_size)
		back.pressed.emit()
		_check(not panel.visible and menu.get_node("%Fleet").is_visible_in_tree() and _tree.root.gui_get_focus_owner() == settings,
			"Retour à l’aperçu et au bouton d’origine à %s" % window_size)
		menu.get_node("%Primary").grab_focus()


func check_hud_layout(arcade: Node) -> void:
	var notice: Label = arcade.get_node("%Notice")
	_check(arcade.get_node_or_null("%Pause") == null, "Le HUD de conduite ne comporte pas de bouton Pause")
	var life_panel: Control = arcade.get_node("%Life").get_parent()
	var effect: Label = arcade.get_node("%Effect")
	var combo: Combo = arcade.get_node("%Combo")
	var score: Label = arcade.get_node("%Score")
	var route: Control = arcade.get_node("%Tour").get_parent().get_parent()
	var fire := combo._fire_image
	var combo_before: int = arcade.run.combo_hundredths
	var time_before: float = arcade.run.time
	notice.push_notice(arcade.MESSAGES["spell_rocket"], "spell_rocket")
	arcade._on_event("boost", 100)
	arcade.run.rocket_remaining = 400.0
	var colors: Array[Color] = []
	var previous_length := 0.0
	for hundredths in [105, 200, 300, 400, 500, 600, 700]:
		arcade.run.combo_hundredths = hundredths
		arcade._refresh_hud(arcade.run, 0.0)
		var color: Color = combo._fire_material.get_shader_parameter("flame_color")
		_check(color not in colors, "La traînée change de couleur à %d centièmes" % hundredths)
		colors.append(color)
		var edge: Color = combo._fire_material.get_shader_parameter("flame_edge_color")
		var core: Color = combo._fire_material.get_shader_parameter("flame_core_color")
		var text_color := combo._value.get_theme_color("font_color")
		var flame_light := maxf(core.srgb_to_linear().get_luminance(), color.srgb_to_linear().get_luminance())
		_check(is_equal_approx(text_color.h, color.h) and text_color.srgb_to_linear().get_luminance() > flame_light,
			"Les chiffres sont plus clairs et dans la même teinte à %d centièmes" % hundredths)
		_check(not is_equal_approx(edge.h, color.h) and not is_equal_approx(core.h, color.h),
			"Le dégradé varie la teinte entre les bords et le cœur à %d centièmes" % hundredths)
		var length := fire.scale.x
		_check(length > previous_length if hundredths <= 500 else is_equal_approx(length, previous_length),
			"La traînée s’allonge jusqu’à ×5,0 à %d centièmes" % hundredths)
		previous_length = length
	arcade.run.combo_hundredths = 705
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo._fire_material.get_shader_parameter("flame_color") == colors.back()
		and is_equal_approx(fire.scale.x, previous_length), "Le palier garde sa teinte et sa longueur au gain suivant")
	_check(combo._value.get_parent() == combo and combo._value.scale.x > 1.0
		and combo._value.text == "×7,05" and combo._gain_text == "+0,05",
		"Le multiplicateur et le gain affichent les centièmes")
	for window_size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720)]:
		_tree.root.size = window_size
		await _tree.process_frame
		var hud: Rect2 = arcade.get_node("%HUD").get_global_rect()
		var stats: Rect2 = arcade.get_node("%HUD/Stats").get_global_rect()
		var message := notice.get_global_rect()
		var hearts := life_panel.get_global_rect()
		var speed: Rect2 = arcade.get_node("%Speed").get_global_rect()
		var left: Rect2 = arcade.get_node("%DriverControls/Buttons/Left").get_global_rect()
		_check(notice.is_visible_in_tree() and hud.encloses(message) and is_equal_approx(message.end.x, hud.end.x - 24.0) and
			message.end.y < hud.get_center().y and not message.intersects(stats),
			"Notification en haut à droite à %s" % window_size)
		_check(life_panel.is_visible_in_tree() and hud.encloses(hearts) and is_equal_approx(hearts.end.y, hud.end.y - 22.0) and
			absf(hearts.get_center().x - hud.get_center().x) <= 0.5, "Cœurs centrés en bas à %s" % window_size)
		_check(effect.is_visible_in_tree() and effect.get_global_rect().end.y <= hearts.position.y,
			"Indication de conduite au-dessus des cœurs à %s" % window_size)
		var combo_rect := combo.get_global_rect()
		var route_rect := route.get_global_rect()
		var score_rect := score.get_global_rect()
		var fire_rect := fire.get_global_transform() * fire.get_rect()
		_check(route.is_visible_in_tree() and hud.encloses(route_rect)
			and is_equal_approx(route_rect.end.x, hud.end.x - 24.0)
			and is_equal_approx(route_rect.position.y, hud.position.y + 20.0)
			and route_rect.end.y <= message.position.y,
			"Statut du tour aligné en haut à droite au-dessus de la notification à %s" % window_size)
		_check(combo.is_visible_in_tree() and hud.encloses(combo_rect) and not combo_rect.intersects(speed)
			and is_equal_approx(combo_rect.position.x, score_rect.position.x)
			and combo_rect.position.y >= score_rect.end.y + 8.0
			and not combo_rect.intersects(route_rect),
			"Combo placé sous le score à %s" % window_size)
		_check(fire.visible and hud.encloses(fire_rect) and fire_rect.position.x >= combo_rect.position.x
			and fire_rect.end.x > combo_rect.end.x and fire_rect.position.y >= score_rect.end.y
			and not fire_rect.intersects(route_rect)
			and not fire_rect.intersects(speed) and not fire_rect.intersects(message),
			"La traînée dégage le score et le statut du tour à %s" % window_size)
		_check(hud.encloses(speed) and speed.get_center().x < hud.size.x * 0.25 and
			speed.get_center().y > hud.size.y * 0.75, "Compteur dans le coin inférieur gauche à %s" % window_size)
		_check(not speed.intersects(left) and not speed.intersects(message), "Compteur dégagé à %s" % window_size)
		var fps: Label = arcade.get_node("%FpsCounter")
		var fps_rect := fps.get_global_rect()
		var right: Rect2 = arcade.get_node("%DriverControls/Buttons/Right").get_global_rect()
		_check(fps.is_visible_in_tree() and fps.text.ends_with(" FPS") and hud.encloses(fps_rect) and
			not right.intersects(fps_rect) and not message.intersects(fps_rect), "FPS lisibles hors des commandes à %s" % window_size)
	notice.advance(2.8)
	await _tree.process_frame
	_check(notice.text == "Turbo · +100 pts"
		and is_equal_approx(notice.get_global_rect().end.x, arcade.get_node("%HUD").get_global_rect().end.x - 24.0),
		"Le bonus de points reste aligné à droite après une notification plus longue")
	notice.reset_notices()
	arcade.run.rocket_remaining = 0.0
	arcade.run.combo_hundredths = 730
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo._value.text == "×7,3" and combo._gain_text == "+0,25", "Les gains du même sous-pas s’affichent ensemble")
	var burst_height := fire.scale.y
	arcade.run.time += 0.30
	arcade._refresh_hud(arcade.run, 0.0)
	_check(is_equal_approx(combo._gain_progress, 0.5) and fire.scale.y < burst_height
		and is_equal_approx(fire.scale.x, previous_length),
		"La poussée des flammes retombe avec l’animation du gain")
	arcade.run.time += 0.31
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo._gain_text.is_empty(), "Le gain disparaît à la fin de son animation")
	var reduced_motion: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ReducedMotion")
	var reduced_before := reduced_motion.button_pressed
	reduced_motion.button_pressed = true
	arcade.run.combo_hundredths = 735
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo._gain_text == "+0,05" and combo._value.scale == Vector2.ONE
		and combo._fire_material.get_shader_parameter("trail_time") == 0.0,
		"Les animations réduites gardent le gain et les flammes fixes")
	reduced_motion.button_pressed = reduced_before
	arcade.run.time = time_before
	arcade.run.combo_hundredths = combo_before
	arcade._refresh_hud(arcade.run, 0.0)
	_check(not fire.visible and combo._value.scale == Vector2.ONE, "Le combo retrouve son affichage de départ")


func check_pause_controls(arcade: Node) -> void:
	var menu: Control = arcade.get_node("%Menu")
	var commands: Button = arcade.get_node("%CommandsButton")
	var tabs: TabContainer = arcade.get_node("%CabinetOptions/%SettingsTabs")
	await _tree.process_frame
	_check(menu.get_node("Layout/Board/Card").is_visible_in_tree() and not arcade.get_node("%Fleet").is_visible_in_tree()
		and not arcade.get_node("%WorkshopButton").is_visible_in_tree(), "La carte de pause remplace le sélecteur et le garage")
	_check(arcade.get_node("%Primary").text == "Reprendre" and _tree.root.gui_get_focus_owner() == arcade.get_node("%Primary"),
		"La pause propose de reprendre la partie")
	var original := _tree.root.size
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720), original]:
		_tree.root.size = window_size
		await _tree.process_frame
		_check_buttons(menu, window_size, ["Primary", "SaveRun", "Scores", "Settings", "CommandsButton", "More", "EndRun", "Sound"])
	commands.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await _tree.process_frame
	_check(tabs.is_visible_in_tree() and tabs.get_current_tab_control().name == &"Clavier",
		"Commandes ouvre directement l’onglet Clavier des réglages")
	arcade.get_node("%PanelBack").pressed.emit()
	_check(not tabs.is_visible_in_tree() and _tree.root.gui_get_focus_owner() == commands, "Retour de Clavier à Commandes")
	_more_button(arcade, "Credits")
	_check(not arcade.get_node("%Updates").is_visible_in_tree() and not arcade.get_node("%CinematicButton").is_visible_in_tree(),
		"Les mises à jour et la cinématique restent réservées à l’accueil")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.PAUSED and _tree.root.gui_get_focus_owner() == arcade.get_node("%More"),
		"Échap referme Plus sans reprendre la course")


func check_results(arcade: Node) -> void:
	var menu: Control = arcade.get_node("%Menu")
	var board: Control = menu.get_node("Layout/Board")
	var card: Control = menu.get_node("CareerCard")
	var original := _tree.root.size
	_check(board.get_node("Card").is_visible_in_tree() and not menu.has_node("Layout/Footer")
		and menu.get_node("%Primary").theme_type_variation == &"ExpressPrimary"
		and menu.get_node("%Scores").theme_type_variation == &"ExpressLink",
		"Le bilan utilise la carte et les actions de la pause")
	_check("Difficulté %d %%" % arcade.run.difficulty_percent in menu.get_node("%Summary").text,
		"Le bilan indique la difficulté finale")
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720), original]:
		_tree.root.size = window_size
		await _tree.process_frame
		await _tree.process_frame
		_check_buttons(menu, window_size, ["SaveScore", "Primary", "Home", "CommandsButton", "Settings", "Scores", "More", "Sound"])
		_check(board.get_global_rect().encloses(menu.get_node("%Initials").get_global_rect())
			and card.is_visible_in_tree() and not card.get_global_rect().intersects(board.get_global_rect())
			and not card.get_global_rect().intersects(menu.get_node("%Sound").get_global_rect()),
			"Signature, carrière et son ont chacun leur place à %s" % window_size)
		menu.get_node("%CommandsButton").pressed.emit()
		await _tree.process_frame
		var hints: Control = menu.get_node("%CabinetOptions/%CommandHints")
		_check(hints.is_visible_in_tree() and menu.get_node("%MenuPanel").get_global_rect().encloses(hints.get_global_rect()),
			"Les raccourcis tiennent dans les commandes à %s" % window_size)
		var scroll: ScrollContainer = menu.get_node("%CabinetOptions/%Clavier/Content/Scroll")
		scroll.scroll_vertical = 1000
		menu.get_node("%PanelBack").pressed.emit()
		menu.get_node("%CommandsButton").pressed.emit()
		await _tree.process_frame
		_check(scroll.scroll_vertical == 0, "Les raccourcis réapparaissent en haut des commandes à %s" % window_size)
		menu.get_node("%PanelBack").pressed.emit()
		menu.get_node("%Primary").grab_focus()
	menu.get_node("%Initials").text = "AB"
	_more_button(arcade, "Credits")
	await _tree.process_frame
	_check(not menu.get_node("%Signing").is_visible_in_tree(), "Plus masque la signature avec les actions du bilan")
	_check_buttons(menu, original, ["MoreBack", "Benchmark", "Credits", "Quit", "Sound"])
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.RESULTS and menu.get_node("%More").has_focus()
		and menu.get_node("%Initials").is_visible_in_tree() and menu.get_node("%Initials").text == "AB",
		"Échap referme Plus sans quitter le bilan ni effacer la signature")
