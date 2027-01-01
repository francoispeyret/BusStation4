extends "controls.gd"

const Combo := preload("res://ui/combo.gd")


func _check_buttons(menu: Control, window_size: Vector2i, names: Array, disabled := []) -> void:
	var buttons: Array[Button] = []
	for node_name in names:
		var button: Button = menu.get_node("%" + node_name)
		if button.icon != null:
			_check(button.icon is DPITexture or button.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "L’icône de %s s’adapte à la résolution de l’écran" % node_name)
		var rect := button.get_global_rect()
		_check(button.is_visible_in_tree() and button.disabled == (node_name in disabled)
			and rect.has_area() and menu.get_global_rect().encloses(rect),
			"Visibilité et disponibilité de %s dans la fenêtre de %s" % [node_name, window_size])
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
		_check((button in visited) != button.disabled, "Tabulation pour %s à %s" % [button.name, window_size])


func _check_home_controls(menu: Control, window_size: Vector2i) -> void:
	var home: Button = menu.get_node("%PlayTab")
	_check(home.text.is_empty() and home.icon == preload("res://ui/icons/home.svg") and home.icon is DPITexture
		and home.accessibility_name == "Accueil", "La maison identifie le retour à l’accueil")
	var workshop: Button = menu.get_node("%WorkshopButton")
	var hangar: Button = menu.get_node("%HangarTab")
	for tab: Button in [workshop, hangar, menu.get_node("%Scores"), menu.get_node("%Settings")]:
		_check(tab.icon is DPITexture and tab.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT,
			"Une icône SVG précède le titre de l’onglet %s" % tab.text)
	_check(hangar.text == "Hangar" and not hangar.has_node("Wip"), "Onglet Hangar sans badge")
	_check(menu.get_node("%Cockpit").is_visible_in_tree() and not menu.get_node("%HomeTitle").is_visible_in_tree()
		and not home.is_visible_in_tree() and not menu.get_node("%Scores").is_visible_in_tree(),
		"Accueil dans la cabine sans logo ni bandeau à %s" % window_size)
	for node_name in ["Coach", "CoachIndex", "HomeVersion"]:
		var control: Control = menu.get_node("%" + node_name)
		_check(control.is_visible_in_tree() and menu.get_global_rect().encloses(control.get_global_rect()),
			"%s lisible dans la fenêtre de %s" % [node_name, window_size])
		_check(not workshop.get_global_rect().intersects(control.get_global_rect()),
			"Garage laisse %s lisible à %s" % [node_name, window_size])
	var version: Label = menu.get_node("%HomeVersion")
	_check(version.text == "v%s" % ProjectSettings.get_setting("application/config/version"), "Version installée sur l’accueil")
	_check(not version.get_global_rect().intersects(menu.get_node("%Quit").get_global_rect()),
		"Version lisible à %s" % window_size)
	_check(not menu.has_node("Layout/Footer"), "Accueil sans bandeau de touches à %s" % window_size)
	var primary: Button = menu.get_node("%Primary")
	var more: Button = menu.get_node("%More")
	_check(primary.text == "Jouer en solo" and menu.get_node("%Coop").text == "Jouer en coop" and more.text == "+",
		"L’accueil distingue les deux départs et les actions secondaires")
	_check(_tree.root.gui_get_focus_owner() == primary, "Le départ reçoit le focus initial à %s" % window_size)
	var coop := menu.get_node("%Coop") as Button
	_check(primary.get_theme_stylebox("normal").bg_color == Color("de5100")
		and coop.get_theme_stylebox("normal").bg_color == Color("00b2e8"), "Couleurs des départs solo et coop")
	_check(primary.icon == preload("res://ui/icons/solo.svg") and coop.icon == preload("res://ui/icons/coop.svg"),
		"Un pilote en solo, deux pilotes en coop")
	for action: Button in [primary, coop]:
		for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			_check(action.get_theme_color(item) == Color.WHITE, "%s reste blanc (%s)" % [action.text, item])
	var load_solo: Button = menu.get_node("%LoadRun")
	var load_coop: Button = menu.get_node("%LoadCoopRun")
	_check(coop.get_global_rect().size == primary.get_global_rect().size and coop.position.x == primary.position.x
		and load_solo.get_global_rect().size == load_coop.get_global_rect().size and load_solo.position.x == load_coop.position.x
		and load_solo.position.y == primary.position.y and load_coop.position.y == coop.position.y,
		"Les départs et leurs dossiers sont alignés à %s" % window_size)
	var main := ["Primary", "LoadRun", "Coop", "LoadCoopRun", "WorkshopButton", "HangarTab", "Settings", "More"]
	var extra := ["CinematicButton", "HelpKeys", "Updates", "Credits", "MoreBack"]
	var common := ["Guidance", "Previous", "Garage", "Next", "Quit"]
	var cockpit := ["Cockpit/Ranking", "Cockpit/Objectives", "Cockpit/Pine", "Cockpit/Horn",
		"Cockpit/Speed", "Cockpit/Fuel"]
	_check_buttons(menu, window_size, main + common + cockpit, ["LoadRun", "LoadCoopRun"])
	var guidance: Button = menu.get_node("%Guidance")
	var inactive := guidance.icon
	_check(guidance.get_global_rect().end.y < menu.get_node("%Previous").global_position.y
		and not guidance.button_pressed, "Guidage au-dessus de la sélection du bus à %s" % window_size)
	_click(guidance)
	_check(guidance.button_pressed and guidance.icon != inactive and guidance.icon is DPITexture
		and guidance.accessibility_name == "Guidage activé", "L’antenne change d’état au clic à %s" % window_size)
	_click(guidance)
	_check(not guidance.button_pressed and guidance.icon == inactive, "Le second clic désactive le guidage")
	for node_name in extra:
		_check(not menu.get_node("%" + node_name).is_visible_in_tree(), "%s attend l’ouverture de Plus" % node_name)
	var fixed := {}
	for node_name in common:
		fixed[node_name] = menu.get_node("%" + node_name).get_global_rect()
	var more_rect := more.get_global_rect()
	var top := primary.get_global_rect()
	var back: Button = menu.get_node("%MoreBack")
	more.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await _tree.process_frame
	for node_name in main + ["Benchmark"]:
		_check(not menu.get_node("%" + node_name).is_visible_in_tree(), "Plus masque %s" % node_name)
	_check(menu.get_node("%Cockpit").is_visible_in_tree() and menu.get_node("%Fleet").is_visible_in_tree()
		and version.is_visible_in_tree() and not menu.get_node("%HomeTitle").is_visible_in_tree()
		and not home.is_visible_in_tree() and not menu.get_node("%Scores").is_visible_in_tree(),
		"Plus conserve la cabine sans logo ni bandeau à %s" % window_size)
	_check(menu.get_node("%CinematicButton").has_focus(), "Plus sélectionne la cinématique à %s" % window_size)
	for node_name in common:
		_check(menu.get_node("%" + node_name).get_global_rect().is_equal_approx(fixed[node_name]),
			"Plus conserve la zone de clic de %s à %s" % [node_name, window_size])
	_check(back.get_global_rect().is_equal_approx(more_rect) and more_rect.end.x <= fixed.Quit.position.x,
		"Retour remplace Plus à gauche de Quitter à %s" % window_size)
	var credits: Rect2 = menu.get_node("%Credits").get_global_rect()
	_check(absf(credits.position.x - top.position.x) <= 1.0 and credits.size.x > top.size.x,
		"Crédits s’étend depuis le début de la deuxième rangée à %s" % window_size)
	for row in [["CinematicButton", "HelpKeys", "Updates"], ["Credits", "MoreBack", "Quit"]]:
		var y := top.get_center().y if row[0] == "CinematicButton" else more_rect.get_center().y
		var left := top.position.x - 1.0
		for node_name in row:
			var rect: Rect2 = menu.get_node("%" + node_name).get_global_rect()
			_check(is_equal_approx(rect.get_center().y, y) and rect.position.x >= left,
				"%s est aligné dans sa rangée à %s" % [node_name, window_size])
			left = rect.end.x
	_check_buttons(menu, window_size, extra + common + cockpit)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _tree.process_frame
	_check(primary.is_visible_in_tree() and more.has_focus(), "Échap revient au bouton Plus")
	_click(more)
	_click(back)
	_check(primary.is_visible_in_tree() and more.has_focus() and not back.is_visible_in_tree(),
		"La flèche de retour referme Plus au clic à %s" % window_size)


