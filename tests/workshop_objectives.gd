extends SceneTree
## Parcours des objectifs du Garage avec un profil temporaire. Ajouter -- <dossier> pour les captures.

const Career := preload("res://arcade/career.gd")
const Store := preload("res://ui/cabinet_store.gd")
const SAMPLE := [
	"tickets_10", "tickets_50", "passengers_10", "passengers_25", "passengers_50",
	"score_10000", "distance_2000", "distance_5000", "distance_10000",
	"giant", "boss_nyc_taxi", "boss_snowplow",
]
const WIDE := Vector2i(1440, 810)
const TALL := Vector2i(660, 720)

var failed := false
var workshop: Control
var panel: Control


func _initialize() -> void:
	_exercise.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("ÉCHEC — " + message)


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		root.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _tap(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _capture(label: String) -> void:
	for i in 4:
		await process_frame
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		var folder := OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		var path := folder.path_join("%s-%d.png" % [label, root.size.x])
		_check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)


func _check_folder(content: Control) -> void:
	var folder: Control = workshop._folder
	var frame := content.get_global_rect()
	var sheet: MeshInstance3D = folder._sheet
	_check(folder.is_visible_in_tree() and sheet.visible and sheet.name == &"RankingSheet"
		and sheet.rotation.is_zero_approx(), "Pochette 3D dépliée · %s" % content.name)
	_check(content.oversampling_with_scale == CanvasItem.OVERSAMPLING_WITH_SCALE_DISABLED,
		"Les textes du garage ignorent l’échelle de l’animation · %s" % content.name)
	_check(folder._view.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED],
		"Le papier immobile n’exige aucun rendu continu")
	var paper := folder.get_global_transform() * Rect2(44, 62, 1242, 555)
	_check(workshop.get_global_rect().encloses(folder.get_global_rect()) and paper.encloses(frame),
		"Contenu sur la feuille crème · %s · %s" % [content.name, root.size])
	for child in content.get_children():
		if child is Control and child.visible:
			_check(frame.grow(.5).encloses(child.get_global_rect()),
				"%s dépasse la feuille de %s" % [child.name, content.name])


