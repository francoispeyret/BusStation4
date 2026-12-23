extends SceneTree
## Parcourt les commandes de la scène depuis l'accueil, en mode headless.

const Store := preload("res://ui/cabinet_store.gd")
const CoachStage := preload("res://view/coach_stage.gd")
const Combo := preload("res://ui/combo.gd")
const Run := preload("res://arcade/run.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const Spider := preload("res://arcade/bosses/spider.gd")

var failed := false

class TestUpdater extends Node:
	signal changed
	var state := "idle"
	var message := "Mise à jour précédente terminée."
	var progress := -1.0
	var release_version := "1.12.0"
	var directory := ""

	func initialize(path: String) -> void:
		directory = path

	func check_for_update() -> void:
		state = "checking"
		message = "Recherche en cours…"
		changed.emit()

	func install_update() -> void:
		state = "downloading"
		message = "Téléchargement en cours…"
		progress = 0.6
		changed.emit()

	func cancel() -> void:
		state = "available" if state == "downloading" else "idle"
		message = "Opération annulée."
		changed.emit()

func _initialize() -> void:
	_check_scene.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		printerr("ÉCHEC — " + label)
		failed = true

func _key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _click(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = center
		root.push_input(event, true)

func _more_button(arcade: Node, node_name: String) -> Button:
	if not arcade.get_node("%MoreBack").is_visible_in_tree():
		var more: Button = arcade.get_node("%More")
		_check(more.is_visible_in_tree() and not more.disabled, "Plus est accessible avant %s" % node_name)
		more.pressed.emit()
	var button: Button = arcade.get_node("%" + node_name)
	_check(button.is_visible_in_tree() and not button.disabled, "%s est accessible dans Plus" % node_name)
	return button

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
	var initial := root.gui_get_focus_owner()
	var focused := initial
	var visited: Array[Control] = []
	while focused != null and menu.is_ancestor_of(focused) and focused not in visited:
		visited.append(focused)
		_key(KEY_TAB, true)
		_key(KEY_TAB, false)
		focused = root.gui_get_focus_owner()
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
	_check(root.gui_get_focus_owner() == primary, "Le départ reçoit le focus initial à %s" % window_size)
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
	await process_frame
	for node_name in main:
		_check(not menu.get_node("%" + node_name).is_visible_in_tree(), "Plus masque %s" % node_name)
	_check(menu.get_node("%HomeTitle").is_visible_in_tree() and version.is_visible_in_tree()
		and menu.get_node("%Fleet").is_visible_in_tree(), "Plus conserve le logo, la version et le choix du bus")
	_check_buttons(menu, window_size, extra + common)
	menu.get_node("%MoreBack").pressed.emit()
	await process_frame
	_check(primary.is_visible_in_tree() and root.gui_get_focus_owner() == more, "Retour de Plus au bouton d’origine")

func _check_resize(menu: Control) -> void:
	root.mode = Window.MODE_WINDOWED
	var layout := menu.get_node("Layout")
	var panel: Control = menu.get_node("%MenuPanel")
	var pages: Control = panel.get_node("Content/Pages")
	var board: Control = layout.get_node("Board")
	var settings: Button = menu.get_node("%Settings")
	var tabs: TabContainer = menu.get_node("%CabinetOptions/%SettingsTabs")
	var back: Button = menu.get_node("%PanelBack")
	for window_size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720)]:
		root.size = window_size
		await process_frame
		var output := root.get_stretch_transform() * menu.get_global_rect()
		_check(output.is_equal_approx(Rect2(Vector2.ZERO, window_size)), "L’accueil couvre la fenêtre de %s" % window_size)
		var scale := root.get_stretch_transform().get_scale()
		_check(is_equal_approx(scale.x, scale.y), "Proportions conservées à %s" % window_size)
		var expected_width := menu.size.x if layout.portrait else menu.size.x * 0.31
		_check(absf(board.get_global_rect().size.x - expected_width) <= 1.0, "Largeur du menu à %s" % window_size)
		await _check_home_controls(menu, window_size)
		var settings_position := settings.global_position
		settings.pressed.emit()
		await process_frame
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
		_check(not panel.visible and menu.get_node("%Fleet").is_visible_in_tree() and root.gui_get_focus_owner() == settings,
			"Retour à l’aperçu et au bouton d’origine à %s" % window_size)
		menu.get_node("%Primary").grab_focus()

func _check_hud_layout(arcade: Node) -> void:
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
		root.size = window_size
		await process_frame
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
	await process_frame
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

func _hit_alien_with_spring(run: Run, frame: float) -> void:
	run.boss.health = 1
	run.speed = Run.INITIAL_TARGET_SPEED
	run.objects.clear()
	run._activate_road_bonus("spring")
	run._add_object(0.0, 0.35, "ramp")
	for tick in 120:
		if run.phase != "driving":
			break
		run.lane_x = 0.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)

func _check_alien_reward(arcade: Node, frame: float) -> void:
	var run: Run = arcade.run
	run.road_z = Run.Road.z_for_lap(Run.ALIEN_BOSS_LAP) - 0.1
	run.speed = Run.INITIAL_TARGET_SPEED
	arcade._physics_process(frame)
	if run.boss == null or run.boss.id != "alien":
		_check(false, "L’Alien arrive au trentième tour.")
		return
	for tick in ceili(run.boss.entrance_seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._continue_boss_dialogue()
	_hit_alien_with_spring(run, frame)
	var options := arcade.get_node("%CabinetOptions")
	_check(options.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH) and options.is_coach_unlocked(Store.ALIEN_REWARD_COACH),
		"La victoire débloque les deux bus dans le garage de la partie en cours.")
	var reloaded := Store.new(arcade.storage_dir)
	_check(run.phase == "boss_outro" and reloaded.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.ALIEN_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.ALIEN_LEGACY_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.TAXI_REWARD_COACH),
		"Le saut décisif débloque Le Belvédère et le Tramway des Lilas avec leurs présentations.")
	_check(not reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH), "Le Bivouac reste verrouillé après l’Alien.")
	var notice: Label = arcade.get_node("%Notice")
	_check(notice._queue.any(func(entry: Dictionary): return entry.message.contains("Le Belvédère"))
		and notice._queue.any(func(entry: Dictionary): return entry.message.contains("Tramway des Lilas")),
		"La notification de victoire annonce les sixième et septième bus.")
	var road := arcade.get_node("Road")
	var saucers = road._alien_view
	road.render_run(run)
	_check(saucers._boss_ship.visible and not saucers._escape_trail.visible,
		"La soucoupe commence sa montée avant de laisser une traînée.")
	var trail_sample := Alien.ESCAPE_END + 0.6
	for tick in ceili((trail_sample - run._phase_time) / frame):
		run.step(frame, 0.0, false)
	road.render_run(run)
	_check(run.phase == "boss_outro" and not saucers._boss_ship.visible and saucers._escape_trail.visible,
		"La traînée reste visible après la disparition de la soucoupe.")
	for tick in ceili((Alien.OUTRO_SECONDS - trail_sample) / frame) + 1:
		if run.phase != "boss_outro":
			break
		run.step(frame, 0.0, false)
	road.render_run(run)
	_check(run.phase == "driving" and not saucers._escape_trail.visible,
		"La traînée s’éteint au retour à la conduite.")

func _hit_spider_with_boost(run: Run, frame: float) -> void:
	run.boss.health = 1
	run.boss.z = Spider.CONTACT_DISTANCE
	run.boost = 4.2
	run.objects.clear()
	for tick in 12:
		if run.phase != "driving":
			break
		run.lane_x = Spider.BOOST_LANE
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)

func _check_spider_reward(arcade: Node, frame: float) -> void:
	var run: Run = arcade.run
	run.road_z = Run.Road.z_for_lap(Run.SPIDER_BOSS_LAP) - 0.1
	run.speed = Run.INITIAL_TARGET_SPEED
	arcade._physics_process(frame)
	if run.toll == null:
		_check(false, "Le quarantième tour commence par le péage.")
		return
	run.road_z = run.toll.z + Run.Toll.FORK_FROM - 2.0
	run.objects.clear()
	run.traffic.clear()
	for _tick in 600:
		if run.boss != null:
			break
		run.world_heading = atan(Run.Road.road_slope(run.road_z))
		run.step(frame, -1.0 if not run.toll.sides.has(0) else 0.0, false)
	if not run.boss is Spider:
		_check(false, "L’Araignée mécanique arrive au quarantième tour après le péage.")
		return
	for tick in ceili(Spider.ENTRANCE_SECONDS / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._continue_boss_dialogue()
	_hit_spider_with_boost(run, frame)
	var reloaded := Store.new(arcade.storage_dir)
	_check(run.phase == "boss_outro" and reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH)
		and reloaded.is_coach_reveal_pending(Store.SPIDER_REWARD_COACH),
		"Le dernier choc de flanc débloque Le Bivouac et prépare sa présentation à l’accueil.")
	var notice: Label = arcade.get_node("%Notice")
	_check(notice._queue.any(func(entry: Dictionary): return entry.message.contains("Le Bivouac")),
		"La notification de victoire annonce le huitième bus.")
	for tick in ceili(Spider.OUTRO_SECONDS / frame) + 1:
		if run.phase != "boss_outro":
			break
		run.step(frame, 0.0, false)

