extends SceneTree
## Parcours à la souris en fenêtre. Ajouter -- <dossier> pour conserver les captures PNG.

const Store := preload("res://ui/cabinet_store.gd")

var failed := false
var directory := ""
var resolution: Vector2i


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Le contrôle des commandes du cockpit nécessite une fenêtre.")
		quit(2)
		return
	if OS.get_cmdline_user_args().size() == 1:
		directory = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(directory)
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("ÉCHEC — %s · %s" % [resolution, message])


func _capture(label: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print(label, " · fenêtre ", root.size, " · image ", image.get_size())
	_check(image.get_size() == resolution, "Résolution rendue pour " + label)
	if not directory.is_empty():
		var filename := "%dx%d-%s.png" % [resolution.x, resolution.y, label]
		_check(image.save_png(directory.path_join(filename)) == OK, "Écriture de " + filename)
	# Les prochains clics doivent arriver dans la boucle de jeu, hors du rendu.
	await process_frame


func _check_layout(controls: Array) -> void:
	var checked: Array[Control] = []
	for control: Control in controls:
		var rect := control.get_global_rect()
		_check(control.is_visible_in_tree() and rect.has_area() and root.get_visible_rect().encloses(rect),
			"%s est entièrement visible" % control.name)
		for other in checked:
			_check(not rect.intersects(other.get_global_rect()), "%s et %s se chevauchent" % [control.name, other.name])
		checked.append(control)


func _click(rect: Rect2) -> void:
	# Injecter les coordonnées en pixels, pour tester aussi l’échelle de la fenêtre.
	var pixel := (root.get_stretch_transform() * rect.get_center()).round()
	var motion := InputEventMouseMotion.new()
	motion.position = pixel
	motion.global_position = pixel
	root.push_input(motion)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pixel
		event.global_position = pixel
		event.pressed = pressed
		root.push_input(event)


func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	# Avec une barre de titre, macOS borne la hauteur à celle du bureau.
	root.borderless = true
	for size in [Vector2i(1100, 640), Vector2i(660, 384), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
		resolution = size
		root.size = resolution
		await process_frame
		var temp := DirAccess.create_temp("bs4-profile-layout-")
		var store := Store.new(temp.get_current_dir())
		store.set_value("sound", false)
		store.set_value("fullscreen", false)
		store.set_value("reduced_motion", true)
		var game := preload("res://arcade.tscn").instantiate()
		game.storage_dir = temp.get_current_dir()
		root.add_child(game)
		# Le premier rendu peut encore retirer le focus initial sur macOS.
		# Attendre la réactivation avant les clics de sélection.
		for frame in 120:
			await process_frame
			if DisplayServer.window_is_focused():
				break
		await _exercise(game)
		game.queue_free()
		await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Accueil sans profil et rétroviseur vérifié dans les quatre résolutions.")
	quit(1 if failed else 0)


func _exercise(game: Node) -> void:
	var cabin := game.get_node("%Cockpit")
	var ranking := cabin.get_node("Ranking")
	await _capture("accueil")
	_check(game.screen == game.Screen.HOME and cabin.is_visible_in_tree()
		and not game.has_node("%ProfileMenu") and not game.has_node("%ProfilePicker")
		and not cabin.has_node("Mirror"), "Le poste de conduite s’affiche sans profil")
	_check_layout([ranking, cabin.get_node("Pine"), game.get_node("%More"), game.get_node("%Primary"),
		game.get_node("%Garage"), game.get_node("%Guidance")])
	var center: Vector2 = cabin.get_global_transform() * Vector2(cabin._inset + 1411, 115)
	_click(Rect2(center, Vector2.ZERO))
	await process_frame
	_check(game.screen == game.Screen.HOME and not cabin.visor.visible and game.menu.active_panel == null,
		"Un clic sur le reflet laisse le tableau de bord actif")
	_click(ranking.get_global_rect())
	_check(cabin.visor.is_visible_in_tree() and cabin.visor._ranking, "Le pare-soleil ouvre les scores locaux")
	_click(cabin.visor.get_node("Close").get_global_rect())
	_check(not cabin.visor.is_visible_in_tree() and ranking.has_focus(), "La pochette se replie")
	_click(game.get_node("%Next").get_global_rect())
	_check(game.garage.preview_coach == "lagon", "Le sélecteur de bus est disponible immédiatement")