func _check_panel(done: Dictionary, expected: int) -> void:
	_check_folder(panel)
	var percent := "%d %%" % roundi(100.0 * expected / Career.ids().size())
	_check(panel.is_visible_in_tree() and panel.progress_summary.text == percent, "Progression attendue " + percent)
	var rect := panel.get_global_rect()
	_check(workshop.get_global_rect().encloses(rect), "Fenêtre entière visible")
	var ids := {}
	for index in 2:
		_check(panel.page == index and panel.arrows[index].disabled and not panel.arrows[1 - index].disabled,
			"Bornes de la pagination")
		if index == 1:
			var powers: Array = panel._leaves[0].get_meta("rows")
			_check(powers[1].id == "figures_4" and powers[2].id == "figures_6" and powers[2].y < powers[3].y,
				"Les objectifs de quatre et six figures ouvrent la liste Pouvoirs")
		for leaf: Control in panel._leaves:
			_check(leaf.is_visible_in_tree() and rect.grow(.5).encloses(leaf.get_global_rect()), "Feuille visible")
			var occupied: Array[Rect2] = []
			for row: Dictionary in leaf.get_meta("rows"):
				if not row.has("id"):
					continue
				var state := "accompli" if done.has(row.id) else "à faire"
				_check(not ids.has(row.id) and (row.title + " · " + state) in leaf.accessibility_name, "État de " + row.id)
				ids[row.id] = true
				var width := preload("res://ui/pixel.gd").font(600).get_string_size(row.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
				if row.has("note"):
					var note_width := preload("res://ui/pixel.gd").font(600).get_string_size(row.note, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
					_check(width + 30 + 8 + note_width <= row.get("width", 522), "Espace pour le compteur de " + row.id)
				var bounds := Rect2(row.get("x", 39), row.y - 15, width + 30, 30)
				_check(Rect2(Vector2.ZERO, leaf.size).encloses(bounds), "Texte dans la feuille " + row.id)
				for previous in occupied:
					_check(not previous.intersects(bounds), "Chevauchement des objectifs · " + row.id)
				occupied.append(bounds)
		if index == 0:
			_click(panel.arrows[1].get_global_rect().get_center())
			_check(not panel._turn, "Changement instantané en animations réduites")
			await _capture("02-defis-%02d" % expected)
		else:
			_tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(panel.page == 0 and ids.size() == Career.ids().size() and ids.has_all(Career.ids()), "Tous les objectifs sur les deux doubles pages")


func _open_board() -> void:
	_click(workshop.size * Vector2(0.68, 0.44))


func _check_animation() -> void:
	var folder: Control = workshop._folder
	workshop.reduced_motion = false
	_open_board()
	var resolution: Vector2i = folder._view.size
	folder._fold.custom_step(.1)
	_check(folder._sheet.rotation.x < 0 and panel.scale.y < folder.scale.y
		and is_equal_approx(panel.scale.y / folder.scale.y, cos(folder._sheet.rotation.x)),
		"Le texte et les cibles suivent la projection du papier")
	folder._fold.custom_step(1.0)
	_check(folder._view.size == resolution and folder._view.msaa_3d != Viewport.MSAA_DISABLED,
		"La pochette garde la même résolution et l’anticrénelage pendant la rotation")
	_key(KEY_RIGHT)
	_check(panel._turn != null and panel.page == 1, "Feuilletage au clavier")
	if panel._turn:
		panel._turn.custom_step(.24)
		panel._turn.pause()
		await _capture("08-feuilletage")
		panel._turn.play()
		_check(not panel._leaves[0].visible, "Verso caché avant la tranche")
		panel._turn.custom_step(.20)
		_check(panel._leaves[0].visible and panel._leaves[0].material.get_shader_parameter("angle") > 0.0, "Verso en rotation")
		panel._turn.custom_step(.50)
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(panel.page == 0 and panel._turn != null, "Feuilletage inverse à la manette")
	_key(KEY_ESCAPE)
	_check(not panel._turn, "Fermer pendant le feuilletage libère la feuille")
	folder._fold.custom_step(.1)
	_check(folder.visible and not panel.visible and folder._sheet.rotation.x < 0, "Repli de la pochette")
	workshop.reduced_motion = true
	_check(not folder.visible, "L’option d’animations réduites termine le repli")


func _check_new_stations(profile: Control, directory: String) -> void:
	var talents := workshop.get_node("Talents") as Control
	var reset := workshop.get_node("ResetPanel") as Control
	_open_board()
	_check(panel.visible and not talents.visible, "Le tableau sous la quatrième lampe ouvre les objectifs")
	_key(KEY_ESCAPE)
	_click(workshop.size * Vector2(0.30, 0.52))
	_check(talents.visible and talents._branch == ["airstyle_small", "airstyle_big", "airstyle_ultra"]
		and "3 pts" in talents._buy.text and talents._value.text == "3 figures   →   2 figures",
		"Le compresseur ouvre les trois talents à trois points")
	await _capture("03-airstyle")
	_check_folder(talents)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check("3 pts" in talents._buy.text and talents._value.text == "4 figures   →   3 figures",
		"Le grand combo indique son seuil et son prix")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	_check(profile.talent_ranks.get("airstyle_big") == 1 and profile.talent_points == 34,
		"Le grand combo peut être acheté en premier à la manette")
	_click(talents.get_node("Talent0").get_global_rect().get_center())
	_click(talents._buy.get_global_rect().get_center())
	_check(profile.talent_ranks.get("airstyle_small") == 1 and profile.talent_points == 31 and talents._buy.disabled,
		"Les deux premiers talents AIRSTYLE coûtent six points et ne se rachètent pas")
	_click(talents.get_node("Talent2").get_global_rect().get_center())
	_check(talents._selection.text == "ULTRA combo" and talents._value.text == "6 figures   →   5 figures"
		and "3 pts" in talents._buy.text, "ULTRA combo à cinq figures")
	await _capture("03-ultra")
	_click(talents._buy.get_global_rect().get_center())
	_check(profile.talent_ranks.get("airstyle_ultra") == 1 and profile.talent_points == 28, "Achat du troisième combo")
	_key(KEY_ESCAPE)
	workshop._open_station(workshop.Station.ENGINE)
	_click(talents.get_node("Talent2").get_global_rect().get_center())
	_check(talents._selection.text == "Toujours plus haut" and "1 pt" in talents._buy.text, "Hauteur dans le moteur")
	await _capture("03-hauteur")
	for rank in range(1, 4):
		_click(talents._buy.get_global_rect().get_center())
		_check(profile.talent_ranks.get("jump_height") == rank and profile.talent_points == 28 - rank, "Rang de hauteur")
	_check(talents._buy.disabled and talents._value.text == "+30 %", "Plafond de hauteur")
	_key(KEY_ESCAPE)

	_click(workshop.size * Vector2(0.48, 0.89))
	_check(reset.visible and reset._cancel.has_focus() and "13 points" in reset._confirm.text,
		"La fosse propose de rendre les points des achats")
	await _capture("04-fosse")
	_check_folder(reset)
	_key(KEY_ENTER)
	_check(not reset.visible and profile.talent_points == 25 and profile.talent_ranks.size() == 5,
		"Valider par défaut annule sans modifier le profil")
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(reset.visible, "La flèche du bas rejoint la fosse depuis un poste")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	await _capture("05-remboursement")
	_check_folder(reset)
	var saved := Store.new(directory)
	_check(reset.visible and not reset._confirm.visible and profile.talent_points == 38
		and reset._values[1].text == "13" and reset._values[2].text == "38"
		and saved.values.talent_points == 38 and saved.values.talent_ranks.is_empty()
		and saved.completed_quests.size() == Career.ids().size(), "Confirmation unique, remboursement intégral et objectifs conservés")
	_tap(JOY_BUTTON_B)
	_check(workshop._focus == workshop.Station.PIT, "Retour sur la fosse à la manette")
	_tap(JOY_BUTTON_A)
	_check(reset.visible and not reset._confirm.visible, "Aucun point à rembourser une seconde fois")
	_tap(JOY_BUTTON_B)
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_check(panel.visible and panel.progress_summary.text == "100 %", "Accès au tableau à la manette après remise à zéro")
	_tap(JOY_BUTTON_B)


func _exercise() -> void:
	var temp := DirAccess.create_temp("bs4-garage-objectifs-")
	var store := Store.new(temp.get_current_dir())
	store.set_value("sound", false)
	store.set_value("fullscreen", false)
	store.set_value("reduced_motion", true)
	root.size = WIDE
	var game := preload("res://arcade.tscn").instantiate()
	game.storage_dir = temp.get_current_dir()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	var profile := game.get_node("%CabinetOptions") as Control
	game.get_node("%WorkshopButton").pressed.emit()
	workshop = game._workshop
	var points := workshop.get_node("Points") as Label
	panel = workshop.get_node("ObjectivesPanel")
	var talents := workshop.get_node("Talents") as Control
	_check(not workshop.has_node("Objectives") and not panel.visible and points.is_visible_in_tree()
		and points.text == "0 points disponibles" and points.position.x < 40 and points.position.y < 40,
		"Le compteur en haut à gauche remplace les étiquettes et le raccourci Objectifs")
	await _capture("01-garage")

	for count in [0, 12, 24, 38, Career.ids().size()]:
		if count == 12:
			profile.record_quest_bests({"distance": 14780, "figures": 3, "airstyle": 19, "epic": 4,
				"speeding": 49, "collisions": 72, "jump": 42, "vehicles": 3})
			for id in SAMPLE:
				profile.complete_quest(id)
				if profile.talent_points == 2:
					_click(workshop.size * Vector2(0.29, 0.63))
					_check(talents.visible and talents._buy.disabled and "1 point" in talents._notice.text,
						"Le ressort ouvre AIRSTYLE et signale le point manquant")
					_key(KEY_ESCAPE)
			_check(profile.buy_talent("capacity"), "Achat avant consultation")
		elif count > 12:
			for id in Career.ids():
				if profile.completed_quests.size() == count:
					break
				if not profile.completed_quests.has(id):
					profile.complete_quest(id)
		var done: Dictionary = profile.completed_quests
		_check(done.size() == count, "Profil de test à %d objectifs" % count)
		_open_board()
		for format in [WIDE, TALL]:
			root.size = format
			await _capture("02-objectifs-%02d" % count)
			await _check_panel(done, count)
			_check(panel._earned.text.begins_with("%d / 38 " % mini(count, Career.max_points())),
				"Points de carrière gagnés indépendants du solde disponible")
		_click(panel.get_global_rect().get_center())
		_check(panel.visible and not talents.visible, "Le clic dans la liste reste dans les objectifs")
		_click(panel.get_node("Close").get_global_rect().get_center())
		_check(not panel.visible and points.visible and not talents.visible and not workshop._folder.visible
			and points.text == "%d points disponibles" % profile.talent_points,
			"Retour replie la pochette et restaure le solde de la vue d’ensemble")
		root.size = WIDE
		await process_frame
		await process_frame
	_check(profile.talent_points == 37 and Store.new(temp.get_current_dir()).completed_quests.size() == Career.ids().size(),
		"La consultation conserve toutes les réussites et le solde après achat")

	await _check_new_stations(profile, temp.get_current_dir())
	_key(KEY_ENTER)
	_check(panel.visible and not talents.visible, "Entrée ouvre les objectifs depuis le tableau")
	_key(KEY_ESCAPE)
	_check(not panel.visible and workshop._focus == workshop.Station.BOARD, "Échap rend le focus au tableau")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(workshop.exit_arrow.has_focus(), "La manette rejoint la navigation entre les scènes")
	_tap(JOY_BUTTON_DPAD_DOWN)
	for i in 3:
		_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(workshop._focus == workshop.Station.BOARD, "La manette rejoint le tableau depuis les pneus")
	_tap(JOY_BUTTON_A)
	_check(panel.visible, "La manette ouvre les objectifs")
	_tap(JOY_BUTTON_B)
	_check(not panel.visible and workshop._focus == workshop.Station.BOARD, "La fermeture rend le focus au tableau")
	_open_board()
	_click(workshop.size * Vector2(0.06, 0.65))
	_check(not panel.visible and not talents.visible and workshop._station == -1, "Le clic extérieur ne sélectionne pas les pneus")
	_click(workshop.size * Vector2(0.06, 0.65))
	_check(talents.visible and not points.visible and talents.get_node("Talent0/Rank").text == "0 / 5"
		and talents._value.text == "0,5 voie   →   0,6 voie" and "1 pt" in talents._buy.text,
		"Les pneus affichent la portée initiale et le prix de l’esquive")
	await _capture("06-esquive")
	_check_folder(talents)
	for i in 5:
		_click(talents._buy.get_global_rect().get_center())
		_check(profile.talent_points == 37 - i, "Chaque rang d’esquive coûte un point")
	_check(talents.get_node("Talent0/Rank").text == "5 / 5" and talents._value.text == "1 voie"
		and talents._buy.disabled, "Au cinquième rang, l’esquive couvre une voie et l’achat est bloqué")
	await _capture("07-esquive-max")
	_tap(JOY_BUTTON_B)
	await _check_animation()
	_tap(JOY_BUTTON_B)
	_check(game.screen == game.Screen.HOME, "Retour à l’accueil")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Garage vérifié, objectifs, progression, achat, formats et manette.")
	quit(1 if failed else 0)