func _check_boss_dialogue(arcade: Node) -> void:
	var frame := 1.0 / 60.0
	var options := arcade.get_node("%CabinetOptions")
	_check(not options.is_coach_unlocked(Store.TAXI_REWARD_COACH), "Le cinquième bus attend une victoire contre le taxi.")
	root.size = Vector2i(660, 384)
	await process_frame
	arcade.get_node("%Primary").pressed.emit()
	var run: Run = arcade.run
	run.start(41)
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.1
	arcade._physics_process(frame)
	_check(run.boss != null, "Le taxi arrive à sa borne")
	if run.boss == null:
		return
	for tick in ceili(run.boss.entrance_seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	var dialogue: Control = arcade.get_node("%BossDialogue")
	var hud: Control = arcade.get_node("%HUD")
	_check(run.phase == "boss_dialogue" and dialogue.is_visible_in_tree()
		and dialogue.get_global_rect().end.is_equal_approx(hud.get_global_rect().end - Vector2(23, 75)),
		"Le dialogue apparaît directement en bas à droite")
	var message: Label = dialogue.get_node("Speech/Contents/Message")
	_key(KEY_F, false)
	_check(message.visible_characters < message.text.length(), "Le relâchement laisse le texte se dérouler.")
	_key(KEY_F, true)
	_check(message.visible_characters == message.text.length() and run.phase == "boss_dialogue",
		"Une touche sans action affiche tout le texte et attend un deuxième appui.")
	_key(KEY_F, true, true)
	_key(KEY_F, false)
	_check(run.phase == "boss_dialogue", "La répétition et le relâchement ne valident pas le dialogue.")
	var speech: Control = dialogue.get_node("Speech")
	var portrait: TextureRect = dialogue.get_node("PortraitCard/Portrait")
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 900)]:
		root.size = window_size
		await process_frame
		var bounds := hud.get_global_rect()
		var popup := dialogue.get_global_rect()
		_check(bounds.encloses(popup) and popup.end.is_equal_approx(bounds.end - Vector2(23, 75)),
			"Le dialogue reste ancré au coin inférieur droit à %s" % window_size)
		_check(portrait.flip_h and speech.get_global_rect().end.x < portrait.get_global_rect().position.x,
			"La bulle est à gauche du portrait en miroir à %s" % window_size)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(run.phase == "driving" and arcade.screen == arcade.Screen.DRIVING,
		"Échap valide le dialogue et commence le combat sans mettre le jeu en pause.")
	if run.phase == "driving":
		run.boss.health = 1
		run.objects.clear()
		run._add_object(run.lane_x, 0.8, "boss_bicycle")
		for tick in 50:
			arcade._physics_process(frame)
		_check(run.phase == "boss_outro" and options.is_coach_unlocked(Store.TAXI_REWARD_COACH),
			"Le vélo décisif débloque le cinquième bus.")
		var reloaded := Store.new(arcade.storage_dir)
		_check(reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH) and not reloaded.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
			and not reloaded.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH)
			and not reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH)
			and reloaded.is_coach_reveal_pending(Store.TAXI_REWARD_COACH),
			"La récompense et sa présentation à l’accueil sont mémorisées dès la victoire.")
	for tick in 360:
		if run.phase != "boss_outro":
			break
		run.step(frame, 0.0, false)
	_check(run.phase == "driving" and arcade.screen == arcade.Screen.DRIVING,
		"La course reprend après le crash sans ouvrir le garage.")
	_check_alien_reward(arcade, frame)
	_check_spider_reward(arcade, frame)
	run.end_run()
	for tick in 272:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	_check(arcade.screen == arcade.Screen.RESULTS, "La fin de course propose le retour à l’accueil.")
	var home: Button = arcade.get_node("%Home")
	var primary: Button = arcade.get_node("%Primary")
	var stage: CoachStage = arcade.get_node("Road")._stage
	var padlock: Node3D = stage.get_node("GaragePadlock")
	var next_coach: Button = arcade.get_node("%Next")
	var previous_coach: Button = arcade.get_node("%Previous")
	var reduced_motion: CheckButton = options.get_node("%ReducedMotion")
	reduced_motion.button_pressed = true
	home.pressed.emit()
	next_coach.pressed.emit()
	primary.pressed.emit()
	_check(arcade.screen == arcade.Screen.HOME and arcade._preview_coach == Store.TAXI_REWARD_COACH,
		"La sélection et le départ attendent la fin de l’animation.")
	var rewards := [Store.TAXI_REWARD_COACH, Store.ALIEN_LEGACY_REWARD_COACH,
		Store.ALIEN_REWARD_COACH, Store.SPIDER_REWARD_COACH]
	for coach_id: String in rewards:
		var body: MeshInstance3D = stage.coach.get_child(0)
		var reloaded := Store.new(arcade.storage_dir)
		_check(stage.coach_id == coach_id and padlock.visible and body.get_active_material(0) == stage._silhouette
			and primary.disabled and next_coach.disabled and reloaded.is_coach_reveal_pending(coach_id),
			"L’accueil présente dans l’ordre le bus %s derrière son cadenas." % coach_id)
		for tick in 150:
			if not arcade._garage_reveal or arcade._preview_coach != coach_id:
				break
			arcade._physics_process(frame)
		_check(not Store.new(arcade.storage_dir).is_coach_reveal_pending(coach_id),
			"La fin de la présentation du bus %s est mémorisée." % coach_id)
	var revealed_body: MeshInstance3D = stage.coach.get_child(0)
	_check(not primary.disabled and not next_coach.disabled and not padlock.visible
		and revealed_body.get_active_material(0) is StandardMaterial3D and options.get_coach() == Store.SPIDER_REWARD_COACH,
		"Le Bivouac retrouve ses couleurs et devient jouable avec les animations réduites.")
	previous_coach.pressed.emit()
	for coach_id: String in [Store.ALIEN_REWARD_COACH, Store.SPIDER_REWARD_COACH]:
		_check(not padlock.visible and not primary.disabled and options.get_coach() == coach_id,
			"Le bus %s est sélectionnable sur l’accueil." % coach_id)
		primary.pressed.emit()
		_check(arcade.screen == arcade.Screen.DRIVING and stage.coach_id == coach_id,
			"Le départ utilise le bus %s." % coach_id)
		arcade.get_node("Audio").finish_run()
		arcade._home()
		_check(not arcade._garage_reveal and not padlock.visible and not primary.disabled,
			"Le retour affiche le bus %s sans relancer la présentation." % coach_id)
		if coach_id == Store.ALIEN_REWARD_COACH:
			next_coach.pressed.emit()

func _enter_debug_combat(arcade: Node, boss_lap: int, frame: float) -> bool:
	var run: Run = arcade.run
	var definition: Script = Run.debug_bosses()[boss_lap]
	var started: bool = arcade.screen == arcade.Screen.DRIVING and run.phase == "boss_intro" \
		and run.boss != null and run.boss.get_script() == definition
	_check(started, "Le boss choisi commence directement par son entrée.")
	if not started:
		return false
	_check(run.debug_boss_lap == boss_lap and run.lap == boss_lap and run.biome == definition.BIOME
		and run.distance == 0.0 and run.score == 0 and run.health == Run.MAX_HEALTH,
		"Le combat de debug commence avec le bon décor et un état neuf.")
	for tick in ceili(run.boss.entrance_seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	var dialogue: Control = arcade.get_node("%BossDialogue")
	_check(run.phase == "boss_dialogue" and dialogue.is_visible_in_tree(), "Le combat de debug présente le dialogue du boss.")
	var portrait_path: String = {
		Run.SPIDER_BOSS_LAP: "res://assets/spider-boss-portrait.png",
		Run.SNOWPLOW_BOSS_LAP: "res://assets/snowplow-boss-portrait.png",
		Run.JACKIE_BOSS_LAP: "res://assets/jackie-boss-portrait.png",
		Run.MICHU_DEBUG_LAP: "res://assets/michu-boss-portrait.png",
	}.get(boss_lap, "")
	if not portrait_path.is_empty():
		var portrait: TextureRect = dialogue.get_node("PortraitCard/Portrait")
		var speaker: Label = dialogue.get_node("Speech/Contents/Name")
		var message: Label = dialogue.get_node("Speech/Contents/Message")
		_check(portrait.texture != null and portrait.texture.resource_path == portrait_path
			and speaker.text == run.boss.speaker and message.text == run.boss.dialogue,
			"Le dialogue affiche le portrait et le monologue de %s." % run.boss.speaker)
	var next_dialogue: Button = dialogue.get_node("Speech/Contents/Continue")
	next_dialogue.pressed.emit()
	if run.phase == "boss_dialogue":
		next_dialogue.pressed.emit()
	_check(run.phase == "driving" and run.boss.active, "Le dialogue débouche sur le combat jouable.")
	return run.phase == "driving"

func _check_debug_result(arcade: Node, title: String, frame: float, seconds: float) -> void:
	var run: Run = arcade.run
	for tick in ceili(seconds / frame) + 1:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	_check(run.finished and arcade.screen == arcade.Screen.RESULTS and arcade.get_node("%Title").text == title,
		"Le combat de debug termine sur l’écran de %s." % title.to_lower())
	_check(not arcade.get_node("%Signing").visible, "Les résultats de debug masquent la signature.")
	arcade.get_node("%Initials").text = "DBG"
	arcade.get_node("%SaveScore").pressed.emit()
	var reloaded := Store.new(arcade.storage_dir)
	_check(reloaded.top_scores().is_empty() and reloaded.unlocked_powers.is_empty()
		and not reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH)
		and not reloaded.is_coach_unlocked(Store.ALIEN_LEGACY_REWARD_COACH)
		and not reloaded.is_coach_unlocked(Store.ALIEN_REWARD_COACH)
		and not reloaded.is_coach_unlocked(Store.SPIDER_REWARD_COACH), "Le mode debug préserve le classement et les récompenses.")