func check_sheet(menu: Control) -> void:
	await _tree.create_timer(.45).timeout
	var panel: Control = menu.get_node("%MenuPanel")
	var cabin: Control = menu.get_node("%Cockpit")
	var back: Button = menu.get_node("%PanelBack")
	var frame := panel.get_global_rect()
	var support: Control = cabin if menu.home else menu.layout._folder
	var sheet: MeshInstance3D = cabin._parts.RankingSheet if menu.home else support._sheet
	_check(support.is_visible_in_tree() and sheet.is_visible_in_tree()
		and panel.is_visible_in_tree() and frame.has_area() and menu.get_global_rect().encloses(frame)
		and panel.get_global_transform().get_scale().is_equal_approx(support.get_global_transform().get_scale()),
		"La pochette est cadrée à l’échelle de sa feuille à %s" % _tree.root.size)
	_check(back.is_visible_in_tree() and frame.grow(.01).encloses(back.get_global_rect()), "Retour reste dans la pochette")
	for id in ["PlayTab", "WorkshopButton", "HangarTab", "Scores", "Settings", "More", "Fleet", "Quit", "Primary", "MoreBack"]:
		_check(not menu.get_node("%" + id).is_visible_in_tree(), "La pochette masque la commande " + id)


func check_resize(menu: Control) -> void:
	_tree.root.mode = Window.MODE_WINDOWED
	var layout := menu.get_node("Layout")
	var panel: Control = menu.get_node("%MenuPanel")
	var pages: Control = panel.get_node("Content/Pages")
	var board: Control = layout.get_node("Board")
	var settings: Button = menu.get_node("%Settings")
	var tabs: TabContainer = menu.get_node("%CabinetOptions/%SettingsTabs")
	var resolution: OptionButton = menu.get_node("%CabinetOptions/%Scale")
	var back: Button = menu.get_node("%PanelBack")
	var benchmark: Button = menu.get_node("%Benchmark")
	for window_size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720)]:
		_tree.root.size = window_size
		await _tree.create_timer(.30).timeout
		var output := _tree.root.get_stretch_transform() * menu.get_global_rect()
		_check(output.is_equal_approx(Rect2(Vector2.ZERO, window_size)), "L’accueil couvre la fenêtre de %s" % window_size)
		var scale := _tree.root.get_stretch_transform().get_scale()
		_check(is_equal_approx(scale.x, scale.y), "Proportions conservées à %s" % window_size)
		var expected := minf(menu.size.x / 1670.0, menu.size.y / 940.0)
		_check(layout.scale.is_equal_approx(Vector2.ONE * expected), "Cabine cadrée à %s" % window_size)
		_check(menu.get_global_rect().encloses(board.get_global_rect()), "Largeur du menu à %s" % window_size)
		await _check_home_controls(menu, window_size)
		var settings_position := settings.global_position
		settings.pressed.emit()
		await check_sheet(menu)
		_check(not board.visible and layout.scale.is_equal_approx(Vector2.ONE * expected),
			"Les réglages gardent l’échelle du cockpit à %s" % window_size)
		_check(tabs.get_global_rect().is_equal_approx(pages.get_global_rect())
			and tabs.get_current_tab_control().get_global_rect().has_area(),
			"Les onglets et leurs réglages disposent de toute la zone de contenu à %s" % window_size)
		var half := Vector2i(Vector2(window_size) * 0.5)
		_check(resolution.get_item_text(0) == "50 %% · %d×%d" % [half.x, half.y],
			"Les dimensions du rendu 3D suivent la fenêtre de %s" % window_size)
		_check(benchmark.is_visible_in_tree() and not benchmark.disabled
			and panel.get_node("Content/Header").get_global_rect().encloses(benchmark.get_global_rect())
			and not back.get_global_rect().intersects(benchmark.get_global_rect()),
			"Performances et Retour partagent l’en-tête des réglages à %s" % window_size)
		_click(benchmark)
		await check_sheet(menu)
		_check(menu.get_node("%BenchmarkPanel").is_visible_in_tree() and not benchmark.is_visible_in_tree()
			and not tabs.is_visible_in_tree(), "Performances remplace les réglages sur la feuille")
		_click(back)
		await check_sheet(menu)
		_check(tabs.is_visible_in_tree() and benchmark.is_visible_in_tree(), "Retour de Performances aux réglages")
		_click(back)
		_check(not panel.visible and menu.get_node("%Fleet").is_visible_in_tree() and _tree.root.gui_get_focus_owner() == settings
			and settings.global_position.is_equal_approx(settings_position),
			"Retour à l’aperçu et au bouton d’origine à %s" % window_size)
		menu.get_node("%Primary").grab_focus()


