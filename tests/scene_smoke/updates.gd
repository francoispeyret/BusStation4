extends "controls.gd"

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


func check_updates(arcade: Node) -> void:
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
	await _tree.create_timer(.45).timeout
	_check(panel.is_visible_in_tree() and status.text == service.message, "Ouverture clavier et résultat de la dernière mise à jour")
	_check(panel.get_global_rect().is_equal_approx(pages.get_global_rect())
		and panel.get_global_rect().encloses(action.get_global_rect()),
		"Le panneau de mise à jour affiche l’action de recherche dans la zone de contenu")
	_check(_tree.root.gui_get_focus_owner() == action, "Focus sur la recherche")
	action.pressed.emit()
	_check(service.state == "checking" and back.text == "Annuler" and not action.visible, "Recherche et annulation accessibles")
	_check(arcade.get_node("%Cockpit")._parts.RankingSheet.is_visible_in_tree() and back.is_visible_in_tree()
		and not arcade.get_node("%More").is_visible_in_tree() and not credits.is_visible_in_tree(),
		"Pendant la recherche, la pochette masque les touches de Plus")
	_click(back)
	_check(service.state == "idle" and not panel.visible and credits.is_visible_in_tree() and opener.has_focus(),
		"Annuler arrête la recherche et rétablit Plus")
	credits.pressed.emit()
	_check(arcade.get_node("%CreditsPanel").is_visible_in_tree() and not opener.is_visible_in_tree(),
		"Les crédits occupent la pochette à leur tour")
	back.pressed.emit()
	opener.pressed.emit()
	action.pressed.emit()
	service.state = "available"
	service.message = "La version %s est disponible." % service.release_version
	service.changed.emit()
	_check(action.visible and action.text == "Installer et redémarrer" and panel.get_node("%InstallNotice").visible, "Installation proposée avant tout téléchargement")
	action.pressed.emit()
	_check(progress.visible and is_equal_approx(progress.value, 60.0) and not action.visible, "Progression du téléchargement")
	back.pressed.emit()
	await _tree.process_frame
	_check(service.state == "available" and not panel.visible and _tree.root.gui_get_focus_owner() == opener, "Annulation du téléchargement et retour au menu")
	opener.pressed.emit()
	_check(_tree.root.gui_get_focus_owner() == back and action.visible, "La mise à jour annulée attend une nouvelle confirmation")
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
	await _tree.process_frame
	_check(not panel.visible and _tree.root.gui_get_focus_owner() == opener, "Retour depuis le panneau de mise à jour")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	_check(not opener.is_visible_in_tree() and _tree.root.gui_get_focus_owner() == arcade.get_node("%More"),
		"Échap ferme Plus et restitue le focus")