func _check_debug_bosses(arcade: Node) -> void:
	var frame := 1.0 / 60.0
	var credits: Control = arcade.get_node("%CreditsPanel")
	var satellite: Button = arcade.get_node("%BossDebug")
	var panel: Control = arcade.get_node("%BossDebugPanel")
	var list: VBoxContainer = arcade.get_node("%BossDebugList")
	_check(not panel.visible and not satellite.is_visible_in_tree(), "L’entrée du mode debug reste dans les crédits.")
	_more_button(arcade, "Credits").pressed.emit()
	_check(satellite.is_visible_in_tree() and satellite.text == "🛰️" and not satellite.accessibility_name.is_empty(),
		"Le satellite est accessible dans les crédits.")
	satellite.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await process_frame
	_check(panel.is_visible_in_tree() and not credits.visible, "Le satellite ouvre le catalogue des boss au clavier.")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await process_frame
	_check(credits.visible and not panel.visible and root.gui_get_focus_owner() == satellite,
		"Échap rouvre les crédits en redonnant le focus au satellite.")
	satellite.pressed.emit()
	await process_frame
	_check(root.get_visible_rect().encloses(panel.get_global_rect()), "La liste de boss tient dans la fenêtre.")
	var catalog := Run.debug_bosses()
	var laps := catalog.keys()
	_check(catalog.size() == Run.BOSS_SCHEDULE.size() + 1 and catalog.get(Run.MICHU_DEBUG_LAP) == Run.Michu,
		"Michu complète le catalogue sans occuper un tour du calendrier.")
	_check(list.get_child_count() == laps.size(), "Le catalogue contient tous les boss programmés.")
	if list.get_child_count() != laps.size():
		return
	for index in laps.size():
		var definition: Script = catalog[laps[index]]
		var entry: Button = list.get_child(index)
		_check(entry.is_visible_in_tree() and not entry.disabled and entry.text == definition.new().title,
			"Le boss du tour %d peut être sélectionné." % laps[index])
	list.get_child(laps.find(Run.TAXI_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.TAXI_BOSS_LAP, frame):
		return
	var run: Run = arcade.run
	var taxi_outro := run.boss.outro_seconds
	run.boss.health = 1
	run.objects.clear()
	run._add_object(0.0, 0.8, "boss_bicycle")
	for tick in 50:
		run.lane_x = 0.0
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue la sortie du taxi.")
	_check_debug_result(arcade, "Victoire", frame, taxi_outro)
	arcade.get_node("%Primary").pressed.emit()
	if not _enter_debug_combat(arcade, Run.TAXI_BOSS_LAP, frame):
		return
	run.health = 0.25
	run._hit_boss_projectile()
	_check_debug_result(arcade, "Défaite", frame, Run.OUTRO_SECONDS)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	_check(panel.visible, "Les résultats donnent accès à un autre boss.")
	list.get_child(laps.find(Run.ALIEN_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.ALIEN_BOSS_LAP, frame):
		return
	arcade._physics_process(frame)
	var road := arcade.get_node("Road")
	var canopy := road._alien_view._boss_ship.get_node("Vehicle/Soucoupe_Mesa/Verriere/Canopy") as MeshInstance3D
	var box := canopy.get_aabb()
	var apex := canopy.to_global(box.get_center() + Vector3.UP * box.size.y * 0.5)
	var hud := arcade.get_node("%BossPanel") as Control
	_check(hud.is_visible_in_tree() and road._stage.camera.unproject_position(apex).y > hud.get_global_rect().end.y,
		"La jauge de vie laisse la verrière et le pilote visibles en vol rapproché.")
	var alien_outro := run.boss.outro_seconds
	_hit_alien_with_spring(run, frame)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue la sortie de l’Alien.")
	_check_debug_result(arcade, "Victoire", frame, alien_outro)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.SNOWPLOW_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.SNOWPLOW_BOSS_LAP, frame):
		return
	var snowplow_outro := run.boss.outro_seconds
	run.boss.health = 1
	run.shield_active = true
	run.speed = 40.0
	for tick in 4 * 60:
		if run.phase == "boss_outro":
			break
		run.lane_x = 1.75
		run.world_heading = atan(Run.road_slope(run.road_z))
		run.step(frame, 0.0, false)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue l’ascension du Chasse-neige.")
	_check_debug_result(arcade, "Victoire", frame, snowplow_outro)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.SPIDER_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.SPIDER_BOSS_LAP, frame):
		return
	_check(run.boss.speaker == run.boss.title, "L’Araignée mécanique se présente elle-même.")
	_hit_spider_with_boost(run, frame)
	_check(run.phase == "boss_outro" and not run.finished, "La victoire de debug joue la sortie de l’Araignée.")
	_check_debug_result(arcade, "Victoire", frame, Spider.OUTRO_SECONDS)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.JACKIE_BOSS_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.JACKIE_BOSS_LAP, frame):
		return
	run.health = 0.25
	run._hit_boss_projectile()
	_check_debug_result(arcade, "Défaite", frame, Run.OUTRO_SECONDS)
	arcade.get_node("%BossDebugSelect").pressed.emit()
	list.get_child(laps.find(Run.MICHU_DEBUG_LAP)).pressed.emit()
	if not _enter_debug_combat(arcade, Run.MICHU_DEBUG_LAP, frame):
		return
	run.boss.pass_limiter(run)
	for tick in 90:
		run.step(frame, 0.0, false)
	arcade._physics_process(frame)
	_check(hud.get_node("Display/Header/Count").text.contains("Bouclier 5 s")
		and hud.get_node("Display/Instruction").text == "Évite le jet d’eau",
		"Le compte à rebours du bouclier laisse la consigne d’esquive visible.")
	run.boss.health = 1
	run.time += 6.0
	run._add_object(run.lane_x, 0.1, "radar", {"lane_count": 1, "speed_limit": 50})
	run.speed = 40.0
	run.step(frame, 0.0, false)
	_check_debug_result(arcade, "Victoire", frame, run.boss.outro_seconds + frame)
	arcade.get_node("%Home").pressed.emit()
	_check(arcade.screen == arcade.Screen.HOME and not panel.visible and run.debug_boss_lap == 0,
		"Le retour à l’accueil quitte le mode debug.")