func check_hud_layout(arcade: Node) -> void:
	var notice: Label = arcade.get_node("%Notice")
	var life: Control = arcade.get_node("%Life")
	var combo: Combo = arcade.get_node("%Combo")
	var readings := arcade.get_node("%Readings")
	var speed := arcade.get_node("%Speed")
	var combo_before: int = arcade.run.combo_hundredths
	var time_before: float = arcade.run.time
	var metres_before: float = arcade.run.distance
	_check(arcade.get_node_or_null("%Pause") == null and not arcade.get_node("%DriverControls").has_node("Buttons"),
		"La route reste dégagée, sans commandes tactiles")
	var original_speed: float = arcade.run.speed
	arcade.run.speed = 84.0
	arcade.run.distance = 6420.0
	arcade._refresh_hud(arcade.run, 0.0)
	_check("Tour 01 · 6,42 km · Difficulté 5 %" in readings.accessibility_name and speed.accessibility_name == "84 km/h",
		"Tour, distance, difficulté et vitesse réelle dès le départ")
	arcade.run.speed = original_speed
	for sample in [[0, "0", "m"], [999, "999", "m"], [1000, "1,00", "km"], [9999, "9,99", "km"]]:
		arcade.run.distance = sample[0]
		arcade._refresh_hud(arcade.run, 0.0)
		_check(readings.distance == sample[1] and readings.unit == sample[2], "Odomètre à %d mètres" % sample[0])
	arcade.run.distance = metres_before
	notice.push_notice(arcade.MESSAGES["spell_rocket"], "spell_rocket")
	arcade._on_event("boost", 100)
	arcade.run.rocket_remaining = 400.0
	arcade.run.combo_hundredths = 700
	arcade._refresh_hud(arcade.run, 0.0)
	arcade.run.combo_hundredths = 705
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo.accessibility_name == "COMBO ×7,05" and combo._gain_text == "+0,05",
		"Le multiplicateur et le gain affichent les centièmes")
	for window_size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720)]:
		_tree.root.size = window_size
		await _tree.process_frame
		var hud: Rect2 = arcade.get_node("%HUD").get_global_rect()
		var message := notice.get_global_rect()
		var hearts := life.get_global_rect()
		var dial: Rect2 = speed.get_global_rect()
		var combo_rect := combo.get_global_rect()
		_check(notice.is_visible_in_tree() and hud.encloses(message) and not message.intersects(combo_rect)
			and message.end.y < hud.get_center().y, "Annonce en haut, à l’écart du combo à %s" % window_size)
		_check(speed.is_visible_in_tree() and hud.encloses(dial) and dial.end.x < hearts.position.x
			and dial.end.y > hud.end.y * 0.9, "Cadran à gauche des cœurs à %s" % window_size)
		_check(life.is_visible_in_tree() and hud.encloses(hearts) and hearts.end.y > hud.end.y * 0.9
			and hearts.end.x < hud.get_center().x, "Cœurs en bas à gauche à %s" % window_size)
		_check(combo.is_visible_in_tree() and hud.encloses(combo_rect) and combo_rect.position.x > hud.get_center().x
			and combo_rect.position.y > hud.end.y * 0.85, "Combo en bas à droite à %s" % window_size)
		_check(message.position.y > 105.0 * readings.scale.y, "Annonce sous les statistiques à %s" % window_size)
		var fps: Label = arcade.get_node("%FpsCounter")
		_check(fps.is_visible_in_tree() and fps.text.ends_with(" FPS") and hud.encloses(fps.get_global_rect())
			and not fps.get_global_rect().intersects(combo_rect), "FPS à l’écart du combo à %s" % window_size)
	notice.advance(2.8)
	_check(notice.text == "Turbo · +100 pts", "Le bonus suit la notification plus longue")
	notice.reset_notices()
	arcade.run.rocket_remaining = 0.0
	arcade.run.combo_hundredths = 730
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo.accessibility_name == "COMBO ×7,30" and combo._gain_text == "+0,25", "Précision fixe des gains")
	arcade.run.time += 0.30
	arcade._refresh_hud(arcade.run, 0.0)
	_check(is_equal_approx(combo._gain_progress, 0.5), "Le gain s’anime sur six dixièmes de seconde")
	arcade.run.time += 0.31
	arcade._refresh_hud(arcade.run, 0.0)
	_check(combo._gain_text.is_empty(), "Le gain disparaît à la fin de son animation")
	arcade.run.time = time_before
	arcade.run.combo_hundredths = combo_before
	arcade._refresh_hud(arcade.run, 0.0)


