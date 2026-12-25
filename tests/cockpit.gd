extends SceneTree
## Interaction avec les pièces du poste de conduite dans la scène réelle.

var failed := false
var game
var cabin


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		printerr("ÉCHEC — " + message)


func _click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var folder := DirAccess.create_temp("bs4-cockpit-")
	game = load("res://arcade.tscn").instantiate()
	game.storage_dir = folder.get_current_dir()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	cabin = game.get_node("%Cockpit")
	var parts: Dictionary = cabin._parts
	_check(cabin.is_visible_in_tree() and parts.Glass.material_override != null, "Vue conducteur")
	_check(not parts.RankingSheet.visible and not parts.ObjectiveSheet.visible, "Fiches initialement repliées")
	_click(cabin.get_node("Horn"))
	cabin._process(.05)
	_check(parts.Horn.scale.x < 1 and game.get_node("%Audio").cue.stream == game.get_node("%Audio").HORN,
		"Le centre du volant s’enfonce et déclenche le klaxon")
	_click(cabin.get_node("Pine"))
	for i in 4:
		cabin._process(.05)
	_check(absf(parts.Pine.rotation.z) > .05, "Le sapin oscille autour de sa fixation")
	for key in ["Speed", "Fuel"]:
		var initial: float = parts[key].rotation.z
		_click(cabin.get_node(key))
		for i in 5:
			cabin._process(.05)
		_check(absf(parts[key].rotation.z - initial) > .4, "Réaction de l’aiguille " + key)
	_click(cabin.get_node("Objectives"))
	await create_timer(.48).timeout
	_check(parts.ObjectiveSheet.visible and cabin.visor.visible and is_equal_approx(cabin._progress, 1.0),
		"Les objectifs se déplient")
	_click(cabin.get_node("Ranking"))
	await create_timer(.48).timeout
	_check(not parts.ObjectiveSheet.visible and parts.RankingSheet.visible, "Passage au classement")
	_click(cabin.visor.get_node("Close"))
	await create_timer(.33).timeout
	_check(not cabin.visor.visible and cabin.get_node("Ranking").has_focus(), "Repli et retour du focus")
	var reduced: CheckButton = game.get_node("%CabinetOptions/%ReducedMotion")
	reduced.button_pressed = true
	cabin._process(.05)
	_check(is_zero_approx(parts.Pine.rotation.z) and is_zero_approx(parts.Wheel.rotation.z), "Animations réduites")
	_click(cabin.get_node("Objectives"))
	_check(is_equal_approx(cabin._progress, 1.0), "Ouverture immédiate")
	_click(cabin.visor.get_node("Close"))
	_check(not cabin.visor.visible, "Fermeture immédiate")
	_click(game.get_node("%Previous"))
	_check(cabin.visible and game.get_node("%Primary").disabled, "Les flèches restent en place sur un bus verrouillé")
	_click(game.get_node("%Next"))
	_click(game.get_node("%Primary"))
	_check(game.screen == game.Screen.DRIVING and not cabin.is_visible_in_tree()
		and cabin._view.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"Le départ libère la vue et coupe le rendu de la cabine")
	game.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not failed:
		print("Commandes du cockpit, aiguilles, sapin, klaxon, fiches et départ vérifiés.")
	quit(1 if failed else 0)