func _check_debug_giants(arcade: Node) -> void:
	var run: Run = arcade.run
	var button: Button = arcade.get_node("%GiantDebug")
	var panel: Control = arcade.get_node("%GiantDebugPanel")
	var list: VBoxContainer = arcade.get_node("%GiantDebugList")
	var select: Button = arcade.get_node("%GiantDebugSelect")
	_more_button(arcade, "Credits").pressed.emit()
	_check(button.is_visible_in_tree() and button.text == "🗿" and not button.accessibility_name.is_empty(),
		"Le bouton des géants est accessible dans les crédits.")
	button.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await process_frame
	_check(panel.is_visible_in_tree() and list.get_child_count() == Run.Giants.ALL.size()
		and list.get_child_count() > 0 and list.get_child(0).has_focus(),
		"Le catalogue s’ouvre au clavier sur le premier géant.")
	_check(list.get_child_count() >= 9 and list.get_child(0).text == "Le Bélier · Collines"
		and list.get_child(1).text == "Le Chat · Village" and list.get_child(2).text == "Le Cerf · Forêt"
		and list.get_child(3).text == "La Tortue · Mésa" and list.get_child(4).text == "Le Fennec · Désert"
		and list.get_child(5).text == "Le Bernard-l’ermite · Plage"
		and list.get_child(6).text == "La Baleine · Pont"
		and list.get_child(7).text == "Le Papillon de nuit · Grande ville"
		and list.get_child(8).text == "Le Lapin · Neige",
		"Les crédits proposent les géants dans l’ordre des rencontres.")
	var initial_size := root.size
	for window_size in [Vector2i(660, 384), Vector2i(660, 720)]:
		root.size = window_size
		await process_frame
		await process_frame
		var bounds := panel.get_global_rect().grow(0.01)
		for item: Button in list.get_children():
			var font := item.get_theme_font("font")
			var width := font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, item.get_theme_font_size("font_size")).x
			var rect := item.get_global_rect()
			_check(width + item.get_theme_stylebox("normal").get_minimum_size().x <= item.size.x
				and rect.position.x >= bounds.position.x and rect.end.x <= bounds.end.x,
				"Le libellé « %s » tient en largeur dans le catalogue à %s." % [item.text, window_size])
	root.size = initial_size
	await process_frame
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(button.has_focus() and not panel.visible, "Échap revient au bouton des géants.")
	button.pressed.emit()
	for i in Run.Giants.ALL.size():
		var giant: Dictionary = Run.Giants.ALL[i]
		var entry: Button = list.get_child(i)
		_check(entry.text.contains(giant.title) and entry.text.contains(arcade.Biomes.NAMES[giant.biome]),
			"Chaque entrée nomme le géant et son paysage.")
		entry.pressed.emit()
		_check(arcade.screen == arcade.Screen.DRIVING and run.debug_giant_id == giant.id
			and run.biome == giant.biome and run.boss == null and run.giant_for_lap(run.road_lap()) == giant,
			"La sélection lance le paysage du géant.")
		var ahead := Run.Giants.center_metres(run.road_lap()) - Run.Road.metres_at_z(run.course_z())
		_check(is_equal_approx(ahead, 225.0), "Le test démarre 225 m avant le géant.")
		if giant.id == "whale":
			_check(run.period == "Fin de journée", "Le test de la Baleine démarre au crépuscule.")
			_check_whale_pause(arcade, run)
		elif giant.id == "rabbit":
			_check(run.period == "Nuit", "Le test du Lapin démarre à minuit.")
			_check_rabbit_pause(arcade, run)
		run.boss = Run.BOSS_SCHEDULE[Run.TAXI_BOSS_LAP].new()
		arcade._on_event("boss_defeated", 0)
		run.boss = null
		arcade._results()
		_check(not arcade.get_node("%Signing").visible and select.is_visible_in_tree(),
			"Le choix d’un géant remplace la signature en fin de test.")
		arcade.get_node("%Initials").text = "DBG"
		arcade.get_node("%SaveScore").pressed.emit()
		var reloaded := Store.new(arcade.storage_dir)
		_check(reloaded.top_scores().is_empty() and not reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH),
			"Le test des géants préserve le classement et les récompenses.")
		arcade.get_node("%Primary").pressed.emit()
		_check(arcade.screen == arcade.Screen.DRIVING and run.debug_giant_id == giant.id,
			"Rejouer retrouve le même géant.")
		arcade._results()
		select.pressed.emit()
		_check(panel.is_visible_in_tree(), "Le catalogue se rouvre depuis les résultats.")
	arcade.get_node("Audio").finish_run()
	arcade.get_node("%Home").pressed.emit()
	_check(run.debug_giant_id.is_empty() and not panel.visible, "L’accueil quitte le test des géants.")

func _check_rabbit_pause(arcade: Node, run: Run) -> void:
	var road := arcade.get_node("Road")
	var sky: ShaderMaterial = road._stage.daylight.sky_paint
	_check(sky.get_shader_parameter(&"aurora") == 1.0, "Les aurores apparaissent dès la sélection du Lapin.")
	run.road_z = Run.Road.z_at_distance(Run.Giants.center_metres(run.road_lap()) - 90.0)
	run.time = 2.4
	arcade._render_drive_road(run)
	var rabbit := road.find_child("Lapin", true, false) as Node3D
	_check(rabbit != null, "Le Lapin est chargé depuis les crédits.")
	if not rabbit:
		return
	var ear: Transform3D = rabbit._rig.get_bone_pose(rabbit._left)
	var shot: Transform3D = road._stage.camera.transform
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.PAUSED and sky.get_shader_parameter(&"aurora_time") == run.time
		and run.time == 2.4 and rabbit._rig.get_bone_pose(rabbit._left) == ear and road._stage.camera.transform == shot,
		"Le ciel, le Lapin et la caméra restent figés pendant la pause.")
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.DRIVING and sky.get_shader_parameter(&"aurora_time") > 2.4
		and rabbit._rig.get_bone_pose(rabbit._left) != ear, "Les oreilles et le ciel reprennent leur mouvement.")


func _check_whale_pause(arcade: Node, run: Run) -> void:
	var road := arcade.get_node("Road")
	run.road_z = Run.Road.z_at_distance(Run.Giants.center_metres(run.road_lap()) - 120.0)
	run.time += 5.0
	arcade._render_drive_road(run)
	var whale := road.find_child("Baleine", true, false) as Node3D
	_check(whale != null, "Le saut est chargé depuis les crédits.")
	if not whale:
		return
	var body := whale.get_node("Corps") as Node3D
	var pose := body.transform
	var shot: Transform3D = road._stage.camera.transform
	var instant := run.time
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.PAUSED and run.time == instant
		and body.transform == pose and road._stage.camera.transform == shot, "La pause fige le saut et la caméra.")
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.screen == arcade.Screen.DRIVING and run.time > instant and body.transform != pose,
		"La Baleine poursuit son ascension à la reprise de la conduite.")

func _check_level_test_layout(arcade: Node) -> void:
	var panel: Control = arcade.get_node("%LevelTestPanel")
	var pages := panel.get_parent_control()
	var field: SpinBox = arcade.get_node("%CompletedLaps")
	var start: Button = arcade.get_node("%LevelTestStart")
	var back: Button = arcade.get_node("%PanelBack")
	var entry: Button = arcade.get_node("%LevelTest")
	var boss: Button = arcade.get_node("%BossDebug")
	var giant: Button = arcade.get_node("%GiantDebug")
	var credits_text: Control = arcade.get_node("%CreditsText")
	var initial_size := root.size
	for window_size in [Vector2i(3840, 2160), Vector2i(3440, 1440), Vector2i(3000, 2610), Vector2i(660, 384)]:
		root.size = window_size
		await process_frame
		await process_frame
		var selector := panel.get_global_rect()
		_check(panel.is_visible_in_tree() and selector.encloses(field.get_global_rect().grow(2.0))
			and selector.encloses(start.get_global_rect().grow(2.0)),
			"Le champ, le bouton de départ et leurs contours tiennent dans Level Test à %s." % window_size)
		back.pressed.emit()
		await process_frame
		var content := pages.get_global_rect().grow(0.01)
		_check(entry.is_visible_in_tree() and content.encloses(entry.get_global_rect())
			and content.encloses(boss.get_global_rect()) and content.encloses(giant.get_global_rect())
			and content.encloses(credits_text.get_global_rect()),
			"Le texte et les trois entrées de test tiennent dans les crédits à %s." % window_size)
		entry.pressed.emit()
	root.size = initial_size
	await process_frame

func _check_level_test(arcade: Node) -> void:
	var entry: Button = arcade.get_node("%LevelTest")
	var panel: Control = arcade.get_node("%LevelTestPanel")
	var field: SpinBox = arcade.get_node("%CompletedLaps")
	var number := field.get_line_edit()
	_check(not entry.is_visible_in_tree() and not panel.visible, "Level Test est accessible depuis les crédits.")
	_more_button(arcade, "Credits").pressed.emit()
	_check(entry.is_visible_in_tree() and arcade.get_node("%BossDebug").is_visible_in_tree(),
		"Les crédits affichent Level Test à côté des combats de boss.")
	entry.pressed.emit()
	await process_frame
	_check(panel.is_visible_in_tree() and number.has_focus() and field.value == 0.0,
		"Le sélecteur s’ouvre sur zéro tour écoulé.")
	await _check_level_test_layout(arcade)
	var right := InputEventJoypadButton.new()
	right.button_index = JOY_BUTTON_DPAD_RIGHT
	right.pressed = true
	Input.parse_input_event(right)
	Input.flush_buffered_events()
	var release := InputEventJoypadButton.new()
	release.button_index = JOY_BUTTON_DPAD_RIGHT
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	_check(field.value == 1.0 and number.text == "1" and arcade.get_node("%LevelTestPreview").text == "Départ au tour 2",
		"La croix directionnelle modifie le tour de départ.")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not panel.visible and entry.has_focus(), "Échap revient à Level Test dans les crédits.")
	entry.pressed.emit()
	number.text = str(Run.TAXI_BOSS_LAP - 1)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	var run: Run = arcade.run
	_check(arcade.screen == arcade.Screen.DRIVING and run.lap == Run.TAXI_BOSS_LAP
		and is_equal_approx(run.course_z(), Run.Road.z_for_lap(run.lap))
		and run.boss != null and run.boss.id == "nyc_taxi",
		"La saisie de neuf tours lance le dixième tour avec le taxi.")
	_check(run.distance == 0.0 and run.score == 0 and run.debug_boss_lap == 0,
		"Le départ avancé garde une distance et un score à zéro.")
	run._event("boss_defeated")
	arcade._results()
	_check(not arcade.get_node("%Signing").visible, "Level Test masque la signature.")
	arcade.get_node("%Initials").text = "TST"
	arcade.get_node("%SaveScore").pressed.emit()
	var reloaded := Store.new(arcade.storage_dir)
	_check(reloaded.top_scores().is_empty() and reloaded.unlocked_powers.is_empty()
		and not reloaded.is_coach_unlocked(Store.TAXI_REWARD_COACH),
		"Level Test préserve le classement et les récompenses.")
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.screen == arcade.Screen.DRIVING and run.lap == Run.TAXI_BOSS_LAP,
		"Rejouer reprend au même tour.")
	arcade.get_node("Audio").finish_run()
	arcade._home()