func check_pause_controls(arcade: Node) -> void:
	var menu: Control = arcade.get_node("%Menu")
	var help: Button = arcade.get_node("%HelpKeys")
	await _tree.process_frame
	_check(menu.get_node("Layout/Dimmer").is_visible_in_tree() and not arcade.get_node("%Fleet").is_visible_in_tree()
		and not arcade.get_node("%WorkshopButton").is_visible_in_tree(), "La carte de pause remplace le sélecteur et le garage")
	_check(arcade.get_node("%Primary").text == "Reprendre" and _tree.root.gui_get_focus_owner() == arcade.get_node("%Primary"),
		"La pause propose de reprendre la partie")
	for action: Button in [arcade.get_node("%Primary"), arcade.get_node("%Scores"), arcade.get_node("%Settings")]:
		_check(action.icon == null, "La pause conserve %s sans l’icône du menu principal" % action.text)
	var original := _tree.root.size
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720), original]:
		_tree.root.size = window_size
		await _tree.process_frame
		_check_buttons(menu, window_size, ["Primary", "Settings", "HelpKeys", "EndRun", "Quit"])
		for id in ["Scores", "Credits", "CommandsButton", "More"]:
			_check(not menu.get_node("%" + id).is_visible_in_tree(), "%s est retiré de la pause" % id)
	help.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await check_sheet(menu)
	_check(arcade.get_node("%Guide").is_visible_in_tree(), "Aide ouvre le guide depuis la pause")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.PAUSED and help.has_focus(), "Échap revient à Aide sans reprendre la course")


