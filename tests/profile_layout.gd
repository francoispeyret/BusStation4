extends SceneTree
## Parcours à la souris en fenêtre. Ajouter -- <dossier> pour conserver les captures PNG.

const Backdrop := preload("res://ui/start_backdrop.gd")
const Profiles := preload("res://ui/player_profiles.gd")
const Store := preload("res://ui/cabinet_store.gd")
const PLAYER_NAME := "Gabrielle Martin"

var failed := false
var directory := ""
var resolution: Vector2i


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Le contrôle de la résolution des profils nécessite une fenêtre.")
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


func _check_picker(picker: Control) -> void:
	var screen := root.get_visible_rect()
	var backdrop: TextureRect = picker.get_node("Backdrop")
	var content: Control = picker.get_node("Center/Content")
	_check(backdrop is Backdrop and backdrop.is_visible_in_tree() and backdrop.texture == Backdrop.IMAGE
		and backdrop.get_global_rect().is_equal_approx(screen),
		"Le dégradé du chargement couvre aussi le sélecteur et le formulaire")
	_check(content.get_global_rect().get_center().distance_to(screen.get_center()) <= 1.0,
		"Le contenu du sélecteur est centré dans la fenêtre")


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
	root.position = Vector2i.ZERO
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
		game.profiles = Profiles.new(game.storage_dir)
		_check(game.profiles.create(0, "Noé", 6) and game.profiles.create(2, "Sacha", 3), "Profils de test")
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
		print("Parcours des profils vérifié dans les quatre résolutions.")
	quit(1 if failed else 0)


func _exercise(game: Node) -> void:
	var picker := game.get_node("%ProfilePicker")
	var slots := picker.get_node("%Slots").get_children()
	var portraits := picker.get_node("%Avatars").get_children()
	var name_field: LineEdit = picker.get_node("%PlayerName")
	var create: Button = picker.get_node("%Create")
	var menu: MenuButton = game.get_node("%ProfileMenu")
	var mirror: Button = game.get_node("%Cockpit/Mirror")
	await _capture("selection")
	_check_picker(picker)
	_check(slots.size() == Profiles.COUNT and portraits.size() == Profiles.AVATAR_COUNT, "Nombre de profils et d’avatars")
	_check_layout(slots + [picker.get_node("%Quit")])
	_click(slots[1].get_global_rect())
	await process_frame
	await process_frame
	_check_layout(portraits + [name_field, create, picker.get_node("%Cancel")])
	_click(name_field.get_global_rect())
	_check(name_field.has_focus(), "La souris rejoint le champ du nom")
	name_field.select_all()
	for letter in PLAYER_NAME:
		for pressed in [true, false]:
			var key := InputEventKey.new()
			key.keycode = letter.to_upper().unicode_at(0)
			key.unicode = letter.unicode_at(0)
			key.pressed = pressed
			root.push_input(key)
	for i in portraits.size():
		var portrait: Button = portraits[(i + 1) % portraits.size()]
		_click(portrait.get_global_rect())
		_check(portrait.button_pressed and picker.get_node("%Preview").portrait == portrait.icon,
			"%s sélectionnable à la souris avec aperçu" % portrait.name)
	await _capture("creation")
	_check_picker(picker)
	var folder: Control = picker._folder
	var displayed := root.get_stretch_transform().get_scale() * folder.get_global_rect().size
	_check(folder._view.size.x >= floori(displayed.x) and folder._view.size.y >= floori(displayed.y),
		"La pochette du profil couvre sa taille en pixels sans agrandissement")
	_click(create.get_global_rect())
	await _capture("accueil")
	_check(game.active_slot == 1 and game.profiles.get_profile(1) == {"name": PLAYER_NAME, "avatar": 0},
		"Le nom de 16 lettres et le portrait sont enregistrés")
	_check_layout([mirror, game.get_node("%More"), game.get_node("%Primary"),
		game.get_node("%Garage"), game.get_node("%Guidance")])
	_check(not menu.is_visible_in_tree() and PLAYER_NAME in mirror.tooltip_text,
		"Le rétroviseur identifie le profil actif")
	_click(mirror.get_global_rect())
	await _capture("retour")
	_check(game.active_slot == -1 and picker.is_visible_in_tree() and not menu.get_popup().visible,
		"Un seul clic sur le rétroviseur ramène au choix des profils")
	if game.active_slot != -1:
		return
	_check_picker(picker)
	_check_layout(slots + [picker.get_node("%Quit")])
	_click(slots[1].get_node("Edit").get_global_rect())
	await _capture("edition")
	_check_picker(picker)
	_check(name_field.is_visible_in_tree() and name_field.text == PLAYER_NAME and portraits[0].button_pressed,
		"Le crayon ouvre la fiche du profil")
	_click(portraits[11].get_global_rect())
	_click(picker.get_node("%Cancel").get_global_rect())
	await process_frame
	_check(game.profiles.get_profile(1).avatar == 0, "Retour sans modification de l’avatar")
	_click(slots[2].get_global_rect())
	_check(game.active_slot == 2 and mirror.is_visible_in_tree() and "Sacha" in mirror.tooltip_text
		and game.menu.profile.name == "Sacha" and menu.text.is_empty() and menu.icon == portraits[3].icon, "Un autre joueur retrouve son nom et son portrait")