func _check_updates(arcade: Node) -> void:
	var opener := _more_button(arcade, "Updates")
	var credits: Button = arcade.get_node("%Credits")
	var panel: Control = arcade.get_node("%UpdatePanel")
	var pages: Control = panel.get_parent()
	var service: TestUpdater = panel.get_node("Service")
	var action: Button = panel.get_node("%Action")
	var back: Button = arcade.get_node("%PanelBack")
	var progress: ProgressBar = panel.get_node("%Progress")
	var status: Label = panel.get_node("%Status")
	_check(service.state == "idle" and service.directory == arcade.storage_dir, "Accueil hors ligne et stockage du jeu transmis au service")
	opener.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await process_frame
	_check(panel.is_visible_in_tree() and status.text == service.message, "Ouverture clavier et résultat de la dernière mise à jour")
	_check(panel.get_global_rect().is_equal_approx(pages.get_global_rect())
		and panel.get_global_rect().encloses(action.get_global_rect()),
		"Le panneau de mise à jour affiche l’action de recherche dans la zone de contenu")
	_check(root.gui_get_focus_owner() == action, "Focus sur la recherche")
	action.pressed.emit()
	_check(service.state == "checking" and back.text == "Annuler" and not action.visible, "Recherche et annulation accessibles")
	_check(credits.is_visible_in_tree(), "Le changement de panneau est accessible depuis Plus")
	credits.pressed.emit()
	_check(service.state == "idle" and not panel.visible and arcade.get_node("%CreditsPanel").is_visible_in_tree(),
		"Changer de panneau annule la recherche")
	opener.pressed.emit()
	action.pressed.emit()
	service.state = "available"
	service.message = "La version %s est disponible." % service.release_version
	service.changed.emit()
	_check(action.visible and action.text == "Installer et redémarrer" and panel.get_node("%InstallNotice").visible, "Installation proposée avant tout téléchargement")
	action.pressed.emit()
	_check(progress.visible and is_equal_approx(progress.value, 60.0) and not action.visible, "Progression du téléchargement")
	back.pressed.emit()
	await process_frame
	_check(service.state == "available" and not panel.visible and root.gui_get_focus_owner() == opener, "Annulation du téléchargement et retour au menu")
	opener.pressed.emit()
	_check(root.gui_get_focus_owner() == back and action.visible, "La mise à jour annulée attend une nouvelle confirmation")
	service.state = "preparing"
	service.message = "Préparation…"
	service.changed.emit()
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	credits.pressed.emit()
	_check(panel.visible and back.disabled, "L’installation reste au premier plan pendant le remplacement")
	service.state = "error"
	service.message = "Connexion interrompue."
	service.changed.emit()
	_check(action.visible and action.text == "Réessayer" and status.text == service.message, "Erreur lisible et nouvel essai disponible")
	back.pressed.emit()
	await process_frame
	_check(not panel.visible and root.gui_get_focus_owner() == opener, "Retour depuis le panneau de mise à jour")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not opener.is_visible_in_tree() and root.gui_get_focus_owner() == arcade.get_node("%More"),
		"Échap ferme Plus et restitue le focus")

func _check_articulation(stage: CoachStage, body: MeshInstance3D) -> void:
	var trailer := stage.trailer_body
	if trailer == null or trailer.mesh == null:
		_check(false, "La Mue assemble une caisse avant et une remorque")
		return
	var run := Run.new()
	run.start(17)
	stage.render_run(run)
	var relative := stage.coach.global_transform.affine_inverse() * trailer.global_transform
	var extent := body.get_aabb().merge(relative * trailer.get_aabb())
	_check(absf(extent.size.z - stage.model.length) < 0.01, "La Mue attelée respecte sa longueur de référence")
	var trailer_wheels := 0
	for i in stage.wheels.size():
		var rear: bool = stage.model.wheels[i].z < stage.model.jointZ
		if trailer.is_ancestor_of(stage.wheels[i]):
			trailer_wheels += 1
		_check(trailer.is_ancestor_of(stage.wheels[i]) == rear, "Chaque roue suit sa caisse")
	_check(trailer_wheels == 2, "La remorque porte son essieu arrière")
	for i in 20:
		run.step(1.0 / 60, 1.0, false)
		stage.render_run(run)
	relative = stage.coach.global_transform.affine_inverse() * trailer.global_transform
	_check(relative.basis.get_euler().y > 0.01, "La remorque suit le virage avec un retard sur la caisse avant")
	run.start(19)
	stage.render_run(run)
	relative = stage.coach.global_transform.affine_inverse() * trailer.global_transform
	_check(relative.is_equal_approx(Transform3D.IDENTITY), "Les deux caisses se réalignent au nouveau départ")

func _check_neon(stage: CoachStage) -> void:
	var paint := stage._decorative_paint
	_check(paint != null, "Les bandes du Néon Disco ont leur éclairage")
	if paint == null:
		return
	var run := Run.new()
	run.start(27)
	run.time = 2.0
	stage.reduced_motion = false
	stage.render_run(run)
	var first: float = paint.get_shader_parameter("hue_shift")
	run.time += 1.0
	stage.render_run(run)
	_check(first > 0.0 and float(paint.get_shader_parameter("hue_shift")) > first,
		"L'arc-en-ciel suit le temps de course")
	stage.reduced_motion = true
	stage.render_run(run)
	_check(is_zero_approx(float(paint.get_shader_parameter("hue_shift"))),
		"Les animations réduites figent l'arc-en-ciel")

func _check_fleet(arcade: Node) -> void:
	var fleet: Array = arcade.fleet
	var coach: Label = arcade.get_node("%Coach")
	var counter: Label = arcade.get_node("%CoachIndex")
	var stage = arcade.get_node("Road")._stage
	var primary: Button = arcade.get_node("%Primary")
	var options := arcade.get_node("%CabinetOptions")
	var reduced_motion: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ReducedMotion")
	reduced_motion.button_pressed = true
	_check(fleet.size() == Store.COACHES.size(), "Chaque bus du garage est visible dans le sélecteur")
	_check("mue" in Store.COACHES and "bloc" in Store.COACHES, "Les deux bus de récupération figurent au garage")
	for id in ["dragon", "licorne", "neon", "dragster", "militaire", "crs", "pompier"]:
		_check(id in Store.COACHES, "La variante %s figure au garage" % id)
	var current := 0
	var last_available: String = fleet[0].id
	for direction in [1, -1]:
		var step_button: Button = arcade.get_node("%Next" if direction == 1 else "%Previous")
		for step in fleet.size():
			var spec: Dictionary = fleet[current]
			var locked := current >= Store.STARTER_COACH_COUNT
			_check(coach.text == spec.name and counter.text == "%02d / %d" % [current + 1, fleet.size()],
				"Nom et numéro du bus %d dans le sens %d" % [current + 1, direction])
			_check(primary.disabled == locked and options.is_coach_unlocked(spec.id) != locked,
				"Disponibilité du bus %d dans le sens %d" % [current + 1, direction])
			if spec.id in [Store.ALIEN_LEGACY_REWARD_COACH, Store.ALIEN_REWARD_COACH]:
				var expected_index := 6 if spec.id == Store.ALIEN_REWARD_COACH else 5
				_check(current == expected_index and primary.tooltip_text == "Vaincs l’Alien pour débloquer ce bus.",
					"Le bus %d indique la victoire requise contre l’Alien." % (expected_index + 1))
			if spec.id == Store.SPIDER_REWARD_COACH:
				_check(current == 7 and primary.tooltip_text == "Vaincs l’Araignée mécanique pour débloquer ce bus.",
					"Le huitième bus indique la victoire requise contre l’Araignée.")
			if direction == 1:
				if not locked:
					last_available = spec.id
				_check(Store.new(arcade.storage_dir).values.coach == last_available, "Dernier bus jouable mémorisé")
				var body: MeshInstance3D = stage.coach.get_child(0)
				_check(body.mesh != null and body.mesh.resource_name == spec.id, "Carrosserie de " + spec.name)
				var padlock: Node3D = stage.get_node_or_null("GaragePadlock")
				var coat := body.get_active_material(0) as ShaderMaterial
				var masked := coat != null and coat.shader == CoachStage.GARAGE_SILHOUETTE
				_check(masked == locked and (padlock != null and padlock.visible) == locked,
					"Le cadenas et le masque noir suivent le bus présenté.")
				if current == Store.STARTER_COACH_COUNT:
					var sequence: int = arcade.run.sequence
					primary.pressed.emit()
					_check(arcade.screen == arcade.Screen.HOME and arcade.run.sequence == sequence,
						"Un bus verrouillé interdit le départ même si le signal est émis directement.")
				_check(stage.wheels.size() == spec.wheels.size() and stage.lamps.size() == 2,
					"Roues et phares de " + spec.name)
				var rear_mount: Node3D = stage.trailer_body if spec.has("trailer") else stage.coach
				_check(stage._rear_light.get_parent() == rear_mount and stage._rear_light.position.z > 0.0
					and stage.lamps[1].spot_range > stage.lamps[0].spot_range, "Montage des feux de " + spec.name)
				for wheel: MeshInstance3D in stage.wheels:
					_check(wheel.mesh != null, "Maillage des roues de " + spec.name)
					if spec.id in ["bloc", "mue"] and wheel.mesh != null:
						for surface in wheel.mesh.get_surface_count():
							var source := wheel.mesh.surface_get_material(surface)
							var steel := stage.paints.get(source) as StandardMaterial3D
							_check(steel != null and steel.metallic > 0 and not steel.emission_enabled,
								"Roues en acier de " + spec.name)
				if spec.id == "mue":
					_check_articulation(stage, body)
				elif spec.id == "neon":
					_check_neon(stage)
				elif spec.id == "dragster":
					var wheels: Array = spec.wheels
					_check(wheels[0].radius > wheels[1].radius and wheels[1].front,
						"Le dragster a de grands pneus arrière et un essieu avant directeur")
			step_button.pressed.emit()
			current = posmod(current + direction, fleet.size())
	_check(coach.text == fleet[0].name and counter.text == "01 / %d" % fleet.size(), "Retour au premier bus")
	reduced_motion.button_pressed = false