func check_results(arcade: Node) -> void:
	var menu: Control = arcade.get_node("%Menu")
	var board: Control = menu.get_node("Layout/Board")
	var card: Control = menu.get_node("CareerCard")
	var original := _tree.root.size
	_check(menu.get_node("Layout/Dimmer").is_visible_in_tree() and not menu.has_node("Layout/Footer")
		and menu.get_node("%Primary").get_theme_font("font").base_font.resource_path.ends_with("Quicksand.ttf")
		and menu.get_node("%Scores").is_visible_in_tree(),
		"Le bilan utilise la carte et les actions de la pause")
	_check("Difficulté %d %%" % arcade.run.difficulty_percent in menu.get_node("%Summary").text,
		"Le bilan indique la difficulté finale")
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720), original]:
		_tree.root.size = window_size
		await _tree.process_frame
		await _tree.process_frame
		_check_buttons(menu, window_size, ["SaveScore", "Primary", "Home", "CommandsButton", "Settings", "Scores", "More"])
		_check(board.get_global_rect().encloses(menu.get_node("%Initials").get_global_rect())
			and card.is_visible_in_tree() and not card.get_global_rect().intersects(board.get_global_rect())
			and menu.get_global_rect().encloses(card.get_global_rect()),
			"Signature et carrière ont chacune leur place à %s" % window_size)
		menu.get_node("%CommandsButton").pressed.emit()
		await check_sheet(menu)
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
	menu.get_node("%Settings").pressed.emit()
	await check_sheet(menu)
	_check(menu.get_node("%Benchmark").is_visible_in_tree(), "Performances reste disponible dans les réglages du bilan")
	menu.get_node("%PanelBack").pressed.emit()
	menu.get_node("%Initials").text = "AB"
	_more_button(arcade, "Credits")
	await _tree.process_frame
	_check(not menu.get_node("%Signing").is_visible_in_tree(), "Plus masque la signature avec les actions du bilan")
	_check(not menu.get_node("%Benchmark").is_visible_in_tree(), "Plus ne propose pas Performances au bilan")
	_check_buttons(menu, original, ["MoreBack", "Credits", "Quit"])
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.RESULTS and menu.get_node("%More").has_focus()
		and menu.get_node("%Initials").is_visible_in_tree() and menu.get_node("%Initials").text == "AB",
		"Échap referme Plus sans quitter le bilan ni effacer la signature")