func _check_workshop(arcade: Node) -> void:
	var button: Button = arcade.get_node("%WorkshopButton")
	var badge: Label = arcade.get_node("%TalentBadge")
	var road: Node3D = arcade.get_node("Road")
	var menu: Control = arcade.get_node("%Menu")
	_check(button.text == "Garage" and not badge.visible and arcade._workshop == null,
		"Le garage attend son ouverture et le badge reste masqué à zéro")
	var options := arcade.get_node("%CabinetOptions")
	options.talent_points = 12
	_check(Store.new(arcade.storage_dir).values.talent_points == 12, "Le solde de talents persiste entre deux lancements")
	await process_frame
	_check(badge.is_visible_in_tree() and badge.text == "12" and menu.get_global_rect().encloses(badge.get_global_rect())
		and not badge.get_global_rect().intersects(arcade.get_node("%CoopStart").get_global_rect())
		and badge.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Le badge reste sous la coop sans intercepter les clics")

	# Un aperçu verrouillé diffère du bus jouable enregistré. Le retour doit conserver les deux.
	var selected: String = arcade.get_node("%CabinetOptions").get_coach()
	arcade.get_node("%Previous").pressed.emit()
	var preview: String = arcade._preview_coach
	var distance: float = arcade.run.road_z
	var original := root.size
	var motion: CheckButton = options.get_node("%ReducedMotion")
	var was_reduced := motion.button_pressed
	for keyboard in [true, false]:
		motion.button_pressed = keyboard
		if keyboard:
			button.grab_focus()
			_key(KEY_ENTER, true)
			_key(KEY_ENTER, false)
		else:
			root.size = Vector2i(1100, 640)
			await process_frame
			_click(button)
		await process_frame
		var workshop: Control = arcade._workshop
		_check(arcade.screen == arcade.Screen.WORKSHOP and workshop != null
			and not menu.visible and not road.visible, "Le garage remplace l’accueil et la route")
		if workshop == null:
			break
		var garage := workshop.get_node("Scene/Garage")
		workshop._clear()
		workshop._refresh_pose()
		var mask := workshop.get_node("Mask") as SubViewport
		_check(mask.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"Une pose sans survol laisse le masque du garage inactif.")
		workshop._highlight(1)
		_check(mask.render_target_update_mode == SubViewport.UPDATE_ONCE,
			"Une sélection réactive le contour même quand le garage est immobile.")
		workshop._clear()
		_check(garage.is_processing() != motion.button_pressed, "Le garage respecte l’option Animations réduites")
		if garage.is_processing():
			garage.animate(0.0)
			var rest: Dictionary[Node3D, Transform3D] = {}
			for path in ["Compresseur/Aiguille", "Moteur/Charge", "Cabine/Pan0", "Cabine/Pan1", "Lampe0", "Lampe3", "Lampe4"]:
				var part := garage.get_node(path) as Node3D
				rest[part] = part.transform
			garage._process(2.15)
			for part in rest:
				_check(not rest[part].is_equal_approx(part.transform), "La pièce %s est animée" % part.name)
			for part in workshop._copies:
				_check(part.transform.is_equal_approx(workshop._copies[part].transform),
					"Le masque de survol suit la pièce %s" % part.name)
			motion.button_pressed = true
			for part in rest:
				_check(rest[part].is_equal_approx(part.transform), "La pièce %s revient au repos" % part.name)
		var picture: TextureRect = workshop.get_node("Picture")
		var output := root.get_stretch_transform() * picture.get_global_rect()
		_check(picture.is_visible_in_tree() and output.is_equal_approx(Rect2(Vector2.ZERO, root.size))
			and workshop.get_node("Scene/Garage").stations.size() == 6, "Les six postes occupent tout l’écran à %s" % root.size)
		arcade._physics_process(1.0 / 60.0)
		if keyboard:
			for key in [KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, KEY_ENTER]:
				_key(key, true)
				_key(key, false)
			var tree := workshop.get_node("Talents")
			_check(tree.visible and tree._branch == ["speed", "rocket"]
				and not workshop._travel and options.talent_points == 12,
				"Une validation ouvre directement les talents du moteur sans dépenser de point")
			for key in [KEY_DOWN, KEY_ENTER]:
				_key(key, true)
				_key(key, false)
			_check(options.talent_ranks.get("speed") == 1 and badge.text == "11"
				and Store.new(arcade.storage_dir).values.talent_points == 11,
				"Un achat au clavier actualise le badge et la sauvegarde")
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
			_check(not tree.visible and workshop.get_node("Back").visible and arcade._workshop == workshop,
				"Échap revient directement à la vue d’ensemble du garage")
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
		else:
			var back: Button = workshop.get_node("Back")
			var font := back.get_theme_font("font")
			var width := font.get_string_size(back.text, HORIZONTAL_ALIGNMENT_LEFT, -1, back.get_theme_font_size("font_size")).x
			width += back.icon.get_width() + back.get_theme_constant("h_separation")
			for state in ["normal", "hover", "pressed"]:
				_check(width + back.get_theme_stylebox(state).get_minimum_size().x <= back.size.x,
					"Le bouton Retour affiche tout son libellé dans l’état %s" % state)
			_click(back)
		await process_frame
		_check(not is_instance_valid(workshop) and arcade._workshop == null and arcade.screen == arcade.Screen.HOME
			and menu.visible and road.visible and button.has_focus(), "Échap et Retour libèrent le garage et rendent le focus")
		_check(arcade.run.road_z == distance and preview != selected and arcade._preview_coach == preview
			and arcade.get_node("%CabinetOptions").get_coach() == selected, "La route, l’aperçu et le bus sélectionné sont conservés")
	motion.button_pressed = was_reduced
	options.talent_points = 1
	_check(badge.text == "1" and button.accessibility_name.contains("1 point de talent disponible"),
		"Le compteur se met à jour quand il ne reste qu’un point")
	options.talent_points = 0
	_check(not badge.visible, "Le badge disparaît au dernier point dépensé")
	root.size = original
	arcade.get_node("%Next").pressed.emit()

func _check_home_panels(arcade: Node) -> void:
	var garage: Button = arcade.get_node("%Garage")
	var catalogue: Control = arcade.get_node("%HomeFleet")
	var back: Button = arcade.get_node("%PanelBack")
	await process_frame
	_click(arcade.get_node("%Coach"))
	await process_frame
	_check(catalogue.is_visible_in_tree(), "Le nom du bus ouvre le catalogue à la souris")
	if not catalogue.is_visible_in_tree():
		return
	var grid: GridContainer = catalogue.find_child("Grid", true, false)
	var choose: Button = catalogue.find_child("Choose", true, false)
	var next: Button = catalogue.find_child("NextPage", true, false)
	_check(catalogue.is_visible_in_tree() and grid.get_child_count() == 8, "Le catalogue présente huit vignettes")
	grid.get_child(4).pressed.emit()
	_check(choose.text == "Bus actuel" and not arcade.get_node("%Primary").disabled, "La prévisualisation d’un bus verrouillé ne change pas le départ")
	choose.pressed.emit()
	_check(grid.get_child(0).button_pressed, "Bus actuel revient au véhicule de départ")
	next.pressed.emit()
	next.pressed.emit()
	await process_frame
	_check(grid.get_child(2).is_visible_in_tree() and not grid.get_child(3).is_visible_in_tree(), "La dernière page contient les trois derniers bus")
	back.pressed.emit()
	_check(root.gui_get_focus_owner() == garage, "Retour du catalogue au choix du bus")
	garage.pressed.emit()
	grid.get_child(2).pressed.emit()
	choose.pressed.emit()
	_check(not catalogue.visible and arcade.get_node("%CoachIndex").text == "03 / 19", "Choix direct du troisième bus")
	garage.pressed.emit()
	grid.get_child(0).pressed.emit()
	choose.pressed.emit()
	var guide := _more_button(arcade, "HelpKeys")
	guide.pressed.emit()
	var keys: Button = arcade.get_node("%SeeKeys")
	_check(keys.is_visible_in_tree() and root.gui_get_focus_owner() == keys, "Accès au guide depuis Plus")
	await process_frame
	_check(arcade.get_node("%MenuPanel").get_global_rect().encloses(keys.get_global_rect()),
		"Le guide du pilotage laisse la commande suivante visible")
	keys.pressed.emit()
	_check(arcade.get_node("%CabinetOptions/%Clavier").is_visible_in_tree(), "Le guide mène aux commandes personnalisées")
	back.pressed.emit()
	_check(root.gui_get_focus_owner() == keys, "Retour des commandes au guide")
	back.pressed.emit()
	_check(root.gui_get_focus_owner() == guide, "Retour du guide dans Plus")
	arcade.get_node("%MoreBack").pressed.emit()

func _check_pause_controls(arcade: Node) -> void:
	var menu: Control = arcade.get_node("%Menu")
	var commands: Button = arcade.get_node("%CommandsButton")
	var tabs: TabContainer = arcade.get_node("%CabinetOptions/%SettingsTabs")
	await process_frame
	_check(menu.get_node("Layout/Board/Card").is_visible_in_tree() and not arcade.get_node("%Fleet").is_visible_in_tree()
		and not arcade.get_node("%WorkshopButton").is_visible_in_tree(), "La carte de pause remplace le sélecteur et le garage")
	_check(arcade.get_node("%Primary").text == "Reprendre" and root.gui_get_focus_owner() == arcade.get_node("%Primary"),
		"La pause propose de reprendre la partie")
	var original := root.size
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720), original]:
		root.size = window_size
		await process_frame
		_check_buttons(menu, window_size, ["Primary", "SaveRun", "Scores", "Settings", "CommandsButton", "More", "EndRun", "Sound"])
	commands.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	await process_frame
	_check(tabs.is_visible_in_tree() and tabs.get_current_tab_control().name == &"Clavier",
		"Commandes ouvre directement l’onglet Clavier des réglages")
	arcade.get_node("%PanelBack").pressed.emit()
	_check(not tabs.is_visible_in_tree() and root.gui_get_focus_owner() == commands, "Retour de Clavier à Commandes")
	_more_button(arcade, "Credits")
	_check(not arcade.get_node("%Updates").is_visible_in_tree() and not arcade.get_node("%CinematicButton").is_visible_in_tree(),
		"Les mises à jour et la cinématique restent réservées à l’accueil")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.PAUSED and root.gui_get_focus_owner() == arcade.get_node("%More"),
		"Échap referme Plus sans reprendre la course")

func _check_results(arcade: Node) -> void:
	var menu: Control = arcade.get_node("%Menu")
	var board: Control = menu.get_node("Layout/Board")
	var card: Control = menu.get_node("CareerCard")
	var original := root.size
	_check(board.get_node("Card").is_visible_in_tree() and not menu.has_node("Layout/Footer")
		and menu.get_node("%Primary").theme_type_variation == &"ExpressPrimary"
		and menu.get_node("%Scores").theme_type_variation == &"ExpressLink",
		"Le bilan utilise la carte et les actions de la pause")
	_check("Difficulté %d %%" % arcade.run.difficulty_percent in menu.get_node("%Summary").text,
		"Le bilan indique la difficulté finale")
	for window_size in [Vector2i(660, 384), Vector2i(1200, 480), Vector2i(660, 720), original]:
		root.size = window_size
		await process_frame
		await process_frame
		_check_buttons(menu, window_size, ["SaveScore", "Primary", "Home", "CommandsButton", "Settings", "Scores", "More", "Sound"])
		_check(board.get_global_rect().encloses(menu.get_node("%Initials").get_global_rect())
			and card.is_visible_in_tree() and not card.get_global_rect().intersects(board.get_global_rect())
			and not card.get_global_rect().intersects(menu.get_node("%Sound").get_global_rect()),
			"Signature, carrière et son ont chacun leur place à %s" % window_size)
		menu.get_node("%CommandsButton").pressed.emit()
		await process_frame
		var hints: Control = menu.get_node("%CabinetOptions/%CommandHints")
		_check(hints.is_visible_in_tree() and menu.get_node("%MenuPanel").get_global_rect().encloses(hints.get_global_rect()),
			"Les raccourcis tiennent dans les commandes à %s" % window_size)
		var scroll: ScrollContainer = menu.get_node("%CabinetOptions/%Clavier/Content/Scroll")
		scroll.scroll_vertical = 1000
		menu.get_node("%PanelBack").pressed.emit()
		menu.get_node("%CommandsButton").pressed.emit()
		await process_frame
		_check(scroll.scroll_vertical == 0, "Les raccourcis réapparaissent en haut des commandes à %s" % window_size)
		menu.get_node("%PanelBack").pressed.emit()
		menu.get_node("%Primary").grab_focus()
	menu.get_node("%Initials").text = "AB"
	_more_button(arcade, "Credits")
	await process_frame
	_check(not menu.get_node("%Signing").is_visible_in_tree(), "Plus masque la signature avec les actions du bilan")
	_check_buttons(menu, original, ["MoreBack", "Benchmark", "Credits", "Quit", "Sound"])
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.RESULTS and menu.get_node("%More").has_focus()
		and menu.get_node("%Initials").is_visible_in_tree() and menu.get_node("%Initials").text == "AB",
		"Échap referme Plus sans quitter le bilan ni effacer la signature")

func _check_scene() -> void:
	var arcade = load("res://arcade.tscn").instantiate()
	arcade.get_node("%UpdatePanel/Service").set_script(TestUpdater)
	var temp := OS.get_temp_dir().path_join("bs4-scene-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade.storage_dir = temp
	root.add_child(arcade)
	await process_frame
	arcade.set_physics_process(false)
	_check(arcade.get_node("%Menu").visible, "Accueil visible")
	arcade.get_node("%Scores").pressed.emit()
	await process_frame
	await process_frame
	var scores: Control = arcade.get_node("%CabinetOptions/ScoresPanel")
	var pages: Control = arcade.get_node("%MenuPanel/Content/Pages")
	var back: Button = arcade.get_node("%PanelBack")
	_check(scores.is_visible_in_tree() and scores.get_global_rect().is_equal_approx(pages.get_global_rect()) and
		back.is_visible_in_tree(), "Le premier affichage du classement vide tient dans le panneau")
	back.pressed.emit()
	await process_frame
	arcade.get_node("%Primary").grab_focus()
	await _check_resize(arcade.get_node("%Menu"))
	await _check_updates(arcade)
	var home_title: TextureRect = arcade.get_node("%HomeTitle")
	var title: Label = arcade.get_node("%Title")
	_check(home_title.is_visible_in_tree() and home_title.texture != null and home_title.accessibility_name == "BusStation4" and not title.visible, "Lettrage de l'accueil")
	_check_fleet(arcade)
	await _check_workshop(arcade)
	await _check_home_panels(arcade)
	arcade.get_node("%Next").pressed.emit()
	_check(arcade.get_node("%Coach").text == "Combi Lagon", "Choix du bus")
	var credits_button := _more_button(arcade, "Credits")
	credits_button.grab_focus()
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	var credits_panel: Control = arcade.get_node("%CreditsPanel")
	_check(credits_panel.visible and root.gui_get_focus_owner() == back, "Accès clavier aux crédits et au bouton Retour")
	await process_frame
	await process_frame
	var credits: String = arcade.get_node("%CreditsText").text
	var author: Label = arcade.get_node("%CreditsAuthor")
	var notices: Control = arcade.get_node("%CreditsText")
	_check(author.is_visible_in_tree() and author.text == "François Peyret" and
		author.get_global_rect().end.y <= notices.get_global_rect().position.y and
		author.get_theme_font_size("font_size") > notices.get_theme_font_size("font_size"),
		"François Peyret figure en premier et en grand dans les crédits")
	_check(credits.contains("InspectorJ") and credits.contains("Font License") and credits.contains("Godot"), "Crédits embarqués")
	back.pressed.emit()
	await process_frame
	_check(not credits_panel.visible and root.gui_get_focus_owner() == credits_button, "Retour du focus à Crédits")
	await _check_debug_bosses(arcade)
	await _check_debug_giants(arcade)
	await _check_level_test(arcade)
	arcade.get_node("%Sound").pressed.emit()
	_check(AudioServer.is_bus_mute(0), "Son coupé")
	arcade.get_node("%Sound").pressed.emit()
	var show_fps: CheckButton = arcade.get_node("%CabinetOptions").get_node("%ShowFps")
	var fps_counter: Label = arcade.get_node("%FpsCounter")
	_check(not show_fps.button_pressed, "Compteur FPS désactivé par défaut")
	arcade.get_node("%Settings").pressed.emit()
	show_fps.button_pressed = true
	back.pressed.emit()
	_check(not fps_counter.is_visible_in_tree(), "Le relevé FPS reste réservé à la conduite")
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.get_node("%HUD").visible and not arcade.get_node("%Menu").visible, "Départ")
	_check(arcade.get_node("Road")._stage.coach_id == "lagon", "Départ avec le bus disponible sélectionné")
	_check(arcade.run.debug_boss_lap == 0 and arcade.run.lap == 1 and arcade.run.boss == null,
		"Une course normale après le debug reprend au premier tour.")
	var motor: AudioStreamWAV = arcade.get_node("Audio").motor.stream
	_check(motor.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Boucle du moteur")
	_check(arcade.run.phase == "starting", "Séquence de départ")
	var dial = arcade.get_node("%Speed")
	_check(arcade.run.target_speed == 70.0 and dial._target_speed == 70 and dial._speed == 0,
		"La consigne de 70 km/h est visible dès le départ cinématique")
	await _check_hud_layout(arcade)
	for tick in 193:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.phase == "driving" and arcade.run.distance < 1, "Départ sans mètres cinématiques au score")
	_key(KEY_LEFT, true)
	_key(KEY_UP, true)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.depth_offset == Run.SOLO_DEPTH_OFFSET and arcade.run.target_speed > 70.0,
		"La flèche du haut augmente la consigne dès la première image, même en braquant")
	for tick in 29:
		arcade._physics_process(1.0 / 60.0)
	_key(KEY_LEFT, false)
	_key(KEY_UP, false)
	var advanced_target: float = arcade.run.target_speed
	_check(arcade.run.lane_x < 0.0, "Le clavier conserve le déplacement latéral en diagonale")
	_key(KEY_DOWN, true)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.depth_offset == 0.0 and arcade.run.target_speed < advanced_target,
		"La flèche du bas réduit la consigne dès la première image")
	for tick in 50:
		arcade._physics_process(1.0 / 60.0)
	_key(KEY_DOWN, false)
	_check(arcade.run.depth_offset == 0.0 and arcade.run.target_speed < 70.0 and not arcade.run.braking,
		"Maintenir la flèche du bas réduit la consigne à la butée proche")
	_check(dial._speed == roundi(arcade.run.speed) and dial._target_speed == roundi(arcade.run.target_speed)
		and not dial._rocket_active,
		"Le compteur affiche la vitesse réelle et la nouvelle consigne")
	_key(KEY_P, true)
	_key(KEY_P, false)
	var position: float = arcade.run.distance
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%EndRun").visible and arcade.run.distance == position, "Pause")
	_check(title.is_visible_in_tree() and title.text == "En pause" and not home_title.visible, "Titre de pause")
	_check(not fps_counter.is_visible_in_tree() and not arcade.get_node("%HomeVersion").is_visible_in_tree(),
		"La pause masque les relevés de conduite et la version de l’accueil")
	await _check_pause_controls(arcade)
	arcade.run.combo_hundredths = 300
	arcade.run.health = 1.0
	arcade._refresh_hud(arcade.run, 1.0)
	var saved_gain: Dictionary = arcade.get_node("%Combo").snapshot()
	var saved_ages: Array = arcade.get_node("%Life")._ages.duplicate()
	_more_button(arcade, "Benchmark").pressed.emit()
	_check(arcade.get_node("%BenchmarkPanel").is_visible_in_tree(), "Le test de performances s’ouvre dans le panneau")
	arcade.get_node("%BenchStart").pressed.emit()
	_check(not arcade.get_node("%MenuPanel").visible, "Le panneau se ferme au lancement du test")
	arcade.benchmark.sample(70.0)
	arcade._process(1.0 / 60.0)
	_check(arcade.benchmark.run.biome == "city" and arcade.benchmark.run.rocket_remaining > 0, "Fusée dans la ville du benchmark")
	_check(arcade.benchmark.run.speed > 150 and dial._speed == 150 and dial._rocket_active and dial._target_speed == -1,
		"Le cadran en fusée atteint sa butée de 150 km/h")
	var fire_meshes: Array[Node] = dial.find_children("*", "MeshInstance3D", true, false)
	_check(fire_meshes.size() > 0 and fire_meshes[0].mesh != null and fire_meshes[0].get_aabb().size.z > 0,
		"Les flammes du compteur possèdent un maillage en volume")
	_check(arcade.get_node("%Distance").text.begins_with("3 ") and
		arcade.get_node("%Score").text == arcade.get_node("%Distance").text, "Milliers groupés sur les deux relevés")
	arcade.benchmark.sample(74.0)
	arcade._process(1.0 / 60.0)
	_check(arcade.benchmark.run.rocket_grace > 0 and not dial._rocket_active,
		"Le cadran s’éteint dès la fin de la propulsion")
	_key(KEY_P, true)
	_key(KEY_P, false)
	_check(not arcade.get_node("%SaveRun").visible, "Le benchmark ne peut pas être sauvegardé")
	arcade.get_node("%EndRun").pressed.emit()
	_check(arcade.get_node("%Menu").visible and arcade.run.distance == position, "Retour à la partie suspendue")
	_check(arcade.get_node("%Combo").snapshot() == saved_gain and arcade.get_node("%Life")._health == 1.0,
		"Interrompre le benchmark préserve le gain de combo et les cœurs en pause.")
	_more_button(arcade, "Benchmark").pressed.emit()
	arcade.get_node("%BenchStart").pressed.emit()
	var now := Time.get_ticks_usec()
	arcade.benchmark.frame(now - 18_000)
	arcade.benchmark.frame(now)
	arcade.benchmark.sample(120.0)
	arcade._process(0.0)
	_check(arcade.screen == arcade.Screen.PAUSED and arcade.get_node("%BenchSave").is_visible_in_tree()
		and arcade.run.distance == position, "Le rapport s’affiche dans le panneau de la partie suspendue")
	back.pressed.emit()
	if arcade.get_node("%MoreBack").is_visible_in_tree():
		arcade.get_node("%MoreBack").pressed.emit()
	_check(arcade.get_node("%Settings").is_visible_in_tree(), "Les réglages restent accessibles après le rapport")
	arcade.get_node("%Settings").pressed.emit()
	show_fps.button_pressed = false
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(arcade.screen == arcade.Screen.PAUSED and not arcade.get_node("%MenuPanel").visible,
		"Échap revient de Réglages à la pause")
	await process_frame
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	arcade._physics_process(1.0 / 60.0)
	_check(arcade.run.distance > position, "Reprise")
	_check(arcade.get_node("%Combo").snapshot() == saved_gain and arcade.get_node("%Life")._ages == saved_ages,
		"La reprise après le rapport ne rejoue ni le gain de combo ni la perte de vie.")
	arcade.run.health = Run.MAX_HEALTH
	_check(not fps_counter.is_visible_in_tree(), "Le réglage FPS modifié en pause s’applique à la reprise")
	for hit in 12:
		arcade.run.objects.clear()
		var hazard := "barrier" if hit % 2 == 0 else "pothole"
		arcade.run.objects.append({"id": -10 - hit, "type": hazard, "lane": arcade.run.lane_x, "z": 0.1, "passed": false})
		arcade._physics_process(1.0 / 60.0)
		_check(arcade.run.health == 3.0 - (hit + 1) * 0.25, "Chaque barrière et chaque trou coûtent un quart de cœur")
		if hit < 11:
			_check(arcade.run.phase == "driving", "Le dernier quart de cœur permet encore de conduire")
	_check(arcade.run.phase == "stopping" and not arcade.run.finished, "Freinage au douzième quart perdu")
	for tick in 272:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%Primary").text == "Rejouer", "Résultats après la perte des trois cœurs")
	_check(title.is_visible_in_tree() and title.text == "Fin de course" and not home_title.visible, "Titre des résultats")
	await _check_results(arcade)
	arcade.get_node("%Initials").text = "ABC"
	arcade.get_node("%SaveScore").pressed.emit()
	_check(arcade.saved and not arcade.get_node("%Signing").visible, "Inscription au classement")
	await process_frame
	var ranking: Tree = arcade.get_node("%CabinetOptions/%Ranking")
	_check(ranking.is_visible_in_tree() and scores.get_global_rect().encloses(ranking.get_global_rect())
		and is_equal_approx(ranking.size.x, pages.size.x), "La signature ouvre le classement sur toute la largeur du panneau")
	back.pressed.emit()
	arcade.get_node("%Primary").pressed.emit()
	_check(arcade.run.distance == 0 and arcade.run.health == 3, "Nouvelle course")
	_check(arcade.run.career and arcade.run.talent_ranks.get("speed") == 1,
		"La prochaine course solo reprend les talents du garage")
	_check(arcade.run.spell_capacity() == 1, "La carrière démarre avec une seule place pour les pouvoirs")
	var options: Node = arcade.get_node("%CabinetOptions")
	var before: int = options.talent_points
	arcade.run.road_z = Run.Road.z_for_lap(2) + 1.0
	arcade.run._update_lap()
	_check(arcade.run.lap == 2 and options.talent_points == before and Store.new(temp).values.talent_points == before,
		"Changer de tour laisse le solde du garage intact")
	_key(KEY_P, true)
	_key(KEY_P, false)
	arcade.get_node("%EndRun").pressed.emit()
	for tick in 272:
		arcade._physics_process(1.0 / 60.0)
	_check(arcade.get_node("%Menu").visible and not arcade.get_node("%HUD").visible, "Fin de course à la demande")
	arcade.get_node("%Home").pressed.emit()
	_check(home_title.is_visible_in_tree() and not title.visible, "Lettrage au retour à l'accueil")
	_check(root.gui_get_focus_owner() == arcade.get_node("%Primary"), "Focus sur le départ au retour à l’accueil")
	await _check_boss_dialogue(arcade)
	if not failed:
		print("Scène arcade vérifiée avec accueil, crédits, tests des boss et géants, Level Test, son, conduite, pause, reprise et résultats.")
	arcade.queue_free()
	await create_timer(0.35).timeout
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)
	quit(1 if failed else 0)
